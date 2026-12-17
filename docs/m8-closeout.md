# M8 non-iOS delivery closeout

**17 December correction:** M8/#43 and host #45 are reopened after the owner
rejected the installed procedural host likeness and animation quality. Earlier
art acceptance/closeout below is historical. A larger, reference-derived
[three-style animated review sample](../Research/Art/M8/Host/Fidelity-review-v2/README.md) is available; it is not yet
accepted or integrated into production. Other delivered packs remain recorded.


16 December 2026. [RUFFLE-ME-M8-01 / #43](https://github.com/4digit314/Ruffle/issues/43), RUFLE-M8, **separate from M6**. The owner requested review and completion of remaining non-iOS work after [deferring all iOS work indefinitely](ios-deferral.md). This closes the Android/shared content delivery scope; it does not assert iOS parity, M6 pilot acceptance or general release readiness.

## Delivery audit

| Scope | Completed evidence |
| --- | --- |
| Winter, approved tuxedo host and memory investigation (#44/#45/#57) | [Delivery acceptance](m8-delivery-acceptance.md), unchanged rig v1, accepted winter 30-minute memory retest |
| Shared authoring/timeline/overlay contract (#46) | [Contract v1](m8-scene-contract-v1.md), immutable keys, independent visual seeds, bounded motion and compatible single-host compositions |
| Christmas and five location packs (#47–#52) | Merged PRs #60–#69, including owner-approved detailed landmark and lighting revisions |
| Five Christmas/location compositions (#53) | Merged PR #70; approved four lighting options and unchanged host |
| Offline production integration (#54) | [Library record](m8-theme-library.md), merged PR #71: 50 base presets, 191 fixed choices, eight families, production Home/event selection, frozen saved references and rights manifests |
| Galaxy validation (#55) | [Validation](m8-galaxy-validation.md), merged PR #72: full offline library pass, real credential/lock segment, real portrait/landscape/freeform/paired split-screen and restored settings |
| Original feasibility publication (#43) | [Historical research](../Research/Architecture/Ruffle-Themed-Backgrounds-Research-v1.0.md), [corrected interpretation](winter-background-feasibility.md), [reference lab](../experiments/winter_lab/README.md) and [exact file inventory](../Research/Measurements/M8/2026-12-16-closeout/reference-lab.json) |
| Physical iPad (#56) | Open in the deferred RUFLE-M7 iOS Backlog; no device or native iOS acceptance |

All non-iOS child issues #44–#55 and #57 are already closed/Done. The parent checklist is reconciled against these delivered results, retaining its original measurement history. The owner moved still-open #56 to the deferred RUFLE-M7 iOS backlog and closed M8. The unperformed iPad acceptance remains unchecked and is neither passed nor waived.

## Final corrections

Winter's skippable intro control used a fixed 12-pixel offset from the whole viewport, ignoring system insets. It now uses SafeArea and the same top-left placement/padding as the other packs. Scenery still fills the viewport. A regression check exercises all eight families at landscape, portrait and narrow resized sizes with asymmetric insets and 200% text, checks full scene extent/control bounds and taps Skip intro. This is shared Flutter/Android content work; it neither changes the approved drawing/rig/contract nor resumes iOS work. The source-rights manifest updates only the winter source hash and source-byte accounting; all 191 approved poster files/keys remain unchanged.

The previously local original #43 research/lab is now archived publicly with a prominent measurement correction. The original fully-live test, code, lockfiles, scene and silent MP4 are preserved as feasibility history, outside production assets. The lab has no approved production host and is not an additional production theme. Raw logs, SDKs/caches, APKs, device identifiers, signing material, portraits and synthetic/user databases remain excluded. Historical proposals and dependency versions are not new recommendations or a resumed authoring programme.

`python tool/prepare_m8_renderer_lab.py` validates the archive inventory and the ten #55 reference hashes, then creates a new ignored `build/m8-renderer-lab` copy. It adds only the report hook and normal-binding driver and checks both exact measured hashes before use. It refuses to overwrite an existing copy. This makes the previously local reference source reproducible without modifying production or operating a device. Native source and driver line endings are reproduced explicitly to retain the measured byte identities. Resolve/build the prepared lab with its own locked dependencies and run the existing `tool/run_m8_renderers.py` when a device is reserved. The archive's legacy fully-live comparison runner is not the normal-binding hybrid procedure.

## Acceptance limits retained

The integrated production-hybrid measurement remains the owner-shortened **900.766 seconds after 120 seconds warm-up**, using the normal Flutter binding and real timers at fixed 60 Hz. It passes the unchanged memory regression screens: -0.977 MiB first/last five-minute median change and -0.03665 MiB/min final-ten-minute slope. This is one representative native-snow/approved-host workload; all 191 choices received separate functional/static checks, not individual sustained profiling. The original normal-binding three-renderer replay is short/shared-process evidence, not a performance ranking. Category allocation growth, instrumentation/USB-power limits and excluded incomplete/System UI attempts remain documented.

Approved size ceilings remain 6 MiB compressed library assets, 8 MiB universal APK growth, 80 MiB universal APK total and 5 MiB per procedural pack. The #54 APK remains historical measured evidence; the closeout build is recorded separately in the [closeout verification](../Research/Measurements/M8/2026-12-16-closeout/README.md). Historical #55 APK/source identities are not relabelled as measurements of this safe-area correction.

Physical iPad acceptance is explicitly deferred. Screen-reader and full Android pilot/release acceptance are outside this M8 closeout; no additional M6 sign-off or Android device/data operation is performed here. The approved art, lighting choices, host rig, saved keys, shared contract, winner persistence and dependency locks are retained.

The closeout release build uses `flutter build apk --release` with the locked dependencies. In this SDK, `--no-pub` also skips platform-plugin regeneration; after a test run this can retain integration-test registration that is excluded from release dependencies. Two such local attempts failed before a normal release build regenerated the correct release metadata. No generated registrant, SDK change or dependency change is committed.
