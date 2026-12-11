# REQ-NTF-011 — Notify recovery only when resident action remains

**Lifecycle status:** Planned

**Publication status:** Published as [GitHub Issue #74](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/74).

## Origin and rationale

Most technical recoveries do not require interruption: an API reconnecting or
a sensor resuming can remain in logs or a daily summary. A recovery should use
Alexa or an immediate ntfy notification only when the resident still needs to
do something, such as closing a window after heating control resumes.

## User story

As a resident, I want immediate recovery messages only when an action is still
required so that routine self-healing does not create noise.

## Acceptance criteria

- [ ] Every recovery event declares whether verified resident action remains;
  delivery policy must not infer this from free-form text.
- [ ] A recovery with no remaining action is recorded and may enter the daily
  summary, but does not produce an immediate Alexa announcement.
- [ ] A recovery with remaining action can produce one concise message naming
  the room and requested action without repeating the original failure details.
- [ ] The remaining action must come from verified domain state or an explicit
  bounded workflow, never from an assumed physical condition.
- [ ] The message is suppressed if the required action is verified as complete
  before delivery.
- [ ] Delivery failure does not revert subsystem recovery or block control; it
  follows the configured escalation and retry policy independently.
- [ ] Restart, deduplication, quiet hours, and per-room routing retain the same
  recovery identity and action state.
- [ ] Automated tests cover silent technical recovery, actionable recovery,
  action completed before delivery, duplicate cycles, delivery failure, and
  restart persistence.

## Safety and failure behavior

The system must distinguish subsystem health from resident workflow state. It
must not claim a window is open, a tank is empty, or another physical condition
is true without authoritative evidence. Notification failures never turn a
healthy subsystem back into a failed one.

## Out of scope

Conversational Alexa acknowledgements; automatic physical remediation;
announcing every successful command; presence detection.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-NTF-004, REQ-NTF-007, REQ-NTF-008, REQ-NTF-010, and
REQ-STATE-001. Related to REQ-NTF-005, REQ-NTF-006, REQ-NTF-009, and
REQ-HEAT-012.
