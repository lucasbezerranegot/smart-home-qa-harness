# REQ-OBS-004 — Keep the ntfy heartbeat within the shared daily message budget

**Lifecycle status:** In progress

**Publication status:** Published as [GitHub Issue #65](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/65).

## Origin and rationale

This reliability requirement was discovered from a production incident. The
ntfy.sh free tier allows 250 messages per rolling day. The original Raspberry
Pi heartbeat renewed every five minutes and therefore attempted 288 heartbeat
publications per day before any operational notifications. Production evidence
showed a repeatable nightly HTTP failure window of about three hours and ten
minutes while the Pi, Ethernet, systemd timer, and other automations remained
healthy.

## System objective

The Raspberry Pi heartbeat must remain within the shared ntfy message budget
so that genuine Pi outages and home-automation failures can still notify
residents throughout the entire day.

## Acceptance criteria

- [ ] Given the public ntfy.sh free-tier budget of 250 daily messages, when the
  heartbeat runs continuously for 24 hours, then its normal renewals must
  consume no more than 144 messages.
- [ ] Given the heartbeat is healthy, when its timer runs, then it must renew
  every ten minutes using the same stable sequence ID.
- [ ] Given one scheduled renewal is missed, when fewer than 20 minutes have
  elapsed since the last successful renewal, then the pending dead-man alert
  must not be delivered.
- [ ] Given no successful renewal arrives for 20 minutes, when ntfy reaches the
  scheduled deadline, then the existing Raspberry Pi outage alert remains
  eligible for delivery.
- [ ] Given operational failure or recovery notifications are emitted, then at
  least 106 messages of the documented free daily budget remain available
  after normal heartbeat renewals.
- [ ] The example environment, versioned systemd timer, and README must agree
  on the ten-minute cadence and 20-minute deadline.
- [ ] Deterministic tests must verify the default deadline and renewal behavior
  without contacting ntfy.
- [ ] Operational documentation must record the observed failure window, the
  evidence that ruled out a Pi outage, the quota calculation, the remediation,
  and the post-deployment inspection commands.

## Safety and failure behavior

The change must preserve the stable heartbeat sequence ID, authenticated ntfy
delivery, persistent successful-deadline state, pause/resume behavior,
redaction, and fail-safe non-zero exit on failed renewal. It must not delete or
weaken operational failure notifications. Missing one ten-minute invocation
must not create a false outage, while two consecutive missed invocations must
leave the external dead-man alert capable of firing.

## Out of scope

Purchasing a paid ntfy tier; self-hosting ntfy; changing operational-alert
deduplication; implementing richer HTTP/rate-limit diagnostics; dynamically
adapting cadence from response headers; changing the ntfy topic or token.

## Traceability

- Branch: `codex/heartbeat-quota-budget`
- Code: `src/smart_home_qa_harness/ntfy_heartbeat.py`
- Deployment: `deploy/systemd/smart-home-ntfy-heartbeat.timer`
- Tests: `tests/unit/test_ntfy_heartbeat.py`
- Documentation: `README.md`, `.env.example`
- Pull request: TBD

## Dependencies and related requirements

Extends REQ-OBS-002. Related to REQ-NTF-005, REQ-OBS-003, and REQ-OPS-001.
