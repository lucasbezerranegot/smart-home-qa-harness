# REQ-NTF-008 — Escalate unresolved Alexa alerts to ntfy

**Lifecycle status:** Planned

**Publication status:** Published as [GitHub Issue #68](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/68).

## Origin and rationale

An Alexa announcement is useful while somebody is home, but hearing it does
not prove that the underlying problem was resolved. Actionable alerts should
start with the least disruptive appropriate channel and escalate to ntfy when
the condition remains unresolved after a configurable interval.

## User story

As a resident, I want unresolved Alexa alerts to escalate to ntfy so that a
problem is not forgotten or missed when nobody is near the speaker.

## Acceptance criteria

- [ ] An eligible alert can define an Alexa-first escalation policy with a
  configurable wait interval and ntfy fallback.
- [ ] Resolution is determined from verified subsystem state, not from assumed
  delivery or the passage of time.
- [ ] If the condition clears before the deadline, the pending ntfy escalation
  is cancelled durably.
- [ ] If the condition remains actionable at the deadline, exactly one ntfy
  notification identifies the room, requested action, and original alert age.
- [ ] Alexa delivery failure may trigger immediate ntfy fallback when the alert
  policy enables it.
- [ ] Restarts cannot lose, duplicate, or indefinitely postpone a pending
  escalation.
- [ ] Automated tests cover resolution, timeout, Alexa failure, restart,
  duplicate scheduler runs, and independent simultaneous alerts.

## Safety and failure behavior

Escalation must never block device control. State keys must distinguish alert
type and room. Provider errors must be logged with stable redacted codes, and
notification failures must not be interpreted as subsystem recovery.

## Out of scope

Human acknowledgement through Alexa; SMS or telephone escalation; changing
the underlying heating or humidifier control policy.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-NTF-002, REQ-NTF-004, REQ-NTF-005, REQ-NTF-007, and
REQ-STATE-001. Related to REQ-NTF-006 and REQ-NTF-009.
