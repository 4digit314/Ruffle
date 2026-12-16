# Ruffle: implementation plan v1.2

| Item | Value |
|---|---|
| Date | 9 December 2026 |
| Status | Approved by user on 9 December 2026; GitHub project/task setup authorised |
| Prerequisite approval | Architecture recommendations approved in this chat |
| Technical specification | [Technical design and UX v1.2](Ruffle-Technical-Design-v1.2.md) |
| Research | [Architecture research v1.1](Ruffle-Architecture-Research-v1.1.md) |
| First device / delivery | Samsung Galaxy Tab S10+, locally installed test APK |
| Subsequent target | Physical iPad validation and Android/iOS v1 parity |

## 1. Intended outcome and authorisation

**Approved scope amendment — 16 December 2026:** the operator removed TalkBack
from the app requirements and acceptance gates. WP21 and AC15 below reflect
that change. Layout, 200% text, contrast, keyboard, reduced motion and labelled
controls remain required. VoiceOver remains an iOS acceptance requirement.
Earlier records of deferred TalkBack testing are historical, not outstanding work.

**Approval record:** The user replied “implementation plan approved” on 9 December 2026. The proposal wording below is retained as the approved baseline; the separate approval gate is now satisfied. GitHub setup is proceeding under that authorisation. Application implementation has not started.

Deliver an offline tablet raffle app with authenticated event administration, restricted guest entry, fair draws without duplicate tickets, recoverable progress, encrypted local records/media and an accessible full-screen presentation. Accept the first Android pilot on the user's Samsung Galaxy Tab S10+ using its actual installed firmware. The initial distribution path is a local signed APK, not a store listing.

The user's architecture approval authorises preparation of this plan and the companion technical design. It is not treated as approval of a plan that did not yet exist. Application implementation has not started. No GitHub resources have been created.

**Approval requested now:** accept this technical design, work sequence, acceptance gates, effort assumptions and Android-first local pilot. After approval, create the milestone-based project plan and publish the requested personal GitHub project `Ruffle-Project`, public repository `Ruffle`, milestones and labelled work items. The next authorised action is project/task setup; creating the project plan does not itself claim that the application is implemented.

The phases and work-package references below are reviewable planning material. They are not already-created GitHub milestones/issues. GitHub milestone IDs will use `RUFLE-Mx`, and issue titles will carry `RUFFLE-XY-Mn-mm` after approval. GitHub's native issue number remains independent of the requested business identifier.

## 2. Delivery principles

1. Prove encrypted persistence and database-contained playback early. A familiar UI framework is insufficient evidence that the hardest integration works.
2. Build a functional event → start → draw → recover path before elaborate presentation.
3. Keep animation and media outside winner selection/transactions. A visual failure cannot change a saved winner.
4. Make Android pilot evidence explicit and keep iOS gates visible. An Android-only success is not cross-platform completion.
5. Retain local-only storage and backup policy through all prototypes, migrations and test builds. Any storage-contract change comes back for approval.
6. Validate each work package against its actual risk; avoid large volumes of tests that merely mirror widgets or setters.

## 3. Setup and unresolved inputs

| Item | Current fact / working assumption | When needed / handling |
|---|---|---|
| Android acceptance hardware | User selected Samsung Galaxy Tab S10+ | Record model identifier, Android/API, One UI, security patch, RAM/free storage, resolution and refresh mode during setup; use no guessed firmware. |
| Local distribution | User selected local distribution for testing | Produce signed APK and installation/update instructions; no Play account required for this route. |
| Flutter/Dart | Not found on this shell PATH | Locate existing SDK or install/configure during implementation setup, then record `flutter doctor` results and exact SDK revision. |
| Android toolchain | Not yet inspected/configured fully | Confirm Android SDK/JDK/build tools, native encryption build support and ADB connectivity in setup. |
| iOS build/test | No Mac, Xcode or physical iPad identified | Gate physical iOS feasibility/parity; continue Android work without falsely marking iOS complete. |
| Signing identity | No application ID or test signing custody chosen | Use a clearly provisional development ID for early prototypes; agree stable local pilot ID/key custody before an update-preserving pilot is delivered. |
| Paid tickets / monetary prizes | Not answered | Does not block local technical prototype. Resolve intended use/countries before any public distribution decision; no store publication in this plan. |
| Retention/recovery | Approved baseline: archive only, no automatic backup/export/reset or permanent event deletion UI | State data-loss implications in pilot guide and storage screen; changes need a separate approved requirement. |
| Language/team | No alternate preference supplied | Proceed with approved Flutter/Dart and Kotlin/Swift adapters. |

The hardware response supplies the first acceptance device and route; it does not remove iOS from the original scope. No further user answer is necessary to complete this planning stage. Physical device access and a usable development toolchain are necessary to execute device acceptance, not to write or publish the plan.

## 4. Phase sequence and exit gates

| Phase | Deliverable | Exit condition |
|---|---|---|
| P0 — feasibility | Minimal encrypted DB, byte-source playback and device capability experiments | Android evidence collected; iOS architecture gate recorded as passed or explicitly pending; no hidden plaintext fallback. |
| P1 — secure foundation | App shell, schema/migrations, key/auth services and lifecycle coordinator | Offline app opens encrypted DB safely; admin service checks and restoration protocol demonstrated. |
| P2 — events and registration | Create/manage/clone/archive/re-open workflows and bounded guest entry | Event lifecycle, validation, privacy and adaptive layouts accepted on Tab S10+. |
| P3 — raffle integrity | Atomic first Play, draw pool, idempotent commits and recovery | Crash/retry/conservation tests pass; results survive Stop and restart. |
| P4 — presentation and media | Imported/bundled backgrounds, wheel, settings and operator controls | Encrypted media works during drawing; interruptions and state transitions preserve winners. |
| P5 — Android local pilot | Hardened signed APK, installation/update guide and test evidence | User can install and run an offline raffle on Tab S10+; pilot acceptance criteria pass. |
| P6 — iOS parity and v1 closure | Physical iPad parity, platform-specific controls, final evidence | Both platforms pass applicable criteria; remaining limitations recorded and accepted. |

P0 has two platform gates. Android work can proceed to the local pilot after its gate passes while iOS hardware is unavailable; that is a conditional Android implementation path. If iOS feasibility later disproves the common storage/player architecture, stop affected cross-platform work and review the design. Do not postpone discovering iOS feasibility voluntarily when a Mac/iPad is available.

```mermaid
flowchart LR
    P0A[Android feasibility] --> P1[Secure foundation]
    P1 --> P2[Events and guests]
    P2 --> P3[Durable raffle]
    P1 --> P4M[Media implementation]
    P3 --> P4[Integrated presentation]
    P4M --> P4
    P4 --> P5[Local Android pilot]
    P0I[iOS feasibility] --> P6[iOS parity]
    P4 --> P6
    P5 --> DONE[Cross-platform v1 acceptance]
    P6 --> DONE
```

The diagram expresses dependencies, not a request to run parallel agents. Work can be executed serially by one developer; independent branches are options if staffing later permits.

## 5. Reviewable work packages

Priority: **P0** required for correct/secure operation or feasibility; **P1** required for intended v1 UX; **P2** polish that may follow the pilot if explicitly accepted. Effort is focused engineering person-days, including package-local verification, not elapsed delivery dates. Ranges assume familiarity with Flutter/native development and access to hardware. Wider integration/release verification is separately budgeted.

| Ref | Phase | Module | Priority | Work and concrete completion evidence | Depends on | Days |
|---|---|---|---|---|---|---:|
| WP01 | P0 | Build | P0 | Establish SDK/toolchain manifest, Android runner and Tab S10+ connection; record firmware and clean minimal release build; document Mac/iPad availability. | — | 2–3 |
| WP02 | P0 | Data/Security | P0 | Prove encrypted DB on Android: explicit cipher, correct/wrong keys, altered page, WAL/temp inspection, secure-store bootstrap and reopen. | WP01 | 2–4 |
| WP03 | P0 | Media | P0 | Prove DB-chunk MP4 import/read/seek with native Android playback and Flutter overlay; measure I/O, memory and plaintext temp behaviour. | WP02 | 3–5 |
| WP04 | P0 | iOS | P0 | Prove same cipher/key profile and encrypted byte-source playback on physical iPad; record native lifecycle constraints and build evidence. | WP01, WP02 | 3–5 |
| WP05 | P0 | Platform | P0 | Probe Tab S10+ brightness, immersive UI, sound, DND grant/denial, rotation/windowing and Stop restoration; publish capability matrix. | WP01 | 1–2 |
| WP06 | P1 | App | P0 | Create production shell, module interfaces, typed error vocabulary, routing and provider wiring; lock the proven dependency/native build set. | WP02, WP03, WP05 | 2–3 |
| WP07 | P1 | Data | P0 | Implement versioned encrypted schema, constraints/lock triggers, indexes, single writer, read worker protocol, transactional migration fixtures and quota accounting. | WP06 | 3–4 |
| WP08 | P1 | Security | P0 | Implement key-vault bootstrap/invalidation handling and admin auth/timeout/lock; verify direct service calls cannot bypass admin checks. | WP06, WP02 | 2–3 |
| WP09 | P1 | Platform | P0 | Implement lifecycle coordinator, presentation leases and persisted restoration saga; background/force-stop recovery scenarios have defined outcomes. | WP07, WP08, WP05 | 2–3 |
| WP10 | P2 | Events | P0 | Implement event value types, count/range validation, offline zone/location inputs and create/edit form; test overlap/overflow/DST and event version conflicts. | WP07, WP08 | 3–4 |
| WP11 | P2 | Events/UI | P1 | Implement adaptive event list/detail, selection toolbar, filters, clone/close/re-open/archive/unarchive and atomic batch failures. | WP10 | 3–4 |
| WP12 | P2 | Registration | P0 | Implement append-only guest entry, capacity/dedup tokens, restricted roster views and authenticated pre-lock correction. | WP10 | 1–2 |
| WP13 | P3 | Raffle | P0 | Implement first-Play snapshot and atomic 100k-ticket initialisation, event freeze and run/date resume policy. | WP07, WP10, WP12 | 2–3 |
| WP14 | P3 | Raffle | P0 | Implement secure sampling, safe swap-delete, uniqueness, request idempotency and pending reveal with deterministic exhaustive/property tests. | WP13 | 3–4 |
| WP15 | P3 | Raffle/Data | P0 | Implement recovery/results and failure injection around commit/reveal/ack; prove no result loss, duplicate winner or prize reset after Stop/crash. | WP14, WP09 | 3–4 |
| WP16 | P4 | Media | P0 | Productionise bounded imports, encrypted chunks/thumbnails, staging cleanup, hash dedup, shared references, quotas and format rejection. | WP03, WP07, WP08 | 3–5 |
| WP17 | P4 | Media/Platform | P0 | Productionise Android byte-range bridge/player surface, cancellation, seek, generation checks, bounded cache and error fallback; priority under draw load. | WP16, WP03, WP09 | 3–5 |
| WP18 | P4 | Settings/Media | P1 | Add home/event media assignments, single/ordered/random modes, dwell/crop, settings groups, bundled licensed assets and immutable event snapshots. | WP17, WP10 | 2–3 |
| WP19 | P4 | UX/Raffle | P1 | Build adaptive half-wheel, readable winner/counter, visual sample segments, reduced-motion path and sound cue from committed results only. | WP14, WP15, WP17, WP18 | 3–5 |
| WP20 | P4 | UX/Platform | P0 | Integrate preparation, Play/Pause/Resume/Stop, toolbar gesture plus accessible controls, interruption handling, audio routing and restoration. | WP19, WP09 | 3–4 |
| WP21 | P5 | UX | P1 | Verify/fix phone/tablet resizing, 200% text, focus/keyboard, contrast, error/empty states and rehearsal UX on Tab S10+. | WP11, WP12, WP20 | 2–3 |
| WP22 | P5 | Quality | P0 | Run encrypted integration/recovery/offline/security matrix, maximum-size load and 30-minute thermal/frame/memory session; resolve acceptance defects. | WP21, WP15 | 4–6 |
| WP23 | P5 | Release | P0 | Deliver signed local APK, checksum/version, synthetic rehearsal data guidance, install/update smoke evidence and pilot runbook; user acceptance on Tab S10+. | WP22 | 1–2 |
| WP24 | P6 | iOS/Platform | P0 | Productionise iOS key/media/device adapters, UI surface, permission strings, interruption/background handling and signing/build reproducibility. | WP04, WP20 | 4–6 |
| WP25 | P6 | Quality/iOS | P0 | Run physical iPad encrypted/recovery/media/adaptive/accessibility parity matrix and fix platform defects; record supported/limited controls. | WP24, WP21 | 3–5 |
| WP26 | P6 | Release | P1 | Consolidate ADRs, licences, schema/build/device manifests and cross-platform acceptance evidence; record v1 limitations and release handover. | WP23, WP25 | 1–2 |

Each package becomes one or more implementation issues after approval. Split packages when they exceed one coherent review scope; retain dependencies and acceptance evidence. Keep the UI functional incrementally rather than implementing the entire design in one unreviewable change.

### Scope of early pilot builds

An intermediate rehearsal build may use built-in static media while production custom-media integration is unfinished, but it must be labelled incomplete. It is not the P5 acceptance build. The P5 build includes all required Android capabilities in the design, including imported media and recovery; mandatory features are not silently dropped to meet a date.

No P2 polish package is required in this base estimate. Future polish, ticket/person mapping, portability exports, prizes with names, live ticket sales, ticket import files, substitute winners and cloud sync remain separate scope decisions.

## 6. Estimates, staffing and critical path

The work-package total is **64–99 focused engineering days** for the complete two-platform v1. The Android local pilot subtotal, excluding WP04 and WP24–WP26, is **53–81 days**. Add 20% contingency for encrypted media/native integration and device-specific defects, rounding up to whole days: approximately **77–119 days** full scope or **64–98 days** to the Android pilot. These are planning ranges, not delivery commitments; prototype results should narrow them before calendar dates are assigned.

Assume one engineer who can work in Flutter/Dart and the native adapters, with access to device testing and product feedback. Calendar duration depends on actual working days, hardware availability, signing access and review time. Adding a second developer does not halve the critical path; shared protocol and recovery decisions need to stabilise first.

The main Android critical chain is setup → encryption → native media feasibility → foundation/schema/auth → events/start/draw/recovery → integrated media/presentation → verification → local APK. iOS feasibility should start as early as resources permit and must complete before iOS production integration. The longer P6 branch may determine full cross-platform completion.

Review estimates after WP03/WP04. If encrypted byte-source playback requires a major plugin fork or cannot avoid persistent plaintext, stop that branch and return with measured alternatives and a concrete requirement-change proposal. Do not spend the remaining estimate building on an unproven assumption.

## 7. Acceptance scenarios and test allocation

| Scenario ID | Scenario and expected behaviour | Package owner(s) |
|---|---|---|
| AC01 | Unauthenticated create/edit/settings/re-open service calls fail; OS credential success grants only the scoped timed admin session; background/Play invalidates it. | WP08, WP09 |
| AC02 | Count 100 starting 101 yields 101–200; ranges 101–200 and 301–350 yield 150 unique eligible tickets; overlaps/overflow/negative/zero/too-large values reject clearly. | WP10 |
| AC03 | Guest retry with same token produces one row; same name with different token can be another guest; capacity cannot be exceeded; participant never reads full roster. | WP12 |
| AC04 | Saving and updating all event fields works offline; stale versions and invalid selected batches apply no partial writes. | WP10, WP11 |
| AC05 | Clone copies configuration/media references but clears date/time/roster/history/status; Archive hides without deleting; Re-open preserves permanent lock and winners. | WP11, WP15 |
| AC06 | First Start creates exactly one run, pool and snapshot atomically; subsequent Stop/Resume cannot regenerate the pool; changed global settings do not affect locked event media/settings. | WP13, WP18 |
| AC07 | For small pools, exhaustive deterministic index sequences maintain dense positions/count conservation and no duplicate winners; production source is secure; exhausted/completed state blocks Spin. | WP14 |
| AC08 | Rapid tap, held Space, duplicate callback and retry cannot commit two logical draws; duplicate request returns original winner even if expected version is now stale. | WP14, WP20 |
| AC09 | Fail before transaction, during writes, after commit/before reply, during reveal and before acknowledgement; recover one committed ticket/ordinal, no redraw and correct prize count. | WP15 |
| AC10 | Wrong key, missing/invalidated secure key and corrupted page never produce a silently empty replacement DB; encrypted sidecars/temp files and no app-owned persistent plaintext media verified in release builds. | WP02, WP07, WP08, WP22 |
| AC11 | Import/seek/cancel unsupported/max-size media under low storage; old Ready assets remain valid; interrupted Importing rows cleaned; locked references cannot be removed. | WP16, WP17 |
| AC12 | Wheel/video/celebration run together with bounded memory and measured target latency; media failure falls back without affecting draw identity. | WP17, WP19, WP22 |
| AC13 | Pause/Resume/Stop/Back, device rotation, split-screen, background, screen lock, audio/Bluetooth disconnect and denied DND preserve winners and restore only supported owned changes. | WP09, WP20, WP22 |
| AC14 | Event-local date works across zones/DST; current start time ignored; unstarted past event excluded; existing unfinished run has separate permitted Resume entry. | WP10, WP13, WP15 |
| AC15 | 200% text, reduced motion, accessible Controls and keyboard can complete a raffle; winner is visually unambiguous with audio disabled. VoiceOver additionally applies on iOS. | WP21, WP25 |
| AC16 | Cold/warm timings, draw p95, 100k initialisation and 30-minute frame/memory/thermal results are captured with exact build/device settings; failures are resolved or specifically reviewed. | WP22, WP25 |
| AC17 | APK installs locally and updates over prior same-ID/same-signature build without erasing test events; data remains offline and unbacked-up under tested routes; recorded checksum matches installed artifact. | WP23 |
| AC18 | iPad passes applicable AC01–AC16; manual-only controls are labelled honestly; iOS evidence is not inferred from Android results. | WP04, WP24, WP25 |

Tests are targeted: pure-Dart boundary/property/state tests for rules; actual encrypted SQLite tests for constraints/durability/migrations; widget tests for significant guards and accessibility; native integration tests for byte sources and lifecycle. Use synthetic guests/media in fixtures. Statistical sampling is supplementary diagnostics, not a proof of fairness. A real power-loss/force-stop matrix complements transaction fault injection; no test can promise the OS always runs cleanup.

## 8. Quality checks and definition of done

For each implementation change: format/analyse the changed Dart/native code; run relevant domain or encrypted integration tests; build the affected platform when platform/plugin code changes; attach a brief result to the work item. Broaden test scope after integration or when failures justify it, rather than rerunning every device scenario after every text/UI adjustment.

Repository checks will include formatting, static analysis, domain tests, encrypted migration fixtures, Android release build and dependency/licence inventory. iOS build jobs require a macOS runner; configure that when available. Do not mark a skipped job as evidence of passing iOS. Record exact SDK/native-library hashes and code-generation steps; regenerated output must be reproducible.

An implementation package is done when its acceptance evidence passes, code and relevant docs are reviewable, schema changes include upgrade tests, no sensitive data/signing material is committed, and all linked blocking defects are resolved. An external service account/signing prerequisite can block release without invalidating completed domain work; record the dependency rather than hiding it.

Performance evidence uses a consistent Tab S10+ display mode (60 Hz for the baseline run), recorded battery/charging condition, actual firmware, build mode and asset sizes. Capture draw p95 over at least 1,000 committed draws across synthetic runs; use a separate 30-minute media soak because a short 1,000-prize run is not necessarily long enough. Capture first-run 100k initialisation independently. Profile/release differences are documented; final durability/storage evidence comes from the installed release build.

## 9. Local Android delivery and test procedure

The initial delivery artifact is a versioned signed APK with SHA-256 checksum and build manifest. A debug build is suitable for early developer connection only; acceptance includes the installed release configuration so encryption/native linking/shrinking are exercised. Android requires APK signing; retain the same application ID/signing identity for updates that preserve app data. Keep signing material outside the public repository. [Android signing](https://developer.android.com/studio/publish/app-signing), [Flutter Android deployment](https://docs.flutter.dev/deployment/android).

Proposed handover procedure:

1. Record the Tab S10+ firmware/free storage and ensure a secure device credential is configured. Use synthetic events for testing.
2. During setup, connect with USB debugging/ADB and authorise the specific development computer, or install the locally supplied APK through the device's supported installation flow. Document any Samsung/OEM setting that actually blocks installation rather than guessing it in advance. [Android hardware setup](https://developer.android.com/studio/run/device).
3. Verify APK checksum, application ID, signing fingerprint and version; install without uninstalling the previous build when testing an update. Installation permission is a device-local user step, not a reason to publish to a store.
4. Run a rehearsal: create an event with gapped ranges, add guests, preview media, start/lock, draw, pause, Stop, restart and resume. Finish all prizes and inspect ordered results.
5. Exercise rotation/window resize, manual speaker setup, sound disabled, backgrounding, force-stop recovery, low-storage refusal and wrong/denied authentication.
6. Disable network connectivity for offline acceptance and confirm there is no runtime network dependency. Use a separate authorised test method for traffic/backup inspection; do not infer privacy merely because airplane mode happens to work.
7. Deliver pilot notes with pass/fail results, known limits, supported firmware and data-loss policy. Avoid uninstall/reinstall as a routine fix because it can destroy local data.

App signing credentials and database encryption secrets are separate. Losing a pilot signing key can block update installation; losing the database key can make saved data unreadable. The runbook covers both without embedding either in documentation. No automatic cloud logs, backup or crash report service is introduced for test convenience.

## 10. GitHub setup after this plan is approved

Use the connected GitHub capabilities when available and sufficient; otherwise use authenticated GitHub CLI for the unsupported operation. Inspect account/repository/project state first. Target the authenticated user's personal namespace, not an organisation inferred from the folder name. Do not assume `4digit314` is the authenticated owner without inspection.

Post-approval sequence:

1. Confirm authenticated personal owner and repository/project name availability. Reuse a clearly matching existing resource only after checking its contents; do not replace unrelated resources.
2. Create the requested **public** repository `Ruffle`, preserving this workspace's research/design records. Initialise/connect the local checkout without overwriting existing files. Keep device data, user media, local secrets, signing keys and generated local build output out of the repository.
3. Create personal project `Ruffle-Project` and link the repository. Configure board/table views for priority, module, phase, milestone and dependencies, with suitable custom fields supported by the platform.
4. Convert approved phase exit gates into milestone-based project planning, using exact milestone identifiers `RUFLE-M1`, `RUFLE-M2`, etc. GitHub milestones belong to the repository; link their issues into the project rather than pretending the project itself owns native repository milestones.
5. Publish sequenced issues with `RUFFLE-XY-Mn-mm` in the title/body, repository milestone, priority/effort/module/phase labels, acceptance criteria, dependencies and validation evidence fields. Link every issue to the project and retain the business ID even if the native issue number differs.
6. Verify counts, milestone/project membership, dependency references and labels. Report the created URLs and any genuinely unavailable project capability rather than claiming an unsupported automation exists.

Proposed two-letter module vocabulary: `AP` application shell, `DA` data, `SE` security, `EV` events, `GU` guest registration, `RA` raffle, `ME` media, `PL` platform, `UX` interface/accessibility, `QA` verification, `RE` release/build. Choose one primary module per issue and additional labels for cross-module work. Work-item sequence `mm` is zero-padded and unique within its milestone across modules; splitting an issue allocates a new ID, never renumbers published items.

Suggested labels: `module:raffle`, `module:media`, etc.; `phase:feasibility`, `phase:foundation`, `phase:pilot`, etc.; `priority:P0`, `priority:P1`, `priority:P2`; `effort:S` (≤2 days), `effort:M` (3–4 days), `effort:L` (5+ days or split); `type:spike`, `type:feature`, `type:bug`, `type:test`, `type:docs`; `platform:android`, `platform:ios`, `platform:shared`. Use the upper estimate for effort labels. Project status: Backlog, Ready, In progress, Blocked, In review, Done. Track blocked reason explicitly; do not mark a package done because dependent hardware is unavailable.

No milestone dates are proposed until staffing and feasibility results support them. The public repository requirement applies to source code; it does not publish real event records or mean a public store release.

## 11. Risk responses and scope control

| Trigger | Required action |
|---|---|
| Wrong-key/tamper check passes unexpectedly or plaintext SQLite loads | Stop persistence work; fix cipher build/configuration and repeat release-build evidence before using real data. |
| Database media requires persistent plaintext or exceeds measured budgets | Present measured alternatives and request approval for a concrete design/storage amendment; preserve the existing requirement in the meantime. |
| Actual One UI device controls differ from generic Android behaviour | Update capability matrix and preparation flow; no hidden system privilege dependency. |
| Crash tests lose winner identity or allow duplicate tickets | Block pilot delivery until durable transaction/recovery invariants pass. |
| No Mac/iPad | Continue permitted Android pilot work; keep iOS packages open and cross-platform completion pending. |
| Performance misses targets | Profile DB/channel/decoder/UI path, optimise measured bottlenecks; request specific target/limit changes only with evidence. |
| Public distribution later requested | Resolve paid-ticket/prize/country model and review applicable distribution rules before that separate release. |
| Request for export/reset/redraw/permanent deletion | Treat as scope change with explicit security/lifecycle/UX design; do not insert a shortcut into the existing result model. |

## 12. Approval requested

Approve this plan and the companion technical design to proceed with the requested GitHub milestone/project/work-item setup. Approval includes:

- Android local pilot on Samsung Galaxy Tab S10+, followed by separately evidenced iOS parity.
- Feasibility gates for encryption and database-contained media before committing the larger implementation effort.
- The concrete service/data/state/UX design, acceptance scenarios and provisional work estimates.
- A public source repository, personal `Ruffle-Project`, exact requested identifier conventions and module/priority/phase/effort tagging.

The estimate will be revisited after the native media feasibility work. Actual firmware, signing custody and iOS hardware availability are setup dependencies; no further product answer is required to approve this plan. Store release, cloud services, portable backups and broader feature scope remain outside this delivery proposal.
