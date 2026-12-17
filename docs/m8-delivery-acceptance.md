# M8 winter and host delivery acceptance

**17 December correction:** M8/#43 and host #45 are reopened after the owner
rejected the installed procedural host likeness and animation quality. Earlier
art acceptance/closeout below is historical. A larger, reference-derived
[three-style animated review sample](../Research/Art/M8/Host/Fidelity-review-v2/README.md) is available; it is not yet
accepted or integrated into production. Other delivered packs remain recorded.


16 December 2026, Europe/London. Scope: #44 winter, #45 reusable owner character and the measured memory correction under #57. This is the first M8 content batch; parent #43 and the remaining M8 theme/library work stay open.

## Owner approval

The owner explicitly instructed:

> Approve the implemented host likeness/style and winter artwork. Finalize the M8 delivery and close #44 and #45. Keep this separate from M6.

This approves the original implemented rig and winter artwork in [Rig-review-v1](../Research/Art/M8/Host/Rig-review-v1/README.md), including the disclosed simplified face and shared front/three-quarter geometry. Skins 01/02/04 remain the animated directions; 03 remains static backup. The supplied MR1/MR2/MR3 photographs stay private and are absent from the source delivery and app bundle. Review sheets, generated concept references and motion GIF are development artifacts; runtime artwork is authored procedurally and prepared into bounded textures.

## Delivered scope

- Three immutable winter presets, offline in the built-in catalogue: snowy evening, blue hour and quiet night. Existing explicit home/event assignments are preserved.
- Flutter scenery/host/controls with one bounded Android Compose Canvas snow layer; Flutter snow/static fallback for other platforms, native failure and reduced motion.
- Reusable 60-second ambient story, six-second skippable arrival and three-second celebration after successful committed-result acknowledgement. No raffle-selection RNG is used for visual variations.
- Transparent bottom raffle panel, frozen reveal/acknowledgement and 200% text-scale scrolling. Viewport and host anchoring verified in portrait/landscape.
- Fixed particle arrays, bounded frame-timing ring, 21 explicitly disposed textures (3,053,304 decoded bytes), reused drawing objects and standard platform-view composition. Optional Compose adaptive-refresh heuristic disabled to bypass the pinned NaN-request defect; revisit when upgrading Compose or adding other Compose UI.

## Validation and binary identity

The [completed hybrid trial](../Research/Measurements/M8/2026-12-16-winter-hybrid-compose-workaround/README.md) used normal `WidgetsFlutterBinding`, real timers, 120 seconds of separately recorded warm-up and **1800.489 seconds at 60 Hz**. CPU averaged **75.81% of one core**; PSS start/median/end was **376.40/380.15/376.03 MiB**, range **366.31–392.05 MiB**. First/last five-minute median change **+3.975 MiB** and final ten-minute slope **+0.154 MiB/min** passed the unchanged ≤5 MiB and ≤0.2 MiB/min screens. Peak AP/BAT/SKIN **26.8/22.8/26.8°C**; 179 direct thermal samples, zero errors, sampled thermal status 0. No forced GC; VM CPU sampling verified off. Failed/partial controls remain preserved.

The final separate Galaxy functional smoke passed all presets, pause/resume, background return, reduced motion, native-control failure fallback, portrait/landscape, transparency and saved-result/reveal/acknowledgement. Exact display preferences were restored; the isolated synthetic M8 app was uninstalled and other Ruffle package inventory was unchanged. No M6 app-data commands were issued.

Flutter analysis, focused winter/rig/clock/telemetry/presentation tests, media/snapshot regressions and ten locked Android unit tests passed. Final full-suite validation is recorded in [delivery-checks.json](../Research/Measurements/M8/2026-12-16-winter-hybrid-compose-workaround/delivery-checks.json).

Measured profile APK SHA-256: `fec14f8eac601c550eda6a252ff9023820bf392edee40477c143eda3f9dcc553`. Installed APK independently matched it before the functional APK replaced it. Per-file hashes preserve the original uncommitted measurement state; delivery changes only documentation/provenance and does not rewrite that historical identity.

Universal release build and inspection passed: **67,814,090 bytes**, SHA-256 `16f98d5178dc69061d7457b53da38bf66d4678b4c5eccebe1ec711c97f5172f4`; **+1,204,800 bytes (1.149 MiB, 1.81%)** versus accepted M5, with identical Flutter engine binaries for all three ABIs. Production ID, non-debuggable, no HCPP opt-in, no defined/renamed isolated test classes or source portraits/review media. Built/inspected only; not installed over M6. A CupertinoIcons font-family build warning is recorded in the evidence.

## Delivery boundaries

The source branch `codex/m8-winter-theme` starts from completed M5 `3b0bddfb87240f67f88ebb26d01a2e3a09ff5203` and includes no M6 commits. Local SDKs, keys, device identifiers, databases, event/guest records and imported media are excluded. This delivery does not change M6's worktree, branch or tablet app state.

This is a scoped winter/host delivery, not completion of milestone M8 or a signed store/pilot release. Full multi-theme packaging, native authentication/imported-video compatibility and corrected normal-binding three-renderer testing remain #54/#55; physical iPad remains #56. USB-powered instrumented-profile measurements do not prove leak absence, release performance or battery savings.
