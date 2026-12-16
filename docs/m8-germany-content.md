# M8 German content and rail montage

16 December 2026. [RUFFLE-ME-M8-10 / #52](https://github.com/4digit314/Ruffle/issues/52), **RUFLE-M8, separate from M6**. Local branch `codex/m8-germany-content`, isolated worktree based on merged French PR #64 (`3983da1fbc397808dd45a57a546bb88f9b06e321`). Uses finalized shared contract #46 / PR #59 and unchanged owner-approved host #45/#58. [Owner artwork review index](../Research/Art/M8/Germany-v1/README.md). **Owner approved the German artwork and all four lighting options on 16 December 2026 and explicitly authorised commit, push and a PR for #52.**

## Storyboard and drawing review

Seven leaf presets: Berlin/Brandenburg Gate; Munich/Marienplatz; Stuttgart/Schlossplatz; Cologne/cathedral and Rhine; Bonn/cultural promenade; Bamberg/river town hall; Bavarian food-and-beer garden. One rail montage visits those seven postcards in order. All have a 60-second ambient loop, skippable six-second wave intro, three-second gift celebration and stable neutral poster/reduced-motion fallback. No ticket number or winner is baked into the artwork.

The host remains visible once, using the approved ink-wash rig without changing its joints, proportions, face, skin or gift prop. In individual scenes he takes a short out-and-back station greeting walk at 4-12 seconds, waves at 12-16, and offers a gift at 36-44. Montage waves at 2-6 and 40-46, and presents gifts at 20-26 and 52-58. The montage host rides an original unbranded observation carriage's open platform; changing city postcards and turning wheels express the rail journey. There is no fake boarding fade or duplicate host. Gifts are offered toward station guests/audience rather than claimed transferred to a second person's hand.

Montage boundaries are 0, 9, 18, 27, 36, 44, 52 and 60 seconds. Each card's final second dissolves into the next, including wrap. Local world motion scales to the card, and the next card begins at zero. Berlin's individual passing train is suppressed within the montage so one carriage accompanies the host. Individual Berlin has a separate bounded train journey, entirely offscreen at loop wrap. Rhine leaves add a small unbranded boat and bounded ripples; Bamberg has ripples only. A silent accordion player's hands move gently in the garden.

Detailed static drawing follows the recent pack improvements: six-column Berlin gate with rear depth, fluting, entablature and original quadriga silhouette; Munich arcades, articulated Gothic windows, gables/dormers, clock and invented Glockenspiel marks; three-wing Stuttgart palace, mansards, Jubilee Column and fountains; Cologne twin openwork spires, belfry tracery, central pointed window, portals, pinnacles and buttresses. Bamberg adds roof courses/dormers, baroque clock tower, window shutters, original abstract facade painting, projecting half-timber house and river bridge spans.

Bonn is an interpretive Alter Zoll-inspired cultural terrace with chestnuts, masonry, benches, invented pavilion and contemporary violinist. It is not a literal surveyed viewpoint or a claim that the pavilion/Beethoven monument stands there. The garden is explicitly Bavarian: chestnut canopy, pretzels and unbranded amber mugs; modest waistcoat/felt hat belong only to its invented accordion guest. Other guests wear contemporary clothing. No copied costume replica, branded festival, named folk-performance reconstruction or all-Germany dress/music claim is made. Music is visual only: this pack has no audio or drinking animation.

Four pack-local fixed art treatments: daylight, sunset, early evening and late evening. They vary sky/sun/moon/stars, ground/material tint, selected warm panes, street lamps, water reflections and garden bulbs. They do not follow wall time or cycle rapidly. Original ink/coloured-wash geometry supplies every role and lighting variant. Local Segoe UI is used only for review labels; font bytes are not bundled.

## Shared contract and ownership

[germany_theme.dart](../lib/features/media/application/germany_theme.dart) defines eight immutable `ruffle.germany.v1.*` presets, source revision `germany-original-ink-wash-v1`, rig v1, ink-wash skin and seeds 5201-5208. Visual weather, host and overlay seeds remain independent of raffle RNG. Host (.80,.78), ground (.80,.86), sky (.5,.2), partner (.93,.804) are viewport anchors. Berlin/montage have a vehicle datum at the host root; the carriage deck derives its offset in rig-local units, rather than a fixed viewport height, to support the approved feet in every aspect ratio. There is no doorway action or anchor. Quiet regions (.40,.25)-(.71,.55) and (.02,.89)-(.98,1) remain advisory reservations for production control/text validation.

[germany_artwork.dart](../lib/features/media/presentation/germany_artwork.dart) owns seven size/lighting-bound scenery pictures and one train cutout. Resize or lighting changes dispose and replace the seven scenery pictures; repeated frames/montage reuse that bounded cache. Host owns 21 prepared textures. No frame history accumulates, no native effect layer or particles are added, and no new media asset is registered. Carriage wheels, clouds, ripples, boat and musician hands use bounded analytic motion. Shared host, schema, clock and existing pack sources are unchanged.

[germany_scene.dart](../lib/features/media/presentation/germany_scene.dart) uses the accepted bounded 30-step clock. Pause, reveal, inactive/background, disabled tickers and reduced motion freeze it. Reveal queues the latest paired scene/lighting selection until a moving wrap, or applies it immediately after reveal in static/failure mode. Celebration has local time without restarting ambient-world time. Host preparation failure stops motion and shows a stable poster. Pending preparation, resources and listeners are disposed. [Isolated review UI](../tool/germany_review.dart) has preset and lighting selectors, Pause, static and celebration controls, without database/draw authority. Production catalogue publication is #54.

## Context and provenance

References checked 16 December 2026. These supply factual context for original compressed drawings, not downloaded/traced imagery or redistribution licences:

- [www.visitberlin.de](https://www.visitberlin.de/en/brandenburg-gate): Six Doric columns per row and quadriga context; original compressed open-column drawing and invented sculptural marks.
- [www.muenchen.de](https://www.muenchen.de/en/sights/attractions/new-town-hall): Marienplatz Neo-Gothic tower, clock and Glockenspiel context; no copied clock figures or facade sculpture.
- [www.stuttgart.de](https://www.stuttgart.de/tourismus/sehenswuerdigkeiten/schlossplatz): Schlossplatz green space and palace context.
- [presse.stuttgart-tourist.de](https://presse.stuttgart-tourist.de/en/freizeit/stuttgart-instagrammable): New Palace and Jubilee Column identity; original compressed facade, fountain and winged-column motifs.
- [www.cologne-tourism.com](https://www.cologne-tourism.com/arts-culture/sights/detail/cologne-cathedral): Gothic cathedral context; original twin-spire/tracery drawing, no traced stained glass, sculpture or logo.
- [www.bonn.de](https://www.bonn.de/de/bonn-erleben/aktiv-und-unterwegs/parks-und-gaerten/alter-zoll): Rhine terrace, chestnuts and concert setting. Original invented pavilion and contemporary violinist; no claim that this pavilion or Beethoven monument stands at this spot.
- [en.bamberg.info](https://en.bamberg.info/poi/altes_rathaus-4656/): River town hall and painted facades context; original abstract panels instead of copying frescoes.
- [www.munich.travel](https://www.munich.travel/en/topics/convention-bureau/news-highlights-2024/beer-gardens-and-inns-for-companies): Bavarian chestnut-shaded garden and snack setting; waistcoat/felt hat are confined to this invented Bavarian gathering, not all-Germany dress. Silent accordionist is an invented guest, not a reconstruction of a named tradition or performance.

The [provenance manifest](../Research/Art/M8/Germany-v1/provenance.json) records ten normalized UTF-8/LF source hashes, all 109 byte-exact media export hashes, approval status and measured source/cache costs. No private portraits, website imagery, copied sculpture/stained glass/frescoes, train branding or runtime fonts/music are redistributed. Context research is not a legal clearance ruling.

## Validation and reproduction

Use the locked SDK from [M1 setup](m1-toolchain-baseline.md):

```powershell
flutter pub get --offline --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub test/germany_theme_test.dart test/france_theme_test.dart test/christmas_theme_test.dart test/britain_theme_test.dart test/estonia_theme_test.dart test/denmark_theme_test.dart test/christmas_detail_test.dart test/britain_detail_test.dart test/estonia_detail_test.dart test/denmark_detail_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf' # optional local label font
flutter test --no-pub tool/germany_preview_test.dart
```

Locked dependency restoration passed; dependencies/lockfile unchanged. Final Flutter analysis and **108 relevant tests passed: 18 Germany + 90 merged M8 regressions**. German coverage includes all definitions/catalogue isolation, every montage stage/dissolve and eight-hour deterministic repetition, approved host visibility/gift, bounded train route, actual rendered train visibility and loop seam, rendered montage seam, rendered deck support in three aspect ratios, bounded cache replacement/resize/disposal, all lighting variants/opaque edges/deterministic round trips, reveal-safe switching, pending host preparation disposal, pause/reveal/background/ticker/reduced motion, static preparation failure, intro skip, celebration/ambient continuity and narrow controls at 200% text.

The exporter passed: **106 PNGs** (24 role sheets, 64 full-size posters, 16 four-lighting comparisons and two labelled overviews), plus 360 motion frames under ignored `build/m8-germany-preview/`. Role sheets use landscape 640x400, portrait 400x640 and split 320x400. Full posters use 1280x800 and 800x1280 in every lighting. It checks opaque image-edge pixels and releases resources. Each `montage-frames/`, `berlin-frames/`, `cologne-frames/` contains 120 PNGs at 2 fps for 60 seconds. Encoding example, repeated for each sequence:

```powershell
ffmpeg -framerate 2 -i build/m8-germany-preview/montage-frames/%03d.png -filter_complex '[0:v]split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a' -loop 0 build/m8-germany-preview/german-rail-montage-review.gif
```

All three encoded review GIFs verified as 120 frames / 60,000 ms. Visual inspection covered all seven sunset compositions in the overview, Berlin lighting, Cologne tracery and portrait, Bamberg lighting, landscape/portrait montage, the gift-on-platform pose, final dissolve, Berlin train mid-route and Cologne boat. Review caught and corrected a fixed-height train deck mismatch in portrait; final deck follows the rig's local sole position and its regression passes. Final stage also removed a duplicate train within Berlin's montage postcard. These are local renderer previews, not Galaxy/iPad screenshots. Byte-identical labels depend on the local font/renderer.

Live review: `flutter run -t tool/germany_review.dart` on an isolated development target, preserving retained M6 app/data. No such device installation was performed here.

## Cost and approval boundary

Three runtime files: **59,024 normalized UTF-8 bytes / 14,792 gzip bytes**. New bundled media: **0 bytes**. Review-only 106 PNGs and three GIFs: **15,572,551 bytes**. Eight pictures: approximately **162,040-169,952 command bytes** across all lighting options. Host cache: **21 textures / 3,053,304 decoded bytes**. These exclude process/GPU/compositor costs; source gzip does not measure compiled APK size. No fresh APK delta, total library size or sustained runtime/thermal measurement is claimed.

The [approved M8 plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires: “Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests.” The owner approved this concrete German pack and its lighting options on 16 December 2026 and authorised commit/push/PR. Issue #52 stays open, board In review. Production packaging/UI is #54, Galaxy/native compatibility and sustained profiling #55, physical iPad #56. No device build/install, event snapshot, assignment change or M6 app/data operation occurred.


## PR #69 review - 16 December 2026

Review found that every German preset referenced a malformed provenance path. Corrected it to the real German redistribution manifest and added a regression that resolves and parses the manifest for every preset. That regression failed before the correction and now passes.

Fresh Flutter analysis and all 108 relevant tests passed (18 Germany + 90 merged M8 regressions). The exporter passed and reproduced all 106 approved PNGs and all three complete 120-frame / 60-second GIFs byte-for-byte. Source hashes and source/gzip costs were refreshed; exact approved artwork/export hashes and cache costs remain unchanged. No unresolved blocking findings remain. Shared host/schema/clock, other packs and M6 files remain unchanged. Production #54-#56 gates stay separate.
