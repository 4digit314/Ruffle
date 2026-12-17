# Ruffle: milestone project plan v1.0

Scope amendment approved by the operator on 16 December 2026: TalkBack is
removed from the app requirements and acceptance gates. WP21 retains the other
adaptive/accessibility and operator-rehearsal checks; VoiceOver remains an iOS
requirement. Signing, decoder-budget review and further worst-case automated
checks remain deferred for the current Android batch.

Implementation plan approved by the user on 9 December 2026. This plan maps the 26 approved work packages to seven repository milestones. First acceptance device: Samsung Galaxy Tab S10+; initial delivery: local Android APK. iOS validation remains required for cross-platform completion.

Authoritative scope: [implementation plan](../Architecture/Ruffle-Implementation-Plan-v1.2.md) and [technical design](../Architecture/Ruffle-Technical-Design-v1.2.md). Machine-readable mapping: [project manifest](Ruffle-Project-Plan-v1.0.json). No due dates are invented; estimates are person-days, not calendar commitments. No application work is marked complete by publishing this plan.

## RUFLE-M1 - Feasibility and platform validation

Exit gate: Android encryption, encrypted byte-source playback and capability evidence pass. Physical iOS feasibility remains an explicit separate gate if hardware is unavailable; Android progress does not imply iOS acceptance.

| Work item | Package | Priority | Effort | Days | Depends on |
|---|---|---|---|---:|---|
| RUFFLE-RE-M1-01 - Establish toolchains and Galaxy Tab S10+ acceptance baseline | WP01 | P0 | M | 2–3 | None; initially Ready |
| RUFFLE-SE-M1-02 - Prove encrypted database and key bootstrap on Android | WP02 | P0 | M | 2–4 | WP01 |
| RUFFLE-ME-M1-03 - Prove Android playback from encrypted database chunks | WP03 | P0 | L | 3–5 | WP02 |
| RUFFLE-PL-M1-04 - Validate encrypted database and media feasibility on iPad | WP04 | P0 | L | 3–5 | WP01, WP02 |
| RUFFLE-PL-M1-05 - Measure Galaxy Tab S10+ presentation capabilities and restoration | WP05 | P0 | S | 1–2 | WP01 |

## RUFLE-M2 - Secure application foundation

Exit gate: Versioned encrypted schema, secure bootstrap/admin authorisation, typed application shell and restoration lifecycle pass their targeted tests.

| Work item | Package | Priority | Effort | Days | Depends on |
|---|---|---|---|---:|---|
| RUFFLE-AP-M2-01 - Create modular application shell and typed contracts | WP06 | P0 | M | 2–3 | WP02, WP03, WP05 |
| RUFFLE-DA-M2-02 - Implement encrypted schema, migrations and database workers | WP07 | P0 | M | 3–4 | WP06 |
| RUFFLE-SE-M2-03 - Implement key vault and device-authenticated admin sessions | WP08 | P0 | M | 2–3 | WP06, WP02 |
| RUFFLE-PL-M2-04 - Implement lifecycle coordination and presentation restoration | WP09 | P0 | M | 2–3 | WP07, WP08, WP05 |

## RUFLE-M3 - Events and guest registration

Exit gate: Offline create/edit/manage/clone/close/re-open/archive workflows and restricted guest registration pass validation, authorisation and adaptive UI scenarios.

| Work item | Package | Priority | Effort | Days | Depends on |
|---|---|---|---|---:|---|
| RUFFLE-EV-M3-01 - Implement event editor, ticket ranges and offline date/location inputs | WP10 | P0 | M | 3–4 | WP07, WP08 |
| RUFFLE-EV-M3-02 - Implement adaptive event management and lifecycle operations | WP11 | P1 | M | 3–4 | WP10 |
| RUFFLE-GU-M3-03 - Implement restricted guest registration and capacity rules | WP12 | P0 | S | 1–2 | WP10 |

## RUFLE-M4 - Durable raffle and recovery

Exit gate: Atomic first Play, secure no-replacement sampling, idempotent draw commit and crash/reveal recovery prove ticket/prize conservation.

| Work item | Package | Priority | Effort | Days | Depends on |
|---|---|---|---|---:|---|
| RUFFLE-RA-M4-01 - Implement atomic first Play and immutable raffle snapshot | WP13 | P0 | M | 2–3 | WP07, WP10, WP12 |
| RUFFLE-RA-M4-02 - Implement secure sampling and idempotent draw transactions | WP14 | P0 | M | 3–4 | WP13 |
| RUFFLE-RA-M4-03 - Implement draw recovery and persistent results | WP15 | P0 | M | 3–4 | WP14, WP09 |

## RUFLE-M5 - Media and full-screen presentation

Exit gate: Encrypted imported and bundled media, settings, accessible wheel/counter and operator controls preserve committed results under interruptions.

| Work item | Package | Priority | Effort | Days | Depends on |
|---|---|---|---|---:|---|
| RUFFLE-ME-M5-01 - Implement bounded encrypted media import and staging | WP16 | P0 | L | 3–5 | WP03, WP07, WP08 |
| RUFFLE-ME-M5-02 - Implement Android media byte-range bridge and native player | WP17 | P0 | L | 3–5 | WP16, WP03, WP09 |
| RUFFLE-ME-M5-03 - Implement background playlists, settings and bundled assets | WP18 | P1 | M | 2–3 | WP17, WP10 |
| RUFFLE-UX-M5-04 - Implement adaptive half-wheel and committed winner presentation | WP19 | P1 | L | 3–5 | WP14, WP15, WP17, WP18 |
| RUFFLE-PL-M5-05 - Integrate preparation, operator controls and interruptions | WP20 | P0 | M | 3–4 | WP19, WP09 |

## RUFLE-M6 - Android local pilot

Exit gate: Samsung Galaxy Tab S10+ installed release APK passes offline/security/recovery/accessibility/performance checks and installation/update rehearsal; signed artifact and pilot guide delivered.

| Work item | Package | Priority | Effort | Days | Depends on |
|---|---|---|---|---:|---|
| RUFFLE-UX-M6-01 - Verify adaptive layouts, accessibility and operator rehearsal | WP21 | P1 | M | 2–3 | WP11, WP12, WP20 |
| RUFFLE-QA-M6-02 - Verify Android security, recovery, performance and offline operation | WP22 | P0 | L | 4–6 | WP21, WP15 |
| RUFFLE-RE-M6-03 - Deliver signed local Android pilot and installation runbook | WP23 | P0 | S | 1–2 | WP22 |

## RUFLE-M7 - iOS parity and v1 handover

Exit gate: Physical iPad equivalents pass applicable security/media/recovery/accessibility criteria; both platform evidence sets, licences, build manifests and v1 handover are complete.

| Work item | Package | Priority | Effort | Days | Depends on |
|---|---|---|---|---:|---|
| RUFFLE-PL-M7-01 - Implement production iOS security, media and platform adapters | WP24 | P0 | L | 4–6 | WP04, WP20 |
| RUFFLE-QA-M7-02 - Verify physical iPad parity and platform acceptance | WP25 | P0 | L | 3–5 | WP24, WP21 |
| RUFFLE-RE-M7-03 - Complete cross-platform release documentation and v1 handover | WP26 | P1 | S | 1–2 | WP23, WP25 |

## Tracking rules

- Business IDs are stable and separate from GitHub issue numbers. Sequence suffixes are unique within each milestone across modules.
- WP01 is initially Ready; other items begin in Backlog pending their dependencies. Hardware availability is a setup check, not an invented completed prerequisite.
- Labels identify module, phase, priority, effort, type and platform. Project fields mirror priority/module/phase/effort/estimates and dependencies.
- GitHub native blocking relationships and readable issue-body links record dependencies. Cross-platform completion requires the iOS gates even if the Android pilot proceeds first.
- Full estimate: 64–99 focused engineering days; Android pilot: 53–81 days before contingency. Re-estimate after native media feasibility.
- A work item is Done only after its acceptance evidence passes; publication is project setup, not implementation.
