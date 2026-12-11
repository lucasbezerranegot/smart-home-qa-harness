# REQ-NTF-006 — Announce actionable humidifier failures through Alexa

**Lifecycle status:** In progress on `codex/alexa-notification-policy`

**Publication status:** Published as [GitHub Issue #66](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/66).

## Origin and rationale

Residents may not notice an ntfy operational alert while they are at home. A
humidifier failure often requires a physical action such as checking water,
power, connectivity, or the device itself. Alexa should announce the affected
room and ask a resident to inspect the humidifier when the existing monitoring
policy has enough evidence to classify the failure as persistent.

## User story

As a resident, I want Alexa to tell me which humidifier needs attention so that
I can inspect it promptly without reading technical notifications.

## Acceptance criteria

- [x] Given a humidifier reaches the existing persistent-failure notification
  threshold, when Alexa delivery is enabled, then one Portuguese announcement
  must ask residents to check the humidifier and name the affected room.
- [x] Given a transient failure below the operational-alert threshold, then no
  Alexa announcement must be made.
- [x] Given the same failure remains ongoing, repeated control cycles must not
  repeat the announcement.
- [x] Given a different humidifier fails, it must have an independent
  notification identity and may produce its own room-specific announcement.
- [x] Given Alexa delivery fails, humidifier control and ntfy operational
  notification delivery must continue independently and the voice-delivery
  failure must be represented by a stable redacted error code.
- [x] Given the humidifier recovers, the failure announcement must become
  eligible again only after a later, newly detected persistent failure.
- [x] Automated tests must cover threshold, deduplication, room wording,
  concurrent room failures, delivery failure, and re-arming after recovery.

## Safety and failure behavior

Alexa must never claim a specific physical cause that has not been confirmed.
The message must request inspection rather than claiming that a tank is empty,
the device is offline, or humidity control has stopped. Voice delivery must not
issue or repeat device commands, block the control cycle, or expose provider
credentials and device identifiers.

## Out of scope

Diagnosing the physical cause; changing humidifier retry or control behavior;
low-water inference before REQ-HUM-003 is satisfied; implementing quiet hours,
per-room speaker routing, or channel escalation inside this requirement;
replacing ntfy operational notifications. Those shared notification policies
are specified by REQ-NTF-007, REQ-NTF-008, REQ-NTF-010, and REQ-NTF-011.

## Proposed Voice Monkey integration

Use the Voice Monkey v3 `/announce` endpoint for resident-facing speech. The
previous `/trigger` adapter selected one of two fixed routine-trigger device
IDs and has been replaced for all resident-facing speech. Announcements carry
validated dynamic `speech`, an explicitly
routed Speaker ID, and optional language or chime metadata. A shared typed
announcement adapter should serve humidifier, ventilation, heating, and
recovery alerts so each subsystem does not build provider payloads directly.

The adapter classifies HTTP 429 throttle and monthly-quota responses separately
and logs only stable redacted outcomes. Multi-Speaker partial results and
provider-supplied retry lockout handling remain follow-up resilience work.
Notification policy must decide whether to speak before calling the adapter;
Voice Monkey is a delivery provider, not the owner of cooldown, quiet-hours,
priority, recovery, or escalation state.

## Traceability

Code: `webhook_notifier.py`, `voice_operational_notifications.py`, and
`run_room_control.py`. Tests: `test_webhook_notifier.py`,
`test_voice_operational_notifications.py`, and existing operational-alert state
tests. Pull request: branch `codex/alexa-notification-policy`.

## Dependencies and related requirements

Depends on REQ-OBS-001, REQ-NTF-001, REQ-NTF-002, REQ-NTF-003, and
REQ-NTF-005. Related to REQ-HUM-003, REQ-HUM-011, REQ-NTF-007,
REQ-NTF-008, REQ-NTF-010, and REQ-NTF-011.
