# REQ-NTF-009 — Send a daily summary of non-urgent alerts

**Lifecycle status:** Planned

**Publication status:** Published as [GitHub Issue #69](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/69).

## Origin and rationale

Low-priority events can create noise when delivered individually, yet hiding
them entirely makes recurring maintenance and reliability problems easy to
miss. The system should aggregate non-urgent events into one concise daily
summary while urgent and actionable alerts retain their immediate policies.

## User story

As a resident, I want one daily summary of non-urgent smart-home alerts so that
I can notice patterns without being interrupted throughout the day.

## Acceptance criteria

- [ ] Alert types explicitly declare whether they are eligible for the daily
  summary; urgency must not be inferred from free-form text.
- [ ] The summary groups events by subsystem, room, and stable error code and
  includes occurrence count plus first and last observation times.
- [ ] The summary distinguishes ongoing conditions from conditions that
  recovered during the day.
- [ ] No message is sent when there are no eligible events.
- [ ] Summary delivery time, timezone, and ntfy destination are configurable.
- [ ] A delivery failure preserves the unsent summary for a bounded retry and
  does not duplicate already confirmed summaries.
- [ ] State retention is bounded and credentials or raw provider payloads are
  never included.
- [ ] Automated tests cover aggregation, empty days, midnight boundaries,
  daylight-saving changes, retry, deduplication, and restart persistence.

## Safety and failure behavior

Urgent events and actions with a safety deadline must not be delayed into the
summary. Aggregation must not change actuator decisions or operational state.

## Out of scope

Analytics dashboards; weekly or monthly reports; replacing immediate urgent
alerts; automatic remediation based on summary counts.

## Traceability

Code: TBD. Tests: TBD. Pull request: TBD.

## Dependencies and related requirements

Depends on REQ-NTF-004, REQ-NTF-005, REQ-OBS-003, and REQ-STATE-001. Related
to REQ-NTF-007 and REQ-NTF-008.
