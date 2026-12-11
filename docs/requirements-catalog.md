# Requirements Catalog

This catalog is the versioned index of product and quality requirements. The linked GitHub Issue is the canonical record for acceptance criteria, discussion, and current lifecycle state. The process for adding and tracing requirements is defined in [Requirements Management](requirements-management.md).

## Implemented on the default branch

| ID | Requirement | Area | Evidence summary | GitHub Issue |
|---|---|---|---|---|
| `REQ-VNT-001` | Recommend evening ventilation for summer cooling | Ventilation | Decision engine, unit and integration tests | [#3](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/3) |
| `REQ-VNT-002` | Recommend closing windows for summer heat protection | Ventilation | Decision engine, unit and integration tests | [#4](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/4) |
| `REQ-VNT-003` | Recommend humidity ventilation on cool days | Ventilation | Decision engine and BDD scenarios | [#5](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/5) |
| `REQ-VNT-004` | Restrict ventilation decisions to configured periods | Ventilation | Boundary tests and BDD scenarios | [#6](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/6) |
| `REQ-DATA-001` | Read current and forecast outdoor temperature | Data | Open-Meteo client tests | [#7](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/7) |
| `REQ-DATA-002` | Read validated indoor temperature and humidity | Data | SwitchBot Meter client tests | [#8](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/8) |
| `REQ-NTF-001` | Deliver window recommendations through Voice Monkey | Notifications | Webhook adapter and guarded smoke test | [#9](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/9) |
| `REQ-NTF-002` | Suppress duplicate notifications per action period | Notifications | Persistent reservation store tests | [#10](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/10) |
| `REQ-SAFE-001` | Fail safely when required environmental data is unavailable | Safety | Orchestrator failure-path tests | [#11](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/11) |
| `REQ-OPS-001` | Run scheduled environmental control locally | Operations | Docker runtime and systemd units | [#12](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/12) |
| `REQ-QA-001` | Provide guarded hardware and end-to-end smoke tests | QA | Read-only and explicit opt-in scripts | [#13](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/13) |
| `NFR-QA-001` | Enforce the automated quality gate | QA | GitHub Actions, branch coverage threshold | [#14](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/14) |
| `REQ-OBS-001` | Provide structured operational logging and monitoring | Operations | Versioned redacted events, persistent repeated-failure state and recovery signaling (`ee23508`) | [#36](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/36) |
| `REQ-STATE-001` | Improve state retention and concurrent access safety | State | Local locks, durable atomic writes, retention and multi-process tests (`2e3797f`) | [#35](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/35) |
| `REQ-HUM-002` | Control living-room Philips humidifiers through SwitchBot plugs | Humidifier | Plug adapter and controller tests; real-device power-restoration and confirmed command evidence | [#25](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/25) |
| `REQ-HUM-007` | Confirm non-API humidifier operation through smart-plug power measurements | Humidifier | Per-room electrical calibration, OFF/RUNNING/AMBIGUOUS classification, mismatch reporting without blind relay repeats, and supervised 7.5 W low-/14.9 W high-mist evidence | [#48](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/48) |
| `REQ-HUM-009` | Stabilize VeSync command confirmation and cycle-level device access | Humidifier | Durable deferred command confirmation, at-most-once actuation and one shared VeSync session/inventory per cycle | [#54](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/54) |

## Delivered through pull request #37

These requirements are implemented and delivered to the default branch by [pull request #37](https://github.com/lucasbezerranegot/smart-home-qa-harness/pull/37).

| ID | Requirement | Evidence summary | Existing commits | GitHub Issue |
|---|---|---|---|---|
| `REQ-HEAT-001` | Control heating with temperature hysteresis | Heating engine and BDD scenarios | `b29e719`, `69bff46` | [#15](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/15) |
| `REQ-HEAT-002` | Associate every heating zone with its own Meter and relay channel | Configuration and association tests | `7d83e1e`, `2c6ba7b` | [#16](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/16) |
| `REQ-HEAT-003` | Turn heating off for unavailable or unsafe Meter readings | Safe decision paths and adapter tests | `b29e719`, `2c6ba7b` | [#17](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/17) |
| `REQ-HEAT-004` | Apply and confirm SwitchBot relay channel commands | Relay adapter and orchestration tests | `5452e79`, `c1c1676` | [#18](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/18) |
| `REQ-HEAT-005` | Configure up to six independent heating zones | Application configuration tests | `322884b` | [#19](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/19) |
| `REQ-HEAT-006` | Protect manual real-heating commands | Dry-run and explicit authorization controls | `322884b` | [#20](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/20) |
| `REQ-HEAT-007` | Run a guarded scheduled children-room heating pilot | Scheduled runner, timer, and tests | `d468706` | [#21](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/21) |

## In progress on `codex/refactor-room-ventilation`

These requirements describe the current uncommitted branch work observed on 2026-09-26.

| ID | Requirement | Evidence summary | GitHub Issue |
|---|---|---|---|
| `REQ-ROOM-001` | Maintain a validated shared room and device registry | `room_config.py` and tests | [#22](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/22) |
| `REQ-VNT-005` | Evaluate and aggregate ventilation recommendations by room | Room-aware engine, aggregation, and tests | [#23](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/23) |
| `REQ-HUM-001` | Control humidifiers using schedule and humidity hysteresis | Humidifier engine and boundary tests | [#24](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/24) |
| `REQ-ROOM-002` | Run one fault-isolated room-control cycle | Shared Meter reads, partial failures, combined result | [#26](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/26) |

## Planned

| ID | Requirement | Area | Source | GitHub Issue |
|---|---|---|---|---|
| `REQ-VNT-006` | Compare indoor and outdoor moisture before recommending humidity ventilation | Ventilation | README roadmap | [#27](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/27) |
| `REQ-VNT-007` | Remind residents to close windows after short ventilation | Ventilation | README roadmap | [#28](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/28) |
| `REQ-HEAT-008` | Apply a scheduled bathroom comfort-heating profile | Heating | Product idea | [#29](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/29) |
| `REQ-HEAT-010` | Integrate installed SwitchBot radiator thermostats | Heating | README roadmap | [#31](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/31) |
| `REQ-HEAT-011` | Run guarded scheduled heating control across multiple zones | Heating | Multi-zone rollout | [#46](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/46) |
| `REQ-HEAT-012` | Coordinate nighttime airing with children-room heating | Heating | Product idea; [requirement](requirements/REQ-HEAT-012-night-ventilation-coordination.md) | [#71](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/71) |
| `REQ-HUM-003` | Detect probable low water from calibrated humidifier power | Humidifier | Branch roadmap | [#32](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/32) |
| `REQ-HUM-004` | Control the children-room Levoit humidifier through VeSync | Humidifier | Product requirement | [#41](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/41) |
| `REQ-HUM-006` | Provide a common control interface for humidifier providers | Humidifier | Architecture requirement | [#43](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/43) |
| `REQ-HUM-008` | Control the bedroom Levoit 300S through the shared VeSync integration | Humidifier | Superseding product decision | [#42](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/42) |
| `REQ-HUM-010` | Apply a VeSync operating profile from room humidity decisions | Humidifier | Operational mismatch discovered during deployment; lower priority than living-room humidifier and dashboard work | [#56](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/56) |
| `REQ-NTF-003` | Announce the affected room names dynamically | Notifications | Branch roadmap | [#33](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/33) |
| `REQ-NTF-004` | Recover safely from failed notification delivery | Notifications | README roadmap | [#34](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/34) |
| `REQ-NTF-006` | Announce actionable humidifier failures through Alexa | Notifications | Product idea; [requirement](requirements/REQ-NTF-006-alexa-humidifier-attention.md) | [#66](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/66) |
| `REQ-NTF-007` | Route Alexa alerts by room and respect quiet hours | Notifications | Product idea; [requirement](requirements/REQ-NTF-007-alexa-quiet-hours-room-routing.md) | [#67](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/67) |
| `REQ-NTF-008` | Escalate unresolved Alexa alerts to ntfy | Notifications | Product idea; [requirement](requirements/REQ-NTF-008-escalate-alexa-to-ntfy.md) | [#68](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/68) |
| `REQ-NTF-009` | Send a daily summary of non-urgent alerts | Notifications | Product idea; [requirement](requirements/REQ-NTF-009-daily-nonurgent-alert-summary.md) | [#69](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/69) |
| `REQ-NTF-010` | Apply alert-specific priorities and cooldowns | Notifications | Product idea; [requirement](requirements/REQ-NTF-010-alert-priority-cooldown-policy.md) | [#73](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/73) |
| `REQ-NTF-011` | Notify recovery only when resident action remains | Notifications | Product idea; [requirement](requirements/REQ-NTF-011-actionable-recovery-notifications.md) | [#74](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/74) |
| `REQ-VNT-008` | Use window sensors as authoritative ventilation state | Ventilation | Future/deferred hardware; [requirement](requirements/REQ-VNT-008-window-sensor-integration.md) | [#70](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/70) |
| `REQ-OBS-003` | Provide advanced operational diagnostics | Observability | Incident-driven diagnostics roadmap | [#64](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/64) |
| `REQ-UI-001` | Provide a mobile-friendly environmental dashboard | UI | Product requirement | [#38](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/38) |
| `REQ-UI-002` | Make the environmental dashboard installable as a Progressive Web App | UI | Product requirement | [#39](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/39) |
| `NFR-QA-002` | Verify the environmental dashboard with Playwright | QA | Quality requirement | [#40](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/40) |

## In progress on `codex/ntfy-operational-alerts`

| ID | Requirement | Evidence summary | GitHub Issue |
|---|---|---|---|
| `REQ-NTF-005` | Deliver operational failure and recovery notifications through ntfy | Authenticated JSON delivery, Portuguese failure/recovery messages, redacted delivery outcomes, and deterministic adapter/runner tests | [#52](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/52) |

## In progress on `codex/heartbeat-quota-budget`

| ID | Requirement | Evidence summary | GitHub Issue |
|---|---|---|---|
| `REQ-OBS-004` | Keep the ntfy heartbeat within the shared daily message budget | Ten-minute timer, 20-minute deadline, deterministic heartbeat tests, and documented production diagnosis; [requirement](requirements/REQ-OBS-004-heartbeat-message-budget.md) | [#65](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/65) |

## In progress on `codex/alexa-notification-policy`

| ID | Requirement | Evidence summary | GitHub Issue |
|---|---|---|---|
| `REQ-NTF-006` | Announce actionable humidifier failures through Alexa | Shared Voice Monkey `/announce` adapter, persistent-failure gating, dynamic room wording, redacted failure results, and deterministic tests | [#66](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/66) |

## In progress on `codex/30-zone-temperature-profiles`

| ID | Requirement | Evidence summary | GitHub Issue |
|---|---|---|---|
| `REQ-HEAT-009` | Apply configurable daily temperature profiles per heating zone | Local-time transitions, fixed-target fallback, configurable safety floor, operational target logging, unit and BDD boundary tests | [#30](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/30) |

## Withdrawn or superseded

| ID | Requirement | Decision | GitHub Issue |
|---|---|---|---|
| `REQ-HUM-005` | Control the bedroom Levoit humidifier through a Tuya infrared remote | Superseded by a second VeSync-capable Levoit 300S; TinyTuya is not part of the runtime | [#42](https://github.com/lucasbezerranegot/smart-home-qa-harness/issues/42) |
