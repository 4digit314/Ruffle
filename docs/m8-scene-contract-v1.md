# M8 shared animation, timeline and overlay contract v1

16 December 2026. [RUFFLE-ME-M8-04 / #46](https://github.com/4digit314/Ruffle/issues/46), **RUFLE-M8, separate from M6**. Based on the [approved winter/host delivery](m8-delivery-acceptance.md), PR #58 (`e19e0b992616a6a19fd3ff5c053a25f37e8d246e`) and the [approved content plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md). This freezes the authoring interface for subsequent packs; it does not deliver those packs or reopen M5/M6.

## Executable definition and compatibility

[scene_contract.dart](../lib/features/media/application/scene_contract.dart) defines immutable preset, geometry, palette, seeds, timelines and overlay requirements. [winter_scene_contract.dart](../lib/features/media/application/winter_scene_contract.dart) is the reference implementation used by the runtime painter, clock and preview exporter. Definitions are compiled into the offline application, not downloaded executable content. No database migration or event-snapshot rewrite is required.

| Field | v1 rule |
| --- | --- |
| Identity | `ruffle.<family>.v1.<preset>`; a key always identifies the same authored content. Never rename/reinterpret an existing snapshotted key. Incompatible art, seed algorithm, rig or geometry changes need a new key/version. |
| Source | Nonempty source revision and repository provenance reference; release manifest records source hashes and review decision. |
| Rig | Rig version 1; one host/skin per scene. 01 ink/wash, 02 pen/ink, 04 pencil/wash; 03 remains static concept backup, not an animated skin. |
| Palette | Named ARGB32 entries. Winter freezes `sky`, `ink`, `snow`, `wash`, `light`, `accent`; overlays declare the names they consume. No baked event/winner text. |
| Visual seeds | Separate weather, host and overlay inputs, independent of raffle selection/state. Weather/host retain accepted seeds 314/271/161; equal numeric seeds do not mean a shared RNG object. Overlay seed is `preset.seed XOR 0x5246`. No mutable global RNG or frame history. |
| Geometry | Positive artwork size, cover camera, named normalized anchors with explicit coordinate space, viewport quiet regions. Cover fills the viewport without bars. |
| Timelines | Ambient 20–60 s repeated, intro 6–10 s skippable, celebration 2–4 s, poster 0 s. Ordered, non-overlapping finite cues inside each duration. Gaps are neutral idle; ambient wraps, finite clips clamp to their endpoint. |
| Renderers | Flutter scenery/rig/accessible UI; at most one Android Compose effect view; Flutter effect fallback on iOS/other platforms/native failure; poster for reduced motion. 30 effect steps/s maximum, independent of display/UI refresh. |
| Resource limits | One shared base+overlay limit of 160 particles; 5 MiB compressed artwork per composed procedural pack. Existing selected-skin decoded cache stays below 4 MiB (21 textures). Optional MP4 bytes must be accounted separately. |

Call `ScenePreset.validate()` before catalogue registration/export. Reject unsupported versions and malformed definitions; keep existing assigned media or the bundled still when a candidate is rejected. Call `SceneOverlay.incompatibilities(base, viewport: size)` for **each** supported viewport before approving a composition. Empty errors are structural compatibility, not art approval. These definitions deliberately do not load arbitrary manifests into the runtime.

Future families own their directories and provenance; the shared-contract owner coordinates schema/catalogue edits. The six family scopes and individual sub-themes/montages remain #47–#52. Christmas/location combinations remain #53; this issue adds no Christmas artwork and generates no Cartesian product.

## Original art and shared host

Use the approved original ink/pencil contours, restrained coloured washes, paper-like treatment and articulated cut-out host. Cache source geometry/textures; move articulated parts rather than replacing artwork every frame. Keep contour motion gentle and slow; avoid flashing and rapid jitter in ambient playback. The named television opening supplies broad multiplane/cut-out vocabulary only. Do not copy its shots, graphics, logo, characters, soundtrack or source footage.

Black tuxedo, black bow tie, pocket square, dress shoes, swept grey hair and glasses remain the approved linking character. [Rig source/review](../Research/Art/M8/Host/Rig-review-v1/README.md) supplies front/three-quarter/profile/back, neutral/smile/speaking, idle/walk/wave/handshake/gift/door and vehicle poses. Front and three-quarter share substantial geometry, as disclosed and approved. Host joint angles are radians; part dimensions/pivots are local authored units, down-pointing limbs at rest; `paintHost` scales by the viewport's shorter dimension / 1050. Do not duplicate or rescale the host to make room for an overlay. Original portraits remain private.

All four content roles reuse the same rig, palette and source geometry. A scene may add appropriate guests, animals, buildings and transport through its own storyboard/provenance, without changing the host identity. A handshake needs a partner; door/vehicle actions need contextual anchors and artwork. Gift offering may be a solo presentation to the audience. Moving a prop or changing lighting must not obscure the host or important landmark.

## Coordinates and reservations

Winter artwork is 1920 × 1080 with centred cover camera `(0.5, 0.5)`. Artwork points are normalized before cover projection; they can be cropped. Responsive host/ground/sky anchors use normalized **viewport** coordinates:

| Anchor / region | Definition |
| --- | --- |
| Host root | `(0.82, 0.78)` viewport; local pose offset/bob applied afterwards |
| Ground | `(0.82, 0.86)` viewport; guide for contextual props, not a second camera |
| Sky | `(0.5, 0.2)` viewport |
| Cabin door threshold | `(722.5/1920, 815/1080)` artwork; visible at the reference portrait ratio, but can disappear in narrow portrait/split windows |
| Vehicle / partner | Absent in winter. An overlay cannot request these actions until the scene supplies them. |
| Central low-detail reservation | viewport rectangle `(0.04, 0.06)–(0.70, 0.58)` |
| Bottom controls reservation | viewport rectangle `(0.02, 0.87)–(0.98, 1.0)` |

The approved winter intro is a responsive foreground arrival vignette using the exit-door pose; it is **not** a physically aligned walk from the cabin. Preserve that approved staging. A new overlay requiring a literal cabin doorway must pass anchor visibility for portrait/split screen, or author a responsive alternative. Do not infer a vehicle/partner anchor from a pose name.

Quiet rectangles reserve low-detail composition space; they do not hard-code accessible widget bounds or guarantee contrast. Overlay `occupiedRegions` describe detailed/opaque props and must avoid those rectangles. Low-opacity atmospheric particles may cross them within the shared budget; inspect actual text legibility. Flutter owns contrast treatment and actual home cards, wheel, counter, winner and safe-area controls, including scrolling at 200% text. Backgrounds may extend under system insets; controls respect OS insets. Validate landscape, portrait and split screen with the actual UI under #55.

## Winter timing and state

| Role | Accepted story |
| --- | --- |
| Intro | Six seconds, foreground arrival; Skip immediately settles to ambient. Never delays Start/Spin or recovery. |
| Ambient | 60 seconds, idle except wave at `[12,18)`; gift for even host seed / wave for odd seed at `[36,44)`. Idle has a four-second periodic bob. Snow positions are analytical functions of bounded time; repeat indefinitely without stored frames. |
| Celebration | Three seconds of gift/light motif, requested after successful committed-result acknowledgement. No ticket text in scene art. |
| Poster | Neutral visible host, accepted scenery and snow sampled at time zero; no intro, particles advancing or celebration. |

Precedence is poster/static → celebration → intro → ambient. Pause/reveal, inactive/background/lock, hidden route/disabled tickers stop the clock and native animation; foreground resume continues active scene time, without catching up hidden wall-clock time. Skip cancels only the intro. A celebration request skips intro and starts the bounded three-second motif; it cannot select/commit/acknowledge a raffle result. Stop/disposal releases timers, composition/channel and owned textures. The caller retains existing durable result and recovery logic.

Hold scene/preset/overlay changes during winner reveal; apply a pending visual change at a safe ambient boundary after reveal. Current winter has fixed presets; automatic transitions and overlay playback are not newly implemented here. Overlays supply props/effects and host activity requirements to the single base host, never a second rig or an independent raffle command.

Native failure leaves Flutter scenery/host visible and switches snow to Flutter. Texture preparation failure uses the existing vector/static host fallback. Reduced motion uses a procedural poster. Existing imported encrypted playback remains unchanged; decoder failure keeps the existing bundled still and committed winner. Audio is optional, separately original/licensed, defaults to existing app behavior and always follows the sound setting. This contract adds no audio/video assets.

## Native boundary v1

Retain the accepted `ruffle/winter` Android view and `ruffle/winter/<id>` control channel. Creation contains a bounded list `snow: [[x,y,radius,turns], ...]`, generated once in Dart: normalized positions, radius 1–3 logical pixels, integer turns 2–4. Native radius multiplies by pixel ratio. `running(bool)` is sent only at lifecycle/control changes, with the existing two-second failure timeout. No channel call sends per-frame artwork, ticket data, guest data or draw RNG.

Flutter and Compose use the same seeded particle array and 60-second position formula but maintain separate paused clocks. Exact frame/phase lock on creation or native failure is not promised; the accepted effect is gentle ambient snow. Story/host/camera timing remains Flutter-owned. A future precisely synchronized effect needs a separately versioned protocol and parity evidence. Dispose handlers/composition with the view; preserve standard platform-view composition and the documented pinned Compose refresh workaround. No native dependency or SDK upgrade is part of #46.

## Overlay approval procedure

1. Declare stable v1 overlay key, rig version, accepted lighting, required palette names and contextual anchors, intended host actions, detailed occupied rectangles, additional particles and artwork bytes.
2. Reject invalid base metadata, unsupported rig, missing palette/anchor, cropped required anchor, lighting mismatch, prohibited snow, quiet-region overlap or combined budget overflow. Always check the base host's visibility, including for effect-only overlays that request no contextual activity. A base at 120 snow particles leaves at most 40 for its overlay, not another 160.
3. Use the existing base rig once. Plan interactions explicitly; a matching anchor alone does not supply a door/car/person asset or a coherent animation.
4. Review contact sheets, motion seam and live UI; record owner art approval and provenance per final pack. Validate lifecycle/native fallback and performance for the finished composition under #54/#55; retain physical iPad #56 separately.

## Preview tooling and provenance

Run the documented local Flutter SDK with locked dependencies, then:

```powershell
flutter test --no-pub test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf' # optional local label font
flutter test --no-pub tool/scene_contract_preview_test.dart
```

The exporter writes nine contact sheets and `manifest.json` to ignored `build/m8-contract-preview/`: three accepted presets × landscape/portrait/split viewport. Rows show ambient/intro/celebration/poster; columns sample each timeline, including finite endpoints. Gold outlines show quiet regions and the responsive host anchor. These are annotated review exports, not app UI, new artwork or device screenshots. Host staging and celebration strokes share the runtime frame painter. Use the existing rig motion exporter for animated action review.

All images come from the approved original procedural winter/rig source. No remote downloads, reference photographs, music or additional runtime fonts are used. Optional review-label font stays local; font data is not copied into the app. Manifest records source revision, palette, seeds, role durations, byte accounting and validation status; review copies are outside `pubspec.yaml` assets. Byte-identical PNGs require the same Flutter renderer and local font; semantic geometry/timing remains deterministic without a font.

Added bundled media cost: **0 bytes**; no asset catalogue/lockfile/native dependency change. Compiled Dart code has a binary-size cost measured separately from media bytes; do not describe source-file size as APK size. The prior winter whole-batch release cost remains in [delivery acceptance](m8-delivery-acceptance.md). Final library/APK byte ceiling and optional MP4 budgets remain #54/#55.

## Validation boundary

Contract tests reject malformed versions/metadata, bad durations/cues, unsupported overlay context, lighting/palette/region/budget mismatches and cropped action anchors. Dense samples compare all 1,800 ambient steps per accepted seed with the approved story and check eight-hour repetition. Clock/lifecycle, reduced motion, cover projection, host bounds, texture disposal and existing presentation/media regressions cover the affected shared code. No new native rendering workload, device installation or M6 app-data operation is required by this contract extraction.

The accepted #44/#45 Galaxy measurements remain historical evidence for that source revision; they are not rerun or relabelled as measurements of this branch. Full finished-pack sustained profiling/normal-binding three-renderer testing remains #55, physical iPad remains #56, and future art approval is per pack. This document and shared contract do not close parent #43 or claim milestone M8/M6 completion.

## Completed local checks — 16 December 2026

- Locked dependency resolution passed without changes to `pubspec.lock`.
- Whole-workspace `flutter analyze --no-pub` passed (151.8 s); a focused follow-up over all changed Dart files passed (3.2 s). The first invocation stalled and was restarted; neither timeout nor an interrupted check is counted as a pass.
- All **21** relevant tests passed in the final combined run: scene contract, winter theme/clock/rig, M5 presentation, presentation screen/lifecycle, media defaults and playlist. The initial malformed constructor was corrected; a crop fixture initially assumed the door disappeared at standard portrait ratio, then was corrected to test a genuinely narrow 320 × 1280 viewport. The full affected set was rerun successfully after correction.
- Preview exporter passed and generated nine annotated sheets plus metadata. Landscape/portrait sheets were visually inspected for staging, visible host, greeting/gift variation and stable poster; [review artifacts/provenance](../Research/Art/M8/Scene-contract-v1/README.md).
- Dart format check passed for all nine changed/new Dart files; `git diff --check` passed.
- No native source/dependency change, Android build, tablet installation, fresh sustained trial or iOS device test was performed for this contract extraction. Those are not inferred from prior winter measurements.

## PR #59 review and final validation — 16 December 2026

The review reproduced a compatibility defect: an overlay requesting only ground/gift context could pass while an artwork-space base host was cropped from the viewport. The failing regression now passes because host visibility is mandatory whenever viewport compatibility is checked. Frozen preset skin/lighting identities use explicit mappings, and finite role poses now consume their shared timeline definitions instead of duplicating the action selection in the painter helper.

Final whole-workspace Flutter analysis passed. All **24** affected contract/winter/rig/lifecycle/presentation/media tests passed, including dense finite-role endpoint/precedence checks and the cropped-host regression. The preview exporter passed; all nine PNGs are byte-identical to the previously reviewed sheets and the generated metadata is unchanged. Canonical Git-blob source hashes were refreshed in the provenance inventory. Formatting and whitespace checks passed. No blocking review findings remain in this scoped change. No GitHub CI checks are configured for this PR; local validation is recorded above. M6 and the separate #54/#55/#56 gates remain unchanged.
