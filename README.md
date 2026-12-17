# Ruffle

**17 December correction:** M8/#43 and host #45 are reopened after the owner
rejected the installed procedural host likeness and animation quality. Earlier
art acceptance/closeout below is historical. A larger, reference-derived
[three-style animated review sample](Research/Art/M8/Host/Fidelity-review-v2/README.md) is available; it is not yet
accepted or integrated into production. Other delivered packs remain recorded.
The [new anatomy/likeness pose study](Research/Art/M8/Host/Fidelity-review-v3/README.md) uses the owner-selected
Option 04 master likeness across all three styles and increases host height to 75%.
Final motion and production integration remain open.


An offline raffle app for Android and iOS tablets, with encrypted local storage, event administration, recoverable draws and full-screen presentation.

The architecture and implementation plan were approved on 9 December 2026. Android implementations now cover encrypted storage, authenticated event management, restricted guest registration, atomic first Play, durable draws and saved results. WP11 and the M4 continuation are covered by [PR #39](https://github.com/4digit314/Ruffle/pull/39) and [PR #40](https://github.com/4digit314/Ruffle/pull/40). M5 media and presentation implementation is complete for the agreed local/Galaxy batch in [PR #41](https://github.com/4digit314/Ruffle/pull/41), covering encrypted media imports, home/event playlists, frozen settings and committed-result presentation; its scoped acceptance evidence and later project gates are recorded below. The first acceptance target is a Samsung Galaxy Tab S10+ with locally installed Android test builds. iOS validation is deferred for the current batch and remains a separate project acceptance gate. CI is excluded from this batch.

## Current delivery scope

All iOS work is indefinitely deferred by owner instruction; no iOS provisioning is planned. Issues #4 and #24-#26 remain open/Blocked; #56 remains open in the deferred RUFLE-M7 iOS Backlog, with its unperformed acceptance retained. M8 is closed after completion of its non-iOS scope. See the [deferral record](docs/ios-deferral.md). The [M8 non-iOS closeout](docs/m8-closeout.md) records the delivered approved library, Galaxy evidence and final safe-area/reproducibility corrections. M6 remains separately tracked and is not completed by M8. Older per-pack references below describe their delivery-time gates.

## Design and delivery plan

M6 Android pilot validation is in progress: adaptive/accessibility fixes,
independent security/recovery/performance checks and the pilot runbook. Signing,
M13 OEM transfer, decoder-budget review and further worst-case automated checks are deferred;
the pilot gate remains open. On 16 December 2026 the operator removed TalkBack
from the app requirements and acceptance gates. Other layout, text-size,
contrast, keyboard and reduced-motion requirements remain in scope.
The newer M8 theme library is integrated into the PR source; its acceptance
remains separate from the recorded M6 manual-test baseline.
Android #21 is accepted and #22 M01–M12 pass. #23 runbook, verified manual-test
manifest and operator handover preparation are complete; final pilot delivery
and #22/#23 acceptance remain open. See the current summaries in the
[M6 validation record](docs/m6-android-validation.md), [manual-test manifest](docs/m6-manual-test-manifest.md)
and [handover record](docs/m6-pilot-handover.md).
PR #42 runtime `0caf3b8` is now installed on the Galaxy by in-place update.
Existing events, completed T3 results and M01-M02 ticket 109/acknowledged/1-of-3
state survive; the exact partial-result comparison is complete. See the
[deployment/persistence record](docs/m6-main-integration.md). Remaining M6 gates
are the explicitly deferred evidence and final pilot delivery/acceptance; PR #42
stays draft/unmerged.


Home without assigned media uses **Winter · snowy evening** from the newer
library. An event without selected/inherited media retains main's still fallback.
The older **Winter glow** key remains available for existing/explicit selections.
Reduced motion keeps procedural scenes still. Installed M6 test APK observations
retain their original source/artifact in the validation record.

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

M8 theme content starts with winter, separately from M6. See the [approved content implementation plan](Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) and [parent issue #43](https://github.com/4digit314/Ruffle/issues/43). The owner approved the broader theme backlog and its publication to Ruffle-Project.

The [winter delivery acceptance](docs/m8-delivery-acceptance.md), [implementation/validation record](docs/m8-winter-start.md), [approved host rig](Research/Art/M8/Host/Rig-review-v1/README.md) and [memory investigation](Research/Measurements/M8/2026-12-16-memory-investigation/README.md) track #44/#45/#57. The owner approved the implemented host and winter artwork on 16 December 2026; the corrected 30-minute hybrid test passed the unchanged memory screen. This completes the winter/host batch, with the wider M8 library, M6 and physical iPad acceptance remaining separate.

The [M8 scene/timeline/overlay contract v1](docs/m8-scene-contract-v1.md) defines reusable authoring metadata, renderer roles, composition compatibility and deterministic contact-sheet tooling for #46, using the accepted winter scene and host rig.

The [approved Christmas content](docs/m8-christmas-content.md) and [artwork review set](Research/Art/M8/Christmas-v1/README.md) deliver #47 through PR #60 using the shared contract and unchanged host. Production catalogue packaging, Galaxy profiling and physical iPad validation remain #54–#56; M6 stays separate.

The [approved London/Britain content](docs/m8-britain-content.md) and [artwork review set](Research/Art/M8/Britain-v1/README.md) deliver #48 through PR #61 using the shared contract and unchanged host. Production packaging, Galaxy profiling and physical iPad validation remain #54–#56, separately from M6.

The [approved Tallinn/Estonia content](docs/m8-estonia-content.md) and [artwork review set](Research/Art/M8/Estonia-v1/README.md) deliver #49 through PR #62 using the shared contract and unchanged host. Production packaging, Galaxy profiling and physical iPad validation remain #54–#56, separately from M6.

The [approved Denmark content](docs/m8-denmark-content.md) and [artwork review set](Research/Art/M8/Denmark-v1/README.md) deliver #50 through PR #63 using the shared contract and unchanged host. Production packaging, Galaxy profiling and physical iPad validation remain #54–#56, separately from M6.

The [approved French content and lighting options](docs/m8-france-content.md) and [artwork review set](Research/Art/M8/France-v1/README.md) deliver #51 using the shared contract and unchanged host. Production packaging, Galaxy profiling and physical iPad validation remain #54–#56, separately from M6.

The [Approved German content](docs/m8-germany-content.md) and [artwork/lighting review set](Research/Art/M8/Germany-v1/README.md) cover #52 using the finalized shared contract and unchanged approved host. Owner approved the artwork and all four lighting options on 16 December 2026; production packaging, Galaxy profiling and physical iPad validation remain #54-#56, separately from M6.

The [Christmas/location compositions](docs/m8-christmas-locations.md) and [artwork/lighting review set](Research/Art/M8/Christmas-locations-v1/README.md) prepare the five representative combinations for #53 using the finalized shared contract and unchanged approved host. Owner approved the compositions and four lighting options on 16 December 2026; production packaging and device validation remain #54-#56, separately from M6.

The [offline theme library integration](docs/m8-theme-library.md), [picker review](Research/Art/M8/Library-v1/README.md) and [measured package costs](Research/Measurements/M8/2026-12-16-library-package/README.md) deliver #54 through merged PR #71: 50 approved presets, 191 fixed lighting choices, stable saved keys and production Home/event selection. Owner approved the integration and total size limits on 16 December 2026; Galaxy #55, physical iPad #56 and M6 stay separate.

The [integrated-library Galaxy validation](docs/m8-galaxy-validation.md) and [sanitized measurements](Research/Measurements/M8/2026-12-16-library-galaxy/README.md) complete the Galaxy validation for #55 using the approved contract and host, including real paired split-screen. The owner shortened this sustained run to 15 minutes; historical 30-minute evidence is unchanged. Physical iPad #56 and M6 remain separate.

- [Ruffle-Project](https://github.com/users/4digit314/projects/6) — personal project
- [Milestones](https://github.com/4digit314/Ruffle/milestones) — delivery gates
- [Work items](https://github.com/4digit314/Ruffle/issues) — current packages and native dependency links

See the project and work items for current review and merge status. Android evidence does not establish iOS parity or completion of the M6 pilot gate.

GitHub work-item identifiers follow `RUFFLE-XY-Mn-mm`; repository milestone identifiers follow the requested `RUFLE-Mx` spelling. The public repository contains source/design material, not event databases, guest records, imported media or signing credentials.
