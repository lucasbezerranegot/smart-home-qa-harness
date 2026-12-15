# REQ-NTF-010 — Apply alert-specific priorities and cooldowns

**Lifecycle status:** Planned

**Publication status:** Published as [GitHub Issue #73](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/73).

## Origin and rationale

Not every smart-home event deserves the same urgency or repetition interval.
A persistent humidifier problem can wait longer between reminders than a
children's room becoming dangerously cold. The notification layer needs an
explicit policy per alert type instead of one global threshold or timing rule.

## User story

As a resident, I want alert urgency and repetition frequency to match the
underlying risk so that important conditions remain visible without creating
notification fatigue.

## Acceptance criteria

- [ ] Each alert type declares a stable priority class and cooldown duration in
  validated configuration or versioned policy.
- [ ] Priority controls eligible channels, quiet-hours behavior, escalation
  timing, and daily-summary eligibility; it must not be inferred from message
  wording.
- [ ] Cooldown is keyed by alert type and scope, so one room does not suppress
  an independent alert in another room.
- [ ] Repeated observations during cooldown update condition metadata without
  producing another resident notification.
- [ ] A material severity increase can bypass the previous lower-priority
  cooldown exactly once according to policy.
- [ ] Verified recovery clears or re-arms the correct alert lifecycle without
  allowing immediate notification loops.
- [ ] Restarts preserve cooldown deadlines, while invalid or stale persisted
  state fails safely and observably.
- [ ] Automated tests cover priority boundaries, independent rooms, escalation,
  severity increase, recovery, restart, quiet hours, and clock changes.

## Safety and failure behavior

Priority affects notification delivery only and must never weaken actuator
safety rules. Urgent bypass must be opt-in per alert type. Logs must use stable
alert identifiers and must not expose credentials, provider IDs, or private
message content.

## Out of scope

Machine-learned priority; presence detection; user-specific priorities;
automatic remediation; changing subsystem control thresholds.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-NTF-002, REQ-NTF-004, and REQ-STATE-001. Related to
REQ-NTF-006, REQ-NTF-007, REQ-NTF-008, REQ-NTF-009, and REQ-NTF-011.
