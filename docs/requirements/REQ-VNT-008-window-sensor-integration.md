# REQ-VNT-008 — Use window sensors as authoritative ventilation state

**Lifecycle status:** Future / deferred hardware investment

**Publication status:** Published as [GitHub Issue #70](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/70).

## Origin and rationale

Temperature trends can suggest that a window may be open, but they cannot
confirm physical state. A future contact-sensor integration should replace
inference with authoritative open/closed events when the household is ready to
purchase the hardware. This requirement is deliberately non-blocking for the
current reminder-based solution.

## User story

As a resident, I want heating and ventilation reminders to use real window
state so that automation can respond precisely without guessing from room
temperature.

## Acceptance criteria

- [ ] A room can map one or more configured contact sensors to its windows.
- [ ] Valid open and closed events include observation time and are persisted
  across process restarts.
- [ ] Stale, unavailable, or contradictory sensor data is represented as
  unknown and never fabricated as open or closed.
- [ ] When authoritative state is valid, ventilation timers and reminders use
  it instead of temperature-drop inference.
- [ ] Heating coordination can pause only for a confirmed open state and
  resumes safely after confirmed closure or a bounded fail-safe deadline.
- [ ] Sensor loss cannot leave heating paused indefinitely.
- [ ] Automated tests cover open, close, stale data, multiple windows,
  contradictory state, restart, and sensor failure.

## Safety and failure behavior

The integration must retain the existing bounded heating safeguards. A missing
sensor is an unknown state, not proof that a window is closed. Device IDs and
credentials must be redacted.

## Out of scope

Hardware purchase in the current roadmap; motorized windows; security-alarm
behavior; selecting a vendor before implementation planning.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-ROOM-001, REQ-STATE-001, and REQ-VNT-007. Related to
REQ-HEAT-012. REQ-HEAT-012 must remain implementable without this hardware.
