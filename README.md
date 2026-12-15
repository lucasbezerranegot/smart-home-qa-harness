# Smart Home QA Harness

[![QA Pipeline](https://github.com/lucasbezerranegot/smart-home-qa-harness/actions/workflows/qa_pipeline.yml/badge.svg?branch=main)](https://github.com/lucasbezerranegot/smart-home-qa-harness/actions/workflows/qa_pipeline.yml?query=branch%3Amain)

A containerized Python 3.12 application that recommends window actions from outdoor and indoor environmental data. The project is designed as a QA automation portfolio: deterministic business rules, isolated HTTP clients, mocked external services, structured failures, branch coverage, and an automated CI quality gate.

The current MVP reads outdoor temperature and today's forecast maximum from Open-Meteo, indoor temperature and humidity from a SwitchBot Meter, evaluates warm-day or humidity-based ventilation rules, and can send dynamic Alexa announcements through Voice Monkey. A Linux systemd user timer runs a short-lived Docker container every 30 minutes during the morning and evening periods.

## Architecture

![Architecture diagram for Smart Home QA Harness](docs/assets/smart-home-qa-architecture.png)

The application runs in Docker and combines Open-Meteo outdoor data with indoor temperature and humidity from a SwitchBot Meter. API clients feed a deterministic decision engine protected by fail-safe guards; valid decisions can produce Voice Monkey Alexa announcements and mobile notifications. The QA suite covers mocked HTTP behavior, error paths, CI checks, and a real smoke test.

The diagram shows the core data flow. The deployment adds a systemd timer and host-mounted persistent notification state:

```text
systemd user timer → Docker → Open-Meteo + SwitchBot → decision engine
                                                       ↓
                             host JSON reservation → Voice Monkey `/announce` → Alexa
                                                   ↘ ntfy → phone
```

GitHub Actions runs QA only; it is not the production scheduler. AWS/Lambda/DynamoDB experimental adapters were removed to keep the published implementation aligned with the actual deployment. The current deployment is self-hosted, not serverless, and requires the PC, Docker daemon, and internet connection to be available.

External HTTP behavior is kept separate from business logic. Tests can therefore simulate timeouts, malformed responses, HTTP errors, and device failures without contacting real services.

## Engineering decision: Alexa to SwitchBot

The initial plan was to reuse the temperature sensor already available through an Echo device. During discovery, that route did not provide a suitable public integration path for reading the sensor from this Python application. Instead of coupling the project to an unofficial workaround, the MVP moved to a SwitchBot Hub Mini and Meter with a documented OpenAPI.

That decision expanded the project beyond temperature: the Meter also supplies humidity, and the same ecosystem can support future winter ventilation rules and radiator-thermostat automation. It is an example of adapting architecture after validating a real integration constraint rather than hiding the constraint in a demo.

## Decision rules

Time boundaries are inclusive. The mode is selected from today's forecast maximum, not from the calendar season. Thresholds are module-level constants: 24°C for a warm day and 60% indoor relative humidity for cool-day ventilation.

| Mode | Period | Condition | Result |
|---|---|---|---|
| Warm day: maximum ≥ 24°C | 18:00–23:00 | Inside > 24°C AND outside < inside | `OPEN_WINDOWS` |
| Warm day: maximum ≥ 24°C | 06:00–11:00 | Outside ≥ inside OR outside ≥ 24°C | `CLOSE_WINDOWS` |
| Cool day: maximum < 24°C | Morning or evening | Indoor humidity ≥ 60% | `OPEN_WINDOWS` |
| Either mode | Any other scenario | No rule matches | `NO_ACTION` |

Examples:

| Scenario | Time | Daily maximum | Outside | Inside | Humidity | Action |
|---|---:|---:|---:|---:|---:|---|
| Summer cooling | 20:00 | 27°C | 18°C | 25°C | 50% | `OPEN_WINDOWS` |
| Already at summer comfort | 20:00 | 27°C | 18°C | 24°C | 50% | `NO_ACTION` |
| Outside warmer in morning | 08:00 | 27°C | 23°C | 22°C | 50% | `CLOSE_WINDOWS` |
| Cool day, high humidity | 08:00 | 18°C | 10°C | 21°C | 65% | `OPEN_WINDOWS` |
| Cool day, normal humidity | 20:00 | 18°C | 10°C | 21°C | 59.9% | `NO_ACTION` |
| Exact warm-day boundary | 08:00 | 24°C | 10°C | 21°C | 70% | `NO_ACTION` |

Cool-day recommendations are intended for short, manually supervised Stoßlüften, not leaving windows open all night. The MVP does not measure window state, schedule a closing reminder, or control radiator thermostats. Room-specific winter comfort temperatures (for example 20°C) are future configuration, not a currently enforced rule. Indoor humidity alone does not prove that outdoor air will reduce moisture; outdoor moisture/dew-point comparison is a planned refinement.

## Reliability behavior

Clients translate library and provider failures into application-level exceptions containing:

- a stable error code;
- a readable message;
- a `retryable` flag.

Covered failure scenarios include:

- request timeout and connection failure;
- HTTP 401, 429, and 500 responses;
- malformed JSON and changed payload structure;
- invalid temperature, humidity, timestamp, and device identifiers;
- SwitchBot application errors inside HTTP 200 responses;
- SwitchBot response data belonging to a different device;
- webhook failure after a valid recommendation.

The orchestrator stops safely when required data is unavailable. It does not call the decision engine or webhook after an upstream failure, and it marks a webhook as sent only after the request succeeds.

## Notification deduplication

The MVP creates one notification key per date and action period:

```text
2026-08-30:morning
2026-08-30:evening
```

The period is derived from the execution time, not from the action: opening windows can now be recommended in either period. Repeated executions suppress additional notifications, allowing at most one reserved attempt per period (up to two per day, not two mandatory notifications).

The injected `FileNotificationStore` writes keys to `.state/notifications.json` under an exclusive local file lock. It flushes a uniquely named temporary file before atomically replacing the target, so overlapping local processes cannot both reserve the same key or expose a partially written target. Docker mounts that directory from the host, so state survives container removal and restarts.

Well-formed dated reservation keys are retained for 90 days relative to the newest reservation being attempted and then removed on a later reservation. Unrecognized legacy keys are retained rather than deleted during migration. Operational-alert state retains only active failures: an entry is removed after its first healthy recovery evaluation. Persistent `.lock` files contain no application data and may remain in `.state`.

The reservation is persisted **before** the webhook. This favors avoiding duplicate notifications: if sending fails or the process crashes after reserving, another execution in the same period is suppressed. It does not guarantee delivery or exactly-once behavior. The JSON adapter supports concurrent processes on one Linux host. The lock is local to the mounted filesystem; distributed writers on different hosts remain out of scope. systemd also avoids starting a second instance of the same active service.

## Operational logging and failure alerts

Every scheduled runner writes one JSON object per controlled home, room, or
heating zone. Schema version `1` has the same required operational fields for
ventilation, heating, humidifiers, weather, and Meter reads:

```json
{
  "schema_version": 1,
  "event": "operational_cycle",
  "timestamp": "2026-10-21T05:00:00+02:00",
  "subsystem": "heating",
  "zone": "bedroom",
  "decision": "OFF",
  "command_status": "not_required",
  "confirmation_status": "confirmed",
  "error_code": null,
  "alert": {
    "status": "healthy",
    "consecutive_failures": 0,
    "notification_required": false
  }
}
```

Only logical room and zone names are logged. Credentials, Meter IDs, relay
IDs, humidifier CIDs, and provider responses are excluded by construction.
Optional measurements contain only environmental values.

Set `OPERATIONAL_ALERT_STATE_FILE=/app/.state/operational-alerts.json` and
mount the host `.state` directory in every scheduled container. After three
identical consecutive failures by default, `notification_required` becomes
true once. Further unchanged failures use `ongoing` without requesting another
notification. The first healthy cycle uses `recovered` and requests one
recovery notification; later healthy cycles stay quiet. Change the threshold
with `OPERATIONAL_ALERT_AFTER_CONSECUTIVE_FAILURES`.

The runner exposes this policy as structured data for a journal monitor or a
future dashboard. Optional ntfy delivery turns the one-time failure and recovery
transitions into phone notifications without changing actuator decisions.
If alert-state parsing or persistence fails, the control result is still
logged with an `observability_error_code`, and actuator behavior is unchanged.
Malformed target files are never overwritten automatically. Stop the relevant
timers, preserve the invalid file for diagnosis, and move it aside before a
deliberate safe reset. Orphaned uniquely named `.tmp` files from an interrupted
pre-replacement write are ignored and may be removed while the timers are
stopped.

### ntfy operational notifications

The scheduled runners can publish authenticated JSON messages to a protected
ntfy topic. Install the ntfy phone app, reserve a private topic, grant an access
token permission to publish to it, and subscribe the phone to that topic. Keep
the topic and token in `.env`; neither value is included in operational events.

```text
NTFY_ENABLED=true
NTFY_BASE_URL=https://ntfy.sh
NTFY_TOPIC=<private-topic>
NTFY_ACCESS_TOKEN=<publish-capable-token>
```

When a failure first reaches `OPERATIONAL_ALERT_AFTER_CONSECUTIVE_FAILURES`,
ntfy receives one high-priority Portuguese notification. Unchanged ongoing
failures remain quiet. The first healthy cycle after an alerted failure sends
one normal-priority recovery notification. Each event records only a redacted
`notification_delivery` result (`succeeded`, `failed`, `disabled`, or
`not_required`) and a stable error code. A failed request is contained and does
not change the control result. Durable retries after a failed request belong to
REQ-NTF-004 and are not yet enabled.

Leave `NTFY_ENABLED=false` until the protected topic, token, and phone
subscription have all been verified. Enabling with incomplete or invalid
configuration fails the notification attempt safely with
`NTFY_CONFIGURATION_INVALID`.

### Alexa announcements through Voice Monkey

Resident-facing speech uses the Voice Monkey v3 `/announce` endpoint. One
Speaker ID replaces the former action-specific Routine Trigger IDs, while the
announcement text is selected locally. Create or select a Voice Monkey Speaker
for the desired Echo or Alexa speaker group and configure:

```text
VOICE_MONKEY_API_TOKEN=<private-token>
VOICE_MONKEY_SPEAKER_DEVICE_ID=<speaker-id>
VOICE_MONKEY_OPERATIONAL_ALERTS_ENABLED=false
```

The Speaker ID is not interchangeable with the old open/close Monkey trigger
IDs. Window recommendations use the shared Speaker automatically. Set
`VOICE_MONKEY_OPERATIONAL_ALERTS_ENABLED=true` only after that path has been
validated to enable humidifier alerts.

A humidifier announcement is eligible only when its existing operational-alert
state first reaches the persistent-failure threshold. It asks residents to
check the humidifier and names the room. Ongoing failures and recovery events
remain silent on Alexa; ntfy delivery stays independent. Voice delivery errors
are contained and represented by a stable redacted code, so they cannot stop
the room-control cycle.

The Voice Monkey Free plan currently includes 200 sends per month, and every
Speaker request counts. The existing reservation state suppresses repeated
window announcements, while the operational-alert state emits at most one
humidifier announcement per persistent-failure lifecycle. Prefer a single
multi-room Alexa speaker group when the same message should reach several
Echos, and review provider usage before enabling more categories.

Useful journal queries:

```bash
journalctl --user \
  -u smart-home-qa.service \
  -u smart-home-room-control.service \
  -u smart-home-heating.service \
  --since "24 hours ago" -o cat --no-pager

journalctl --user \
  -u smart-home-room-control.service \
  -u smart-home-heating.service \
  --since "24 hours ago" -o cat --no-pager \
  | jq 'select(.alert.notification_required == true)'
```

## Quality gates

- Python 3.12
- pytest unit tests
- offline component-integration tests using the real parser, decision engine, orchestrator, notifier, and file store
- all external HTTP calls mocked with `responses` or `unittest.mock`
- branch coverage enabled
- minimum total coverage: 90%
- 100% test pass rate required
- GitHub Actions on pushes to `main` and pull requests
- read-only real-device smoke test kept outside CI
- opt-in end-to-end smoke test with an explicit interactive confirmation

Current local result:

```text
459 passed
93.65% total line/branch coverage
100% orchestrator coverage
```

## Local setup

Copy the example configuration and provide local values:

```bash
cp .env.example .env
```

The SwitchBot device ID must be written without MAC-address separators:

```text
App: AA:BB:CC:DD:EE:FF
API: AABBCCDDEEFF
```

Never commit `.env`. It is ignored by Git; `.env.example` contains names and safe examples only.

Protect the secrets file with `chmod 600 .env`. `.dockerignore` excludes secrets, notification state, Git metadata, and generated artifacts from the Docker build context.

## Local production execution

`Dockerfile.runtime` installs the application at build time and runs `scripts/run_scheduled_control.py`. The container never forces a decision. Build a candidate without overwriting the operational `runtime` tag:

```bash
docker build -f Dockerfile.runtime -t smart-home-qa-harness:candidate .
```

A candidate execution uses real APIs and can send a real Alexa notification when a rule matches:

```bash
mkdir -p .state
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --env-file .env \
  -v "$PWD/.state:/app/.state" \
  smart-home-qa-harness:candidate
```

Keep `.state` owned by the host user. Do not share production state with tests; integration tests use pytest's temporary directories.

### systemd scheduling

Versioned unit examples are in `deploy/systemd/`. Adjust the repository path, Docker path, and UID:GID before copying them into `~/.config/systemd/user/`. The timer uses the host's local timezone; this deployment expects Europe/Berlin.

- Morning: 06:00, 06:30, …, 10:30.
- Evening: 18:00, 18:30, …, 22:30.
- Exact 11:00/23:00 runs are omitted because startup delay would put execution past the inclusive boundary.
- `Persistent=true` can catch up a missed run; outside permitted periods the decision engine returns `NO_ACTION`.

After installing the units and a tested `runtime` image:

```bash
systemd-analyze --user verify ~/.config/systemd/user/smart-home-qa.{service,timer}
systemctl --user daemon-reload
systemctl --user enable --now smart-home-qa.timer
sudo loginctl enable-linger "$USER"
systemctl --user list-timers smart-home-qa.timer
journalctl --user -u smart-home-qa.service -n 30 --no-pager
```

The room-aware humidifier runner has its own five-minute timer because its
11:30–14:00 and 19:00–08:00 operating periods differ from the ventilation
notification schedule. Install it only after real-device verification and
after explicitly setting `ALLOW_REAL_HUMIDIFIER_COMMANDS=true` in the protected
runtime `.env`:

```bash
cp deploy/systemd/smart-home-room-control.{service,timer} \
  ~/.config/systemd/user/
systemd-analyze --user verify \
  ~/.config/systemd/user/smart-home-room-control.{service,timer}
systemctl --user daemon-reload
systemctl --user enable --now smart-home-room-control.timer
systemctl --user list-timers smart-home-room-control.timer
journalctl --user -u smart-home-room-control.service -n 30 --no-pager
```

The runner evaluates the time and humidity rules on every invocation. Outside
the allowed humidifier periods it requests the safe `OFF` state. Disable the
automation with `systemctl --user disable --now
smart-home-room-control.timer`.

Linger keeps the user manager available after logout and at boot; it does not prevent PC suspension. A successful oneshot service returns to `inactive (dead)`, while the timer stays `active (waiting)`. Ensure Docker starts at boot. To stop scheduling: `systemctl --user disable --now smart-home-qa.timer`.

### Ntfy Raspberry Pi heartbeat

The heartbeat is a dead-man switch backed by ntfy scheduled delivery. Every
ten minutes, `smart-home-ntfy-heartbeat.timer` replaces one notification with
the stable sequence ID `smart-home-pi-heartbeat` and postpones its delivery by
20 minutes. If the Pi, Docker, timer, network, or ntfy publishing path stops
working, no further replacement arrives and ntfy sends the pending alert. The
alert therefore does not depend on code continuing to run on the Pi.

Enable the feature only after the existing ntfy connection has been validated:

```dotenv
NTFY_ENABLED=true
NTFY_HEARTBEAT_ENABLED=true
NTFY_HEARTBEAT_DELAY_SECONDS=1200
NTFY_HEARTBEAT_STATE_FILE=/app/.state/ntfy-heartbeat.json
# Optional until the dashboard is deployed:
DASHBOARD_URL=http://smart-home.local/
```

`DASHBOARD_URL` accepts an HTTP or HTTPS URL and becomes the notification's
tap target. The ntfy topic and token remain secret in `.env`; heartbeat state
contains only timestamps and maintenance flags.

Install and inspect the dedicated user timer:

```bash
cp deploy/systemd/smart-home-ntfy-heartbeat.{service,timer} \
  ~/.config/systemd/user/
systemd-analyze --user verify \
  ~/.config/systemd/user/smart-home-ntfy-heartbeat.{service,timer}
systemctl --user daemon-reload
systemctl --user enable --now smart-home-ntfy-heartbeat.timer
systemctl --user start smart-home-ntfy-heartbeat.service
journalctl --user -u smart-home-ntfy-heartbeat.service -n 20 --no-pager
```

For planned maintenance, run the container with the same protected environment
and state mount, changing the final action to `pause`. This cancels the pending
ntfy alert; normal timer invocations then remain paused. Use `resume` to renew
the alert and leave maintenance mode:

```bash
docker run --rm --user "$(id -u):$(id -g)" --env-file .env \
  -v "$PWD/.state:/app/.state" smart-home-qa-harness:runtime \
  python scripts/run_ntfy_heartbeat.py pause

docker run --rm --user "$(id -u):$(id -g)" --env-file .env \
  -v "$PWD/.state:/app/.state" smart-home-qa-harness:runtime \
  python scripts/run_ntfy_heartbeat.py resume
```

Each invocation logs one redacted JSON event. A failed renewal exits non-zero
and never advances the persisted successful deadline. When the Pi returns
after a deadline, it emits one recovery notification and renews the next
scheduled alert.

#### Diagnosing the nightly heartbeat gap

The original schedule renewed the heartbeat every five minutes with a
15-minute deadline. In production, the timer continued to execute but every
renewal failed with the retryable `NTFY_HEARTBEAT_HTTP_ERROR` during a repeatable
nightly window. On 2026-12-09 the first failure was at 01:05 CET, the final
failure was at 04:15 CET, and renewal recovered at 04:20 CET. The Pi had not
rebooted, its Ethernet interface remained up, other systemd timers continued
to run, and no cron, suspend, or nighttime stop rule was configured.

The timing exposed a quota problem rather than a Pi outage. The free ntfy.sh
tier allows 250 messages per rolling day, while a five-minute heartbeat alone
publishes 288 messages per day (`24 * 60 / 5`). The first 250 renewals consume
20 hours and 50 minutes, leaving a gap of about 3 hours and 10 minutes before
the quota becomes available again. That matches the observed failure window.
The retryable HTTP classification further narrows the server response to HTTP
429 or 5xx; the regular daily pattern and quota arithmetic identify HTTP 429
as the operational cause even though the current redacted log does not retain
the exact status code.

The ten-minute schedule reduces normal heartbeat traffic to 144 messages per
day and leaves 106 messages of the free quota for operational failure and
recovery notifications. The pending alert was moved to 20 minutes so one
missed execution does not produce a false outage. After deploying this change,
copy both updated systemd unit files, reload the user manager, restart the
timer, and update the protected runtime setting:

```bash
sed -i 's/^NTFY_HEARTBEAT_DELAY_SECONDS=.*/NTFY_HEARTBEAT_DELAY_SECONDS=1200/' .env
cp deploy/systemd/smart-home-ntfy-heartbeat.{service,timer} \
  ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user restart smart-home-ntfy-heartbeat.timer
systemctl --user start smart-home-ntfy-heartbeat.service
systemctl --user list-timers smart-home-ntfy-heartbeat.timer
journalctl --user -u smart-home-ntfy-heartbeat.service -n 20 --no-pager
```

The advanced diagnostics backlog requirement tracks retaining safe HTTP status
and rate-limit metadata so a future quota incident can be confirmed directly
from the journal without exposing the ntfy topic or access token.

### Controlled release and rollback

Develop on a feature branch, run the full quality gate, and merge the reviewed change into `main`. Build releases from the clean, tested main commit using a commit-specific image tag. Validate the candidate before changing `runtime`.

`scripts/test_and_deploy.example.sh` is the portfolio-safe reference for this
release flow. It contains no private network address or credentials. Create an
ignored local wrapper or copy named `scripts/test_and_deploy.sh`, then configure
the target through `DEPLOY_HOST` and `DEPLOY_DIR`. For example:

```bash
cp scripts/test_and_deploy.example.sh scripts/test_and_deploy.sh
chmod +x scripts/test_and_deploy.sh
DEPLOY_HOST=pi@raspberrypi.local ./scripts/test_and_deploy.sh --dry-run
```

The local `scripts/test_and_deploy.sh` is ignored by Git so deployment-specific
defaults can remain private. Rehearse the quality gate and read-only remote
inspection without changing the Pi:

```bash
./scripts/test_and_deploy.sh --dry-run
```

An intentional deployment must run from a clean checkout whose `HEAD` is the
latest commit of `origin/main`:

```bash
git switch main
git pull --ff-only origin main
./scripts/test_and_deploy.sh
```

The script runs the Python 3.12 quality gate locally, refuses a dirty local or
remote worktree, updates the Pi with a fast-forward-only merge, and builds an
image tagged with the 12-character commit SHA. It verifies the image revision
label and imports the installed application without loading `.env` or running
the control entry point. Only after those checks pass does it preserve the
previous `runtime` image as `rollback` and promote the tested image to both
`candidate` and `runtime`.

The dry-run may be used while developing the script and therefore reports,
rather than rejects, local changes. It never fetches or merges on the Pi,
builds an image there, or changes Docker tags. A real deployment rejects local
changes and requires the exact latest `origin/main` commit.

```bash
# Manual rollback after a failed production observation.
docker tag smart-home-qa-harness:runtime smart-home-qa-harness:failed
docker tag smart-home-qa-harness:rollback smart-home-qa-harness:runtime
```

The next timer execution uses the promoted or restored image. Switching
branches or editing source files does not change an already built image. To
inspect the revision currently promoted on the Pi:

```bash
docker image inspect smart-home-qa-harness:runtime \
  --format '{{ index .Config.Labels "org.opencontainers.image.revision" }}'
```

The equivalent manual promotion remains:

```bash
docker tag smart-home-qa-harness:runtime smart-home-qa-harness:rollback
docker tag smart-home-qa-harness:candidate smart-home-qa-harness:runtime
```

## Run the quality gate locally

Install the development dependencies and run the tests with branch coverage:

```bash
python -m pip install -r requirements-dev.txt
pytest --cov=smart_home_qa_harness --cov-report=term-missing
```

## Run the quality gate with Docker

Docker provides the required Python 3.12 runtime without changing the host Python installation:

```bash
docker run --rm \
  -v "$PWD:/app" \
  -w /app \
  python:3.12-slim \
  sh -c "pip install -q -r requirements-dev.txt && pytest \
    --cov=smart_home_qa_harness \
    --cov-report=term-missing"
```

## Read-only SwitchBot smoke test

The smoke test makes one real GET request to the configured SwitchBot Meter. It does not invoke Voice Monkey or Alexa.

```bash
docker run --rm \
  --env-file .env \
  -v "$PWD:/app" \
  -w /app \
  python:3.12-slim \
  sh -c "pip install -q -e . && python scripts/smoke_test_switchbot.py"
```

The smoke test is intentionally excluded from CI because it requires secrets, internet access, and online hardware.

## Room-aware ventilation and humidifier control

The room-aware path uses the numbered `ROOM_*` registry in `.env`. Every room
has exactly one Meter. `HAS_WINDOW=true` opts a room into ventilation, while
`HUMIDIFIER_PROVIDER` plus `HUMIDIFIER_DEVICE_ID` opt it into humidifier
control. This keeps the physical room/device mapping separate from the rules
that consume it. The room-level controller uses one provider-neutral contract;
SwitchBot Plug Mini and VeSync/Levoit are concrete adapters.

One cycle reads every configured Meter once. During a ventilation period it
evaluates every room with a window and groups all matching rooms into one
recommendation. A missing room reading is reported without preventing valid
rooms from being evaluated. The current production Alexa runner remains on the
legacy single-room path until dynamic room announcements are configured.

Humidifiers are allowed during the nap period `[11:30, 14:00)` and the
cross-midnight night period `[19:00, 08:00)`. The configured comfort band is
52.5% through 57.5% relative humidity: humidifiers turn on below 52.5%, turn
off at or above 57.5%, and retain their previous state between those limits.
Outside the allowed periods, or when the Meter reading is unavailable, the
safe desired state is off.

The new runner is dry-run by default:

```bash
PYTHONPATH=src python scripts/run_room_control.py
```

Real plug commands require the explicit environment gate:

```bash
ALLOW_REAL_HUMIDIFIER_COMMANDS=true \
  PYTHONPATH=src python scripts/run_room_control.py
```

After a SwitchBot command, the controller reads the plug status again and
reports `HUMIDIFIER_STATE_NOT_CONFIRMED` if the provider does not confirm the
requested physical state. Because cloud providers can briefly return stale
state, the controller retries confirmation after each delay configured in
`HUMIDIFIER_CONFIRMATION_RETRY_DELAYS_SECONDS` (for example,
`2,5,10,15`). It stops as soon as the desired state is confirmed; providers
that cannot confirm physical state are not polled repeatedly.
VeSync uses a different stability path: the command intent is durably reserved
before actuation, an accepted command remains pending without being resent,
and later five-minute cycles confirm it. `HUMIDIFIER_CONFIRMATION_DEADLINE_SECONDS`
defaults to 600 seconds; only an unresolved command beyond that deadline is
reported as `HUMIDIFIER_STATE_NOT_CONFIRMED`. Pending state is stored at
`HUMIDIFIER_COMMAND_STATE_FILE` and contains logical room names, never VeSync
credentials or device identifiers.
The Plug Mini's instantaneous power can independently confirm whether a
non-API humidifier is electrically off or running. Confirmation remains
disabled until all three room-specific calibration values are configured:
`ROOM_N_HUMIDIFIER_POWER_OFF_MAX_WATTS`,
`ROOM_N_HUMIDIFIER_POWER_RUNNING_MIN_WATTS`, and
`ROOM_N_HUMIDIFIER_POWER_RUNNING_MAX_WATTS`. Values between the OFF and
running ranges, or above the running range, remain ambiguous. A relay that is
already in the desired state is never toggled again merely because electrical
operation is unconfirmed; the cycle instead reports
`HUMIDIFIER_OPERATION_NOT_CONFIRMED`. Power, classification, and confirmation
are emitted in structured redacted events. Low-water inference remains a
separate calibrated requirement and this version does not send a water
notification.

For each Levoit humidifier registered in VeSync, configure
`ROOM_N_HUMIDIFIER_PROVIDER=vesync` and use that device's distinct VeSync CID
as `ROOM_N_HUMIDIFIER_DEVICE_ID`. Multiple rooms may share the same VeSync
account and regional settings, while the room registry prevents one CID from
being assigned twice. The adapter also requires `VESYNC_USERNAME`,
`VESYNC_PASSWORD`, `VESYNC_COUNTRY_CODE`, and `VESYNC_TIME_ZONE`. VeSync is a
cloud integration, so the application and both humidifiers need internet
access. `VESYNC_TIMEOUT_SECONDS` bounds every cloud operation. All five
`VESYNC_*` values come from runtime environment configuration; the adapter has
no built-in region, timezone, timeout, username, or password fallback.

The VeSync adapter reads each selected humidifier before a decision and sends
only the allow-listed power operation when the desired state differs. All
VeSync rooms in one execution share one authenticated session and one device
inventory fetch; device updates and failures remain isolated by room. Authentication,
timeout, rate-limit, malformed-response, missing-device, offline-device, and
rejected-command failures are returned as structured error codes. Dry-run is
still the default and never sends a power command.

List the humidifiers visible to the configured account without exposing full
CIDs:

```bash
docker run --rm \
  --env-file .env \
  smart-home-qa-harness:candidate \
  python scripts/list_vesync_humidifiers.py
```

## Heating relay dry-run and controlled command

Enable and configure the required `HEATING_ZONE_*` entries in `.env`. Disabled
zones may remain incomplete. Each enabled zone maps one SwitchBot Meter to one
channel of a Relay Switch 2PM. The heating command is safe by default: it reads
the real Meter and relay status, prints the decision, and does not change the
relay.

```bash
docker run --rm \
  --env-file .env \
  -v "$PWD:/app" \
  -w /app \
  python:3.12-slim \
  sh -c "pip install -q -e . && python scripts/run_heating_control.py \
    --zone children-room"
```

A real command requires all three controls: `--apply`,
`ALLOW_REAL_HEATING_COMMANDS=true`, and the exact interactive confirmation.
The application reads the selected channel again after the command and fails
if the requested state is not confirmed.

```bash
docker run --rm -it \
  --env-file .env \
  --env ALLOW_REAL_HEATING_COMMANDS=true \
  -v "$PWD:/app" \
  -w /app \
  python:3.12-slim \
  sh -c "pip install -q -e . && python scripts/run_heating_control.py \
    --zone children-room --apply"
```

Do not schedule the `--apply` command until every zone has been verified in
dry-run mode against its physical relay device, channel, and Meter.

### Scheduled multi-zone heating

The scheduled runner controls only zones that are both enabled and present in
the comma-separated `HEATING_SCHEDULED_ZONES` allowlist. For example:

```text
HEATING_SCHEDULED_ZONES=shower-bathroom,kitchen,living-room,bathtub-bathroom,bedroom,children-room
ALLOW_REAL_HEATING_COMMANDS=true
```

The allowlist must be present and non-empty. Unknown, duplicate, disabled, or
incompletely configured scheduled zones fail closed before any command is
sent. Enabled zones not present in the allowlist are not evaluated. Duplicate
zone names and duplicate Relay ID/channel assignments are also rejected.

Each zone may optionally replace its fixed target with a daily wall-clock
profile. Entries use local time in `HH:MM=target` form and repeat every day:

```text
HEATING_MINIMUM_TARGET_TEMPERATURE=16
HEATING_ZONE_5_TEMPERATURE_PROFILE=00:00=18,05:30=20,22:00=18
HEATING_ZONE_6_TEMPERATURE_PROFILE=00:00=17,02:00=18,07:00=20,19:00=17
```

The active entry is the latest transition at or before the current local time;
before the first transition, the last entry from the previous day remains
active. An empty profile keeps `HEATING_ZONE_*_TARGET_TEMPERATURE` active all
day. Malformed profiles, duplicate transition times, non-finite values, and
targets below `HEATING_MINIMUM_TARGET_TEMPERATURE` fail closed before any relay
command. With the standard `0.5` °C hysteresis, a target of `18` °C turns the
heater on at `17.5` °C and off at `18` °C.

Each execution evaluates every scheduled zone independently and writes one
versioned JSON result per zone to the systemd journal. A failure in one zone does not
prevent the remaining zones from reaching a safe decision, but the process
returns a failure status if any zone fails. Real commands still require
`ALLOW_REAL_HEATING_COMMANDS=true`. The timer runs every five minutes and
systemd does not start another instance while the oneshot service is active.

Review and install the versioned units only after validating the candidate
image and one manual real command:

```bash
cp deploy/systemd/smart-home-heating.{service,timer} \
  ~/.config/systemd/user/
systemd-analyze --user verify \
  ~/.config/systemd/user/smart-home-heating.{service,timer}
systemctl --user daemon-reload
systemctl --user enable --now smart-home-heating.timer
systemctl --user list-timers smart-home-heating.timer
journalctl --user -u smart-home-heating.service -n 30 --no-pager
```

Emergency stop:

```bash
systemctl --user disable --now smart-home-heating.timer
```

After stopping the timer, set `ALLOW_REAL_HEATING_COMMANDS=false` in the
protected runtime environment before investigating a failure.

## End-to-end Alexa smoke test

The end-to-end script reads current Open-Meteo data and the real SwitchBot Meter, runs the decision engine, and can continue through Voice Monkey to a dynamic Alexa announcement.

Its default mode is safe: it prints the real measurements and decision but does not enable an announcement.

```bash
docker run --rm \
  --env-file .env \
  -v "$PWD:/app" \
  -w /app \
  python:3.12-slim \
  sh -c "pip install -q -e . && python scripts/smoke_test_end_to_end.py"
```

The live path requires two explicit controls: `ALLOW_REAL_ALEXA_TRIGGER=true` and an interactive action-specific confirmation. A forced action is available only for connectivity testing outside the normal morning/evening decision periods:

```bash
docker run --rm -it \
  --env-file .env \
  --env ALLOW_REAL_ALEXA_TRIGGER=true \
  --env SMOKE_FORCE_ACTION=OPEN_WINDOWS \
  -v "$PWD:/app" \
  -w /app \
  python:3.12-slim \
  sh -c "pip install -q -e . && python scripts/smoke_test_end_to_end.py"
```

The script then requires the operator to type the exact confirmation, for example `TRIGGER OPEN_WINDOWS`. Forced smoke actions do not modify or bypass the production decision engine; the override exists only in this manual script and is clearly reported in its output.

The previous trigger path was manually verified against real hardware and services. The new `/announce` path remains opt-in and must be revalidated with the configured Speaker before production activation. Real readings, credentials, and device identifiers are intentionally not stored in the repository.

## Project structure

```text
src/smart_home_qa_harness/
├── application.py                 # Configuration and application wiring
├── decision_engine.py             # Pure window decision rules
├── room_config.py                  # Shared room-to-device registry
├── ventilation_engine.py           # Room-aware ventilation decisions
├── room_ventilation_control.py     # Multi-room aggregation and failures
├── humidifier_engine.py            # Schedule and humidity hysteresis
├── humidifier_control.py           # Safe plug command orchestration
├── humidifier_provider.py          # Provider-neutral control contract
├── switchbot_plug_client.py        # Plug Mini EU status and commands
├── switchbot_humidifier_provider.py # SwitchBot implementation of the contract
├── vesync_humidifier_provider.py   # Levoit/VeSync implementation
├── room_control_application.py     # Shared Meter reads and controller wiring
├── inside_environment_client.py   # Static and SwitchBot providers
├── orchestrator.py                # Safe workflow and deduplication
├── notification_store.py          # Persistent JSON reservation adapter
├── weather_client.py              # Open-Meteo client
└── webhook_notifier.py            # Voice Monkey integration

tests/unit/                         # Deterministic unit tests and HTTP mocks
tests/integration/                  # Real component wiring with mocked HTTP
deploy/systemd/                     # Local service and timer examples
Dockerfile.runtime                  # Production image, dependencies installed once
scripts/run_scheduled_control.py    # One non-interactive control cycle
scripts/run_room_control.py         # Dry-run-first room-aware control cycle
scripts/list_vesync_humidifiers.py  # Redacted VeSync device discovery
scripts/smoke_test_switchbot.py     # Manual read-only hardware verification
scripts/smoke_test_end_to_end.py    # Opt-in Alexa end-to-end verification
.github/workflows/qa_pipeline.yml   # CI quality gate
```

## Current scope and roadmap

The repository is a self-hosted MVP with persistent notification state and forecast-selected cooling/humidity rules. The previous temperature-only Docker deployment has been manually verified through Alexa and mobile notifications. The seasonal revision is validated offline; real-device verification and image promotion remain separate release steps.

Planned improvements:

- outdoor humidity/dew-point comparison for more informed winter ventilation;
- room-specific winter comfort temperatures and closing reminders;
- calibrated humidifier load detection and low-water notifications;
- dynamic Alexa announcements containing the affected room names;
- notification delivery recovery and state retention/concurrency improvements;
- integration with the installed SwitchBot radiator thermostats.
