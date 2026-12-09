# REQ-NTF-006 — Announce actionable humidifier failures through Alexa

**Lifecycle status:** Planned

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

- [ ] Given a humidifier reaches the existing persistent-failure notification
  threshold, when Alexa delivery is enabled, then one Portuguese announcement
  must ask residents to check the humidifier and name the affected room.
- [ ] Given a transient failure below the operational-alert threshold, then no
  Alexa announcement must be made.
- [ ] Given the same failure remains ongoing, repeated control cycles must not
  repeat the announcement.
- [ ] Given a different humidifier fails, it must have an independent
  notification identity and may produce its own room-specific announcement.
- [ ] Given Alexa delivery fails, humidifier control and ntfy operational
  notification delivery must continue independently and the voice-delivery
  failure must be represented by a stable redacted error code.
- [ ] Given the humidifier recovers, the failure announcement must become
  eligible again only after a later, newly detected persistent failure.
- [ ] Automated tests must cover threshold, deduplication, room wording,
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
are specified by REQ-NTF-007 and REQ-NTF-008.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-OBS-001, REQ-NTF-001, REQ-NTF-002, REQ-NTF-003, and
REQ-NTF-005. Related to REQ-HUM-003, REQ-HUM-011, REQ-NTF-007, and
REQ-NTF-008.
