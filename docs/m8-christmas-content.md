# M8 Christmas sub-theme content and festive montage

16 December 2026. [RUFFLE-ME-M8-05 / #47](https://github.com/4digit314/Ruffle/issues/47), **RUFLE-M8, separate from M6**. Authoring base: finalized shared contract commit `66780ec3024dbfe6007bd473ea6ad41750f2e8ee`, PR #59. Approved source host is reused unchanged from #45/#58. [Owner review index](../Research/Art/M8/Christmas-v1/README.md).

## Content and storyboard

| Preset key suffix after `ruffle.christmas.v1.` | Ambient narrative | Shared short/static roles |
| --- | --- | --- |
| `tree-gifts` | Original decorated fir, paper-like warm wash, gold ribbon/ornaments, gift boxes and table. Host offers gifts at 8–16 s and waves at 36–42 s beside a festive recipient. | Six-second greeting; three-second gift/gold-stroke celebration; neutral host poster. |
| `santa-journey` | Host greets original Santa at 10–16 s. Santa leaves foreground at 19–22 s; sleigh with two reindeer passes at 24–50 s while host waves at 28–36 s. Santa returns after landing at 52–55 s. Ground Santa and flying Santa never appear simultaneously. | Same host greeting/gift durations; poster fixes a visible sleigh-team snapshot at 34 s. |
| `lit-village` | Four original lit houses, wreaths, lanterns, festive tree and winter-clothed residents. Host offers gifts at 10–18 s and greets at 36–42 s. Ten-second gentle lamp cycle, no flashing. | Shared greeting/gift roles and a static village poster. |
| `festive-montage` | Tree postcard 0–20 s, Santa journey 20–40 s, village 40–60 s. Two-second eased dissolves at 18–20, 38–40 and 58–60 s. Each postcard traverses its leaf story at 3× speed; the host remains single and continuous with its own timed gift/wave cues. | Greeting and celebration keep the active scene; poster is one tree/village/sleigh collage with the host at normal size. |

All ambient cycles are 60 seconds and repeat indefinitely. Original scene geometry, palette and approved rig are reused across roles. Poster/reduced-motion rendering is stable and has no advancing effects, greeting or celebration. Artwork contains no event name, ticket number, counter or interactive controls. The review UI is a separate tool with no raffle/database commands.

## Contract and rendering

[christmas_theme.dart](../lib/features/media/application/christmas_theme.dart) supplies immutable v1 presets, palette, independent weather/host/overlay seed inputs, timeline metadata and viewport anchors. Definitions pass `ScenePreset.validate()`. Host `(0.82,0.78)`, ground `(0.82,0.86)` and sky `(0.5,0.2)` remain responsive. Leaf scenes declare their real partner/doorway/vehicle context only; tree does not invent a vehicle or doorway, and the changing montage declares only common host/ground/sky anchors. A coordinate marks a storyboard reference, not a promise that an animated partner is present at every instant. Future contextual overlays still need activity-specific art review/compatibility checks under #53.

Quiet rectangles reserve viewport `(0.35,0.29)–(0.70,0.57)` and `(0.02,0.88)–(0.98,1)`. Detailed props stay at the edges/lower scenery; low-opacity snow/motes may cross quiet areas. Background gradients fill every viewport, without letterboxing; original parts use responsive anchors rather than losing important actors to a central crop. Actual Ruffle home/wheel/winner contrast and accessible controls remain packaging/UI integration checks under #54/#55; review sheets are not proof of those product layouts.

This content pack selects the shared **Flutter renderer baseline** with `nativeEffectLayers: 0`, as allowed by contract v1. The overall selected Flutter/Compose architecture remains unchanged: winter retains its bounded Android Compose snow layer; Christmas does not need another native surface. This avoids drawing duplicate complete scenes or adding a new platform channel. iOS uses the same Flutter code; physical iPad evidence remains separate.

[christmas_artwork.dart](../lib/features/media/presentation/christmas_artwork.dart) owns three static scene pictures plus Santa/deer/sleigh cut-outs and the approved 21-texture ink/wash host. Static scenery is recorded once per viewport size; resize disposes/replaces the three scenery pictures. At most two cached scene layers participate in a montage dissolve. No retained frames, arbitrary downloaded content, dynamically growing cache or per-frame channel artwork. Exactly 72 seeded particles are generated once per selected preset and evaluated analytically from bounded time, independent of raffle selection randomness. No MP4, audio track or runtime font was added.

[christmas_scene.dart](../lib/features/media/presentation/christmas_scene.dart) uses the accepted bounded 30-step clock. Pause, reveal, inactive/background/lock, disabled tickers and reduced motion stop it. A preset requested during reveal stays pending until an ambient wrap after reveal. Static/reduced-motion or preparation-failure posters apply it as soon as reveal ends because their clocks have no loop boundary. Celebration advances its three-second role time independently from the continuing ambient scene time, so it cannot reset a sleigh flight or montage postcard. Texture preparation failure stops motion and shows the static/vector host fallback. Disposal releases clock, listener, pictures and host textures, including a pending conversion. The player has no database, draw or acknowledgement authority.

## Review and reproduction

Use the local SDK documented in [M1 setup](m1-toolchain-baseline.md), with locked dependencies:

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub test/christmas_theme_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf' # optional local review labels
flutter test --no-pub tool/christmas_preview_test.dart
```

Exporter outputs go to ignored `build/m8-christmas-preview/`: 12 contact sheets, eight landscape/portrait posters, role/seed/anchor/cache manifest and 120 montage frames. Frames numbered `000.png` through `119.png` encode at two frames/s for a 60-second review GIF. The approved review copies and source/export hashes are in [Christmas-v1](../Research/Art/M8/Christmas-v1/README.md). Local review labels use Segoe UI; font data is not redistributed. The renderer and local font affect byte-identical exports, while source geometry and seeds remain deterministic.

For live motion, run the isolated `tool/christmas_review.dart` entry point on an appropriate development target. It offers preset selection, Pause/Resume, static poster and celebration preview. It does not initialize production storage. **Do not install this review target over a retained M6 app**; physical-device review must use an isolated application ID and preserve existing app data/settings. No device build/install was performed in this authoring session.

## Validation and cost

Flutter analysis passed; all **27** relevant tests passed: eleven Christmas tests plus the shared contract/winter/clock/rig regressions. Coverage includes each set's metadata, retained winter catalogue entries, no premature Christmas registration, deterministic eight-hour particle/montage repetition, bounded caches across frame/resize/disposal, pending host conversion disposal, pause/reveal/background/ticker/reduced motion, static preparation failure, intro skip, ambient continuity during celebration, deferred preset changes and a 320 × 480 review UI at 200% text. The preview exporter passed and checks opaque edge coverage. Landscape/portrait posters and journey role sheets were visually inspected.

Bounded owned-resource observations from the Flutter test renderer: six pictures, approximately **49,720 command bytes**, and 21 host textures / **3,053,304 decoded bytes**. These are command/cache observations, not total process/GPU memory, frame pacing or sustained thermal evidence. The three runtime source files total **32,477 normalized UTF-8 bytes / 8,715 gzip bytes**. Review PNG/GIF exports total **3,323,529 bytes**, outside runtime assets. Added bundled media is **0 bytes**. Source gzip does not measure compiled Dart/APK cost; final APK/library accounting remains #54/#55. No dependencies or lockfile changes were made.

No device performance ranking, leak-free claim, sustained Galaxy acceptance, actual production overlay/contrast validation, Android release-build delta or physical iOS result is inferred from these local checks. Production packaging/UI and device acceptance remain #54/#55/#56 gates, separately from the completed #47 authoring batch.

## Art review and publication boundary

The approved [content plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires **“Commit only original approved artwork/code”** and per-pack artwork review. On 16 December 2026 the owner explicitly approved the Christmas artwork and authorised committing, pushing and opening a PR for #47. This approval covers the tree/gifts, Santa/reindeer journey, lit village and festive montage review set, separately from the prior winter/host approval. The owner subsequently instructed review, fixes, merge of PR #60 and closure of #47. This finalizes the Christmas authoring batch; production packaging/UI and device validation remain #54/#55/#56 and are not claimed complete. Production catalogue publication is separately assigned to #54, so existing winter/home/event assignments and immutable event snapshots are unchanged. No M6 worktree, app, data or acceptance was modified.

## PR #60 review and scoped acceptance

The 16 December review found a queued preset could remain stuck after reveal in reduced-motion mode, which has no ambient wrap. The new regression reproduced the failure before the fix; static posters now apply pending changes once reveal ends. Existing animated boundary behavior and artwork remain unchanged. Flutter analysis and all 27 relevant tests passed after the fix; format/whitespace and all source/export provenance hashes were checked. No CI checks are configured for this PR.

Owner instruction: “Review PR #60, fix any issues, then merge it and close #47. Keep this separate from M6.” This closes the approved content-authoring scope without asserting a fresh Android build/install, compiled package delta, sustained device trial, production foreground contrast or physical iOS result. The original source-authoring base and review export hashes are retained; source hashes and source byte accounting reflect the review fix.
