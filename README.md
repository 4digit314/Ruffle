# Ruffle

An offline raffle app for Android and iOS tablets, with encrypted local storage, event administration, recoverable draws and full-screen presentation.

The architecture and implementation plan were approved on 9 December 2026. Android implementations now cover encrypted storage, authenticated event management, restricted guest registration, atomic first Play, durable draws and saved results. WP11 and the M4 continuation are covered by [PR #39](https://github.com/4digit314/Ruffle/pull/39) and [PR #40](https://github.com/4digit314/Ruffle/pull/40). M5 media and presentation implementation is complete for the agreed local/Galaxy batch in [PR #41](https://github.com/4digit314/Ruffle/pull/41), covering encrypted media imports, home/event playlists, frozen settings and committed-result presentation; its scoped acceptance evidence and later project gates are recorded below. The first acceptance target is a Samsung Galaxy Tab S10+ with locally installed Android test builds. iOS validation is deferred for the current batch and remains a separate project acceptance gate. CI is excluded from this batch.

## Design and delivery plan

M6 Android pilot validation is in progress: adaptive/accessibility fixes,
independent security/recovery/performance checks and the pilot runbook. Signing,
M13 OEM transfer, decoder-budget review and further worst-case automated checks are deferred;
the pilot gate remains open. On 16 December 2026 the operator removed TalkBack
from the app requirements and acceptance gates. Other layout, text-size,
contrast, keyboard and reduced-motion requirements remain in scope.
The parallel themed-animation feasibility investigation is separate from this
acceptance baseline.
Android #21 is accepted and #22 M01–M12 pass. #23 runbook, verified manual-test
manifest and operator handover preparation are complete; final pilot delivery
and #22/#23 acceptance remain open. See the current summaries in the
[M6 validation record](docs/m6-android-validation.md), [manual-test manifest](docs/m6-manual-test-manifest.md)
and [handover record](docs/m6-pilot-handover.md).


The bundled **Winter glow** theme is the default Home/raffle background when no
media is selected. Choose it explicitly in the background picker to use it with
an existing media configuration. Reduced motion keeps the scene still.

- [Architecture research](Research/Architecture/Ruffle-Architecture-Research-v1.1.md)
- [Technical design and UX specification](Research/Architecture/Ruffle-Technical-Design-v1.2.md)
- [Implementation plan](Research/Architecture/Ruffle-Implementation-Plan-v1.2.md)
- [Milestone project plan](Research/Planning/Ruffle-Milestone-Project-Plan-v1.0.md)
- [GitHub publication and verification record](Research/Planning/Ruffle-GitHub-Publication-v1.0.md)
- [M1 toolchain baseline](docs/m1-toolchain-baseline.md)
- [Current event-management Android evidence](docs/wp11-validation.md)
- [Current durable raffle Android evidence](docs/m4-android-validation.md)
- [Current media and presentation Android evidence](docs/m5-android-validation.md)
- [M6 Android pilot validation](docs/m6-android-validation.md)
- [Android pilot runbook draft](docs/m6-pilot-runbook.md)

## Project tracking

- [Ruffle-Project](https://github.com/users/4digit314/projects/6) — personal project
- [Milestones](https://github.com/4digit314/Ruffle/milestones) — seven delivery gates
- [Work items](https://github.com/4digit314/Ruffle/issues) — 26 prioritised packages with 50 native dependency links

See the project and work items for current review and merge status. Android evidence does not establish iOS parity or completion of the M6 pilot gate.

GitHub work-item identifiers follow `RUFFLE-XY-Mn-mm`; repository milestone identifiers follow the requested `RUFLE-Mx` spelling. The public repository contains source/design material, not event databases, guest records, imported media or signing credentials.
