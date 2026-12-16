# M8 Christmas and location compositions

16 December 2026. [RUFFLE-ME-M8-11 / #53](https://github.com/4digit314/Ruffle/issues/53), **RUFLE-M8, separate from M6**. Authoring branch `codex/m8-christmas-locations`, isolated from M6 and based on merged German PR #69 (`6d0cddd64feefe1be984fa3904568e90ce8cc562`). [Owner review index](../Research/Art/M8/Christmas-locations-v1/README.md). **Owner approved the five Christmas/location compositions and all four lighting options on 16 December 2026 and explicitly authorised commit, push and a PR for #53.** Existing shared contract #46 / PR #59, host #45/#58 and location approvals are unchanged.

## Representative storyboard

Exactly five versioned keys under `ruffle.christmas-locations.v1`: London/Tower Bridge (`london`), Tallinn/Raekoja plats (`tallinn`), Copenhagen/Nyhavn (`copenhagen`), France/Loire château (`france`) and Germany/Munich Marienplatz (`germany`). Reuse the current approved base painter, one approved host rig and an original shared Christmas overlay. This is the small representative set requested by #53, not another family montage or the full Cartesian product.

The overlay adds a detailed tiered pine with branch needles, red/gold baubles, ribbon, star, three tied presents and a low timber display deck, plus restrained festoon lights. Original geometry follows the approved Christmas visual vocabulary without creating the Christmas painter or a second host. The French tree/festoon are shifted left to preserve the existing musician. London and Nyhavn add a bounded sinusoidal warm reflection layer in the existing river/canal. Existing detailed landmarks, people, transport and local lighting are unchanged.

Base ambient cycles remain 60 seconds, intros six seconds and skippable, celebrations three seconds, posters static. Host/world seeds, skin, rig, geometry and timeline objects are reused; the Christmas overlay has its own deterministic seed. Intro and celebration use bounded role time while world/boat/reflection motion continues from the ambient clock. Poster freezes world time at zero, including reflections. Every composition has fixed daylight, sunset, early evening and late evening options; warm decoration lighting follows the inherited lamps-on treatment, without flashing or an automatic day/night cycle.

London keeps its passing boat and quay greeting. Nyhavn keeps the approved arrival/departure sequence; the one host temporarily travels inside the boat rather than appearing twice. He is visible on the quay for greeting/gift phases and in finite/static roles. Tallinn/Munich retain gift offers to guests/audience and France its basket presentation; no completed hand-to-hand transfer is claimed.

## Contract and runtime

Compiled immutable presets use shared schema v1 and explicit one-to-one lighting adapters. Overlays require host/ground/sky anchors, ink/paper/red/gold palette channels and wave/gift activity. They declare actual decoration/reflection bounds. Base geometry supplies quiet regions: central `(0.40,0.25)-(0.71,0.55)` and lower `(0.02,0.89)-(0.98,1.00)`. Overlay raster checks keep both transparent and the host's right-side area clear; France also protects the musician. Compatibility is checked at landscape, portrait and narrow sizes. All selected bases disallow snow; the combined base/overlay particle count is zero. No native surface/channel or additional runtime dependency is introduced.

One selected base owns the only host and its bounded picture cache. The overlay replaces one cached picture when size/lighting changes; reflections have no history. Selecting another location disposes the previous artwork/cache and prepares only the current candidate. An asynchronous completion cannot restart a disposed/replaced scene. Pause, reveal, lifecycle background/inactive state, disabled tickers and reduced motion stop the clock. Host-cache failure uses a stable static fallback. Preset/lighting changes during reveal are queued and apply after reveal at the next loop boundary, or immediately after reveal in static mode. Scenes are decorative, ignore pointer input and are excluded from semantics.

The isolated review entry point does not access event/guest data, raffle RNG, persistence or media assignment. Versioned keys deliberately remain absent from the production bundled catalogue until #54. Existing packs, host rig, shared schema/clock and M6 files remain unchanged.

## Reproduction and validation

Use the locked Flutter SDK and local setup in [M1 baseline](m1-toolchain-baseline.md). No toolchain or lockfile change. `flutter pub get --offline --enforce-lockfile` completed without dependency changes. `dart format` and `flutter analyze --no-pub` passed. All **122 relevant tests passed: 14 composition tests plus 108 existing M8 regressions**. Checks cover compatibility/identity, control/host/musician overlay transparency, opaque edges and rendered loop seams, four lighting choices, cache replacement/disposal, pending prepare disposal, rapid switching, static/poster determinism, reveal queuing, celebration world continuity, pause/lifecycle/ticker behavior, intro skip and host-cache failure. The review controls also render at 320×480 with 200% text scaling.

```powershell
flutter analyze --no-pub
flutter test --no-pub test/christmas_location_test.dart test/germany_theme_test.dart test/france_theme_test.dart test/christmas_theme_test.dart test/britain_theme_test.dart test/estonia_theme_test.dart test/denmark_theme_test.dart test/christmas_detail_test.dart test/britain_detail_test.dart test/estonia_detail_test.dart test/denmark_detail_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf'
flutter test --no-pub tool/christmas_location_preview_test.dart
```

The exporter writes ignored `build/m8-christmas-locations-preview/`: 40 full-size posters (five scenes × four lighting choices × two orientations), ten lighting sheets, fifteen role sheets, two overviews and five sets of 120 ambient frames. Local Segoe UI labels are optional; font bytes are not bundled. Byte-identical labels depend on font/renderer. Full-loop GIF encoding uses FFmpeg's `palettegen=stats_mode=diff` and `paletteuse=dither=sierra2_4a`, input at 2 fps, looping indefinitely; each is verified as 120 frames / 60 seconds. Only the 67 PNGs and five GIFs are retained for review; frames stay ignored. The manifest records 40 compatibility/cache samples, and provenance hashes all 22 new/reused source files and 72 exports.

Live review: `flutter run -t tool/christmas_location_review.dart` on an isolated development target. No device build/install or M6 app/data operation was performed.

## Cost and approval boundary

Three new runtime files: **25,159 normalized UTF-8 bytes / 6,562 gzip bytes**. New bundled media: **0 bytes**. Review-only 67 PNGs and five GIFs: **11,675,684 bytes**. One active base cache plus one overlay: **at most 10 pictures**, approximately **133,376–259,760 command bytes** across measured full-size posters. One inherited host cache: **21 textures / 3,053,304 decoded bytes**. Existing base source/assets are reused, not newly bundled. Source gzip does not measure compiled APK size; picture commands exclude process/GPU/compositor costs. No fresh APK delta, total library cost or sustained runtime/thermal measurement is claimed.

The [approved M8 plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires: “Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests.” Owner approved the five Christmas/location compositions and all four lighting options on 16 December 2026 and explicitly authorised commit, push and a PR for #53. Issue #53 remains open, board In review. Production packaging/UI is #54, Galaxy/native compatibility and sustained profiling #55, physical iPad #56. These stay separate from the M6 pilot.
