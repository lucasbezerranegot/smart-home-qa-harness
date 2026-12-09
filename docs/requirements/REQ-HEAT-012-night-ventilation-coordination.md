# REQ-HEAT-012 — Coordinate nighttime airing with children-room heating

**Lifecycle status:** Planned

**Publication status:** Published as [GitHub Issue #71](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/71).

## Origin and rationale

The children's room may be aired at night to cool or refresh it. Heating should
not immediately fight an intentional short ventilation session, but a room
below 17°C must not remain without a reminder or without normal heating control
after the short airing period ends.

## User story

As a resident, I want the children's-room heating and Alexa reminder to
coordinate during nighttime airing so that energy is not wasted while the
window is open and the room does not remain dangerously cold afterward.

## Acceptance criteria

- [ ] Given a tracked nighttime ventilation session for a children's room is
  active and its valid temperature is below 17°C, when the rule is evaluated,
  then heating commands for that room must be paused for ten minutes.
- [ ] Given that ten-minute pause expires and the room remains below 17°C, then
  Alexa must announce that residents should check or close the affected
  room's window.
- [ ] When the ten-minute pause expires, normal heating control must resume
  from the current validated temperature and configured profile, regardless of
  whether Alexa delivery succeeds; the system must not blindly force heating
  on.
- [ ] Repeated scheduler executions during the same ventilation session must
  not extend the pause indefinitely or duplicate the Alexa announcement.
- [ ] If the ventilation session is explicitly completed before the timeout,
  normal heating control must resume on the next safe control cycle.
- [ ] Without a window sensor, wording must describe a reminder to check the
  window and must not claim that it is physically open or closed.
- [ ] Missing, stale, or invalid temperature data must use the existing heating
  fail-safe behavior and must not create or prolong a ventilation pause.
- [ ] Automated tests must cover the 17°C boundary, ten-minute boundary,
  completion before timeout, deduplication, restart persistence, Alexa failure,
  and safe heating resumption.

## Safety and failure behavior

The pause must be bounded and durably recoverable after process restart. Alexa
failure must never prevent heating control from resuming. Normal heating
hysteresis, configured schedules, maximum reading age, dry-run controls, and
relay confirmation remain authoritative. No physical window state may be
invented when sensors are unavailable.

## Out of scope

Automatic window actuation; inferring an open window only from a temperature
drop; changing the general nighttime temperature profile; adding window
sensors; choosing additional rooms or temperature thresholds.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-VNT-007, REQ-HEAT-001, REQ-HEAT-003, REQ-HEAT-009,
REQ-HEAT-011, REQ-NTF-001, REQ-NTF-002, and REQ-STATE-001.
Related to the future, non-blocking REQ-VNT-008 sensor integration and shared
notification policies REQ-NTF-007 and REQ-NTF-008.
