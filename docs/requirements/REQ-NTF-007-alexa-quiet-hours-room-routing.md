# REQ-NTF-007 — Route Alexa alerts by room and respect quiet hours

**Lifecycle status:** Planned

**Publication status:** Published as [GitHub Issue #67](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/67).

## Origin and rationale

Voice alerts should be heard where they are useful without waking the rest of
the house. Notification policy therefore needs configurable quiet hours and an
explicit mapping from each monitored room to the Echo device or speaker group
that should announce its alerts.

## User story

As a resident, I want Alexa alerts routed to the relevant room and suppressed
or softened during quiet hours so that actionable messages reach the right
people without unnecessary disruption.

## Acceptance criteria

- [ ] Each voice-alert rule can select a configured Echo target by room, with a
  documented safe fallback when no room mapping exists.
- [ ] Quiet hours are configurable by local timezone and support a period that
  crosses midnight.
- [ ] Each alert type declares its quiet-hours behavior: suppress and defer,
  deliver through a non-voice channel, or bypass quiet hours when classified as
  urgent.
- [ ] A deferred alert is re-evaluated at the end of quiet hours and is sent
  only if it remains actionable.
- [ ] Missing or invalid speaker mappings must not broadcast to every Echo by
  default and must produce a stable redacted diagnostic result.
- [ ] Daylight-saving transitions, restart persistence, deduplication, and
  room-specific routing are covered by automated tests.

## Safety and failure behavior

The system must fail quietly when a target is ambiguous. Urgency and bypass
behavior must be explicit configuration, not inferred from message text.
Credentials, provider identifiers, and household topology must not appear in
logs or public notifications.

## Out of scope

Presence detection; voice recognition of acknowledgements; automatic volume
changes; purchasing or installing additional Echo devices.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-NTF-001, REQ-NTF-002, REQ-NTF-003, and REQ-STATE-001. Related
to REQ-NTF-006, REQ-NTF-008, and REQ-NTF-009.
