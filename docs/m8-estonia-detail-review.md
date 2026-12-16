# Estonia: detailed artwork and lighting revision

16 December 2026. Issue #49, RUFLE-M8, separate from M6. **Owner approved revised artwork and lighting on 16 December 2026.**

[Review all individual scenes, montage and lighting variations](../Research/Art/M8/Estonia-v2/README.md). [Approved v1 evidence](../Research/Art/M8/Estonia-v1/README.md) is preserved. The approved [M8 content plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires per-pack review and says “Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests.” The owner approved this revision and instructed board update and continuation. Issue #49 tracks independent delivery of the approved revision.

## Design review and improvements

The approved v1 relied on flat large shapes. This pass preserves its composition, quiet overlay space, cultural context, host and animation, while increasing structural detail and material depth. Town Hall limestone courses, tiled roof and arcades; Niguliste buttresses, tracery and spire ribs; TV Tower glazing and rails; Saaremaa windmill timber, roof hatching and door hardware; Kihnu house masonry and Setomaa farm boards, panes and roof courses; Song Arch support tiers. Kihnu/Seto clothing and separate song/dance grounds retain their approved context.

Every leaf and montage has landscape/portrait default posters, four-lighting comparison sheets and ambient/intro/celebration/poster role sheets including narrow split layouts. Static lighting offers time-of-day variety without accelerating an entire day into the ambient loop. Sky and material colour change independently of the timeline, with selected warm windows and local illumination. Cultural clothing remains as approved in v1; no new generalized national costume claim is introduced.

Render review clipped roof courses to roof polygons and kept house details inside their translated/scaled drawing space. Portrait/montage review retained the original host and scene anchors; decorative marks stay subordinate to silhouette and overlay space.

## Contract and validation

Only this pack's application/artwork/player, review UI, exporter, detail tests and review documents change. The pack-local `EstoniaTimeOfDay` enum adds no shared schema field. Reveal freezes the selection; moving scenes apply queued scene/lighting together on loop wrap, static scenes immediately after reveal. Size/lighting replacement disposes old pictures instead of accumulating caches. Shared scene contract, clock, host motion and host rig remain unchanged.

Three runtime source files: **54,252 normalized UTF-8 bytes / 13,179 gzip bytes**. New bundled media: **0 bytes**. Review exports: **104 PNGs + 2 GIFs / 12,317,105 bytes**. Cache: **9 pictures / approximately 135,680–145,376 command bytes**, plus **21 host textures / 3,053,304 decoded bytes**. Source gzip does not measure compiled APK cost; these figures exclude process/GPU/compositor costs.

Flutter analysis and 67 relevant tests passed, with final pack tests and exporter rerun after final artwork corrections. The new tests render every scene × four moods, check cache limits, opaque edges, brightness ordering, deterministic round trips and reveal deferral. Existing timeline, lifecycle, reduced-motion, resize/disposal, host rig and narrow/200%-text tests remain in the regression set. Motion GIFs sample complete 60-second default-lighting cycles at 2 fps; they do not prove native sustained performance.

Reproduce from this worktree with the locally configured Flutter SDK (`docs/m1-toolchain-baseline.md`):

```powershell
flutter analyze --no-pub
flutter test --no-pub test/christmas_theme_test.dart test/britain_theme_test.dart test/estonia_theme_test.dart test/denmark_theme_test.dart test/estonia_detail_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT='C:/Windows/Fonts/segoeui.ttf'
flutter test --no-pub tool/estonia_detail_preview_test.dart
flutter run -t tool/estonia_review.dart -d windows
```

The exporter writes ignored `build/m8-estonia-detail-preview/`. Full-cycle frame folders can be encoded at input framerate 2 using FFmpeg palette generation/use. Font bytes are never distributed. Provenance records normalized source SHA-256, byte-exact export hashes, costs, rights, reference context and owner approval. New review images remain outside runtime assets. No device build/install or M6 app/data operations occurred. Production catalogue integration #54, Galaxy/native profiling #55 and physical iPad #56 remain outstanding separate gates.
