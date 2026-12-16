# M8 Tallinn/Estonia content and travel montage

16 December 2026. [RUFFLE-ME-M8-07 / #49](https://github.com/4digit314/Ruffle/issues/49), **RUFLE-M8, separate from M6**. Branch `codex/m8-estonia-content`, isolated worktree based on merged PR #61 (`2bfd817cdb546c15e30027e4d93724c841fcfb59`). Uses finalized shared contract #46 / PR #59 and unchanged owner-approved host #45/#58. [Owner artwork review index](../Research/Art/M8/Estonia-v1/README.md). **The owner approved this Tallinn/Estonian artwork on 16 December 2026 and explicitly authorised commit, push and a PR for #49.**

## Content and storyboard

Every preset uses `ruffle.estonia.v1.` with a 60-second ambient cycle, six-second skippable greeting, three-second gift/gold-stroke celebration and stable poster/reduced-motion fallback.

| Suffix | Original composition and ambient activity |
| --- | --- |
| `old-town-square` | Original Gothic Town Hall/arcade and gabled neighbour around Raekoja plats; paving and clouds. Host walks out and back 4–12 seconds, delivers a gift gesture 16–24 and greets 36–42. |
| `niguliste` | Church roof, Gothic windows, green tower cap and slender spire. Host greets a guest and gives a gift. |
| `tv-tower` | Concrete shaft, flared observation disk, antenna, paired portholes and pines. Host greets and gives a gift. |
| `saaremaa-coast` | Original representative post windmill, hut, island coast, pier and ferry; rotating sails and gentle water. Host boards 8–12, stays hidden during a ferry crossing out and back 12–24, exits on the same side 24–28 and greets 36–42. Ferry departs 32–42, stays offscreen 42–52 and returns smoothly 52–60. Not a geographically literal Angla harbour view. |
| `kihnu-community` | Separate coastal village and shore craft group, loom, fine vertical red skirt stripes and light embroidered-blouse cues. Gentle handwork; no Seto choir choreography or borrowed music. |
| `seto-celebration` | Separate inland timber farm and adult celebration choir; dark overdress, white apron, red/white blouse, simplified conical silver brooch and coin chains. Silent schematic leader then responding group over 12 seconds; no copied leelo melody or words. |
| `song-dance` | Song arch/communal choir atmosphere in one framed vignette and circling dancers in a separate stadium vignette. Contemporary clothing avoids inventing one universal national costume. |
| `travel-montage` | Seven separate postcards in order above: start times 0, 9, 18, 27, 36, 44, 52 seconds; first four last nine seconds, last three eight. Final second of each is an eased dissolve, incoming scene held at zero. Each leaf ambient story spans its own 60-second loop. Single continuous host waves 2–6 and 40–46, gives gifts 20–26 and 52–58; it does not inherit leaf boarding/hiding. Static poster recomposes seven clipped framed cards around one host. |

Non-Old-Town/non-Saaremaa leaves wave 8–14 seconds and give a gift 36–44. Gift gestures and greetings reuse approved rig actions; no physical handshake across separated actors is implied. The host remains visible in intros, celebrations and posters. Saaremaa's exit uses scene translation to reflect the approved rig's exit path without editing the shared rig. Celebration time drives only its host/effect cue; ambient scenery and montage time continue independently.

## Reference and rights boundaries

All paths, colours, costumes and transport are original procedural Ruffle artwork. Reference pages inform factual context; no downloaded photos, traces, TV graphics, stock images, portraits, branding, recorded music, lyrics or font data are redistributed. Sketches compress proportions rather than claim architectural survey accuracy. Regional dress is an invented simplified festive illustration, not an ethnographic replica or a universal/status-coded costume. No runtime audio was added; sound settings and future licensed music remain separate integration work.

- [Gothic Town Hall / Old Town context; original compressed square sketch.](https://visitestonia.com/en/where-to-go/tallinns-unesco-heritage-a-guided-walk-through-old-town)
- [Niguliste church/tower context; original simplified silhouette.](https://nigulistemuuseum.ekm.ee/en/syndmus/permanent-display-of-church-bells-in-the-tower-of-the-niguliste-church/)
- [TV Tower observation deck, shaft and porthole context; original geometry.](https://teletorn.ee/en/acessibility/)
- [Saaremaa post-windmill context. Generic island coast/mill/ferry collage, not literal Angla harbour geography.](https://visitestonia.com/en/angla-windmill-mount)
- [Distinct Kihnu community crafts, striped wool clothing and coastal setting; original simplified motifs.](https://ich.unesco.org/en/RL/kihnu-cultural-space-00042)
- [Regional costume reference, including Kihnu vertical striped skirt and embroidered blouse. Invented stripes, no status-coded authenticity claim.](https://estinst.ee/wp-content/uploads/2017/03/482_rahvariided_sisu_ja_kaaned_eng_veebi_Akta2013_STkokku.pdf)
- [Seto leelo lead/response polyphonic tradition; schematic silent lead/chorus gesture, no copied tune or words.](https://ich.unesco.org/en/lists?RL=00173)
- [Separate Seto red/black/white festive dress and silver jewellery context; simplified adult celebration figures, not universal daily dress.](https://www.visitsetomaa.ee/en/setomaa-imago-brochure)
- [Song grounds and Kalev dance stadium are separate venues; separate vignettes avoid merging their physical setting.](https://www.europeana.eu/en/stories/laulupidu-estonias-song-and-dance-celebration)
- [Communal choir celebration atmosphere; no copied music or event branding.](https://www.visittallinn.ee/eng/visitor/see-do/events/events/14249/song-celebration)

References checked 16 December 2026. Kihnu and Seto visual/music/dress context were checked separately. Song-ground and dance-stadium atmosphere remain separate vignettes rather than one invented shared venue. [Provenance](../Research/Art/M8/Estonia-v1/provenance.json) records normalized source and exact export hashes. URLs are documentation, not runtime network dependencies.

## Shared contract and player

[estonia_theme.dart](../lib/features/media/application/estonia_theme.dart) supplies immutable validated v1 presets, domain-separated visual seeds and shared timelines. Snow is disabled and there are zero particles. Common viewport anchors: host `(0.80,0.78)`, ground `(0.80,0.86)`, sky `(0.5,0.2)`. Saaremaa host is `(0.83,0.78)` beside vehicle `(0.86,0.82)`; only that leaf declares a vehicle. No set declares a doorway. Leaf partner `(0.93,0.78)` supports guest/cultural context; montage has only common anchors. Context anchors are storyboard references, not guarantees of actor presence at every instant. Contextual overlays remain #53.

Quiet regions `(0.40,0.25)–(0.71,0.55)` and `(0.02,0.89)–(0.98,1)` are advisory reservations. Landmarks sit left, host/guest right; gentle clouds may cross quiet sky. Opaque gradient/scenery fills landscape, portrait and split viewports without letterboxing; landmarks scale to available width. Actual app wheel/counter/winner text contrast needs production integration checks #54/#55.

[estonia_artwork.dart](../lib/features/media/presentation/estonia_artwork.dart) caches seven size-bound scenery pictures plus ferry/rotor cut-outs: nine pictures total. Resize disposes/replaces all size-bound pictures; no frame history or growing size cache. Dissolves draw at most two cached full scenes. Static montage directly recomposes bounded cards at their own aspect ratio, with per-card clipping. Cloud variation uses independent overlay seeds; ferry, sails, water and dancers use analytical periodic motion. The renderer is the shared allowed Flutter baseline (`nativeEffectLayers: 0`). Overall Flutter/Compose architecture and winter native snow remain unchanged.

[estonia_scene.dart](../lib/features/media/presentation/estonia_scene.dart) uses the accepted bounded 30-step clock. Pause, reveal, inactive/background, disabled tickers and reduced motion stop it. Preset changes during reveal defer until a later wrap in moving mode; static/failure posters apply queued changes once reveal ends. Host preparation failure stops motion and selects a stable vector/static fallback. Observer/listener disposal, pending preparation cleanup, intro skip and independent celebration/world time follow the accepted player pattern. The isolated [review UI](../tool/estonia_review.dart) has no database, draw or acknowledgement authority. No production catalogue registration, event snapshots, assignment changes, device build/install or M6 app/data operations occur.

## Validation and reproduction

Use the locked SDK in [M1 setup](m1-toolchain-baseline.md):

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub test/estonia_theme_test.dart test/britain_theme_test.dart test/christmas_theme_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf' # optional local label font
flutter test --no-pub tool/estonia_preview_test.dart
```

Locked dependency restoration passed; dependencies/lockfile unchanged. Final Flutter analysis passed. **52 relevant tests passed: 13 Estonia plus 39 Britain/Christmas/shared-contract/winter/clock/rig regressions.** After a visual-only shoreline correction the final 13 Estonia tests and exporter passed again. Coverage includes eight definitions, contextual anchors/catalogue isolation, all seven montage stages/dissolves and deterministic eight-hour repetition, boarding hiding/same-side exit, walking return, analytical ferry route and actual rendered ferry-loop seam, bounded cache across montage/resize/disposal, pending host conversion disposal, pause/reveal/background/ticker/reduced motion, preparation failure, intro skip, ambient continuity during celebration, animated/static deferred preset switches and narrow review controls at 200% text.

Exporter passed and produced 24 role sheets, 16 landscape/portrait posters and 240 motion frames under ignored `build/m8-estonia-preview/`. It checks opaque first/last image-edge pixels and releases resources. Each `montage-frames/` and `ferry-frames/` sequence contains 120 PNGs at 2 fps for a true 60-second cycle. Encode using FFmpeg:

```powershell
ffmpeg -framerate 2 -i build/m8-estonia-preview/montage-frames/%03d.png -filter_complex '[0:v]split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a' -loop 0 build/m8-estonia-preview/estonian-montage-review.gif
ffmpeg -framerate 2 -i build/m8-estonia-preview/ferry-frames/%03d.png -filter_complex '[0:v]split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a' -loop 0 build/m8-estonia-preview/saaremaa-ferry-review.gif
```

Visual inspection covered all seven landmark/cultural compositions, portrait Kihnu/TV Tower, montage poster, Saaremaa role sheet and crossing frame; the Kihnu shoreline was corrected so the craft group stands on land. Review exports are not Galaxy/iPad screenshots. Local label font data is not distributed; byte-identical labelled exports depend on local renderer/font. For live review use `flutter run -t tool/estonia_review.dart` on an isolated development target. Preserve the retained M6 app/data; do not install over it.

## Costs and remaining gates

Three runtime source files: **40,923 normalized UTF-8 bytes / 10,482 gzip bytes**. New bundled media: **0 bytes**. Review-only 40 PNGs and two GIFs: **5,016,084 bytes**. Nine pictures: approximately **124,480 command bytes** on the Flutter test renderer. Approved host cache: **21 textures / 3,053,304 decoded bytes**. These exclude process/GPU/compositor costs; source gzip does not measure compiled APK cost. No new APK delta, total library size or sustained runtime/thermal measurement is claimed.

The owner approved the concrete [art review pack](../Research/Art/M8/Estonia-v1/README.md) on 16 December 2026 and authorised commit/push/PR, satisfying the art gate in the [approved plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md). #49 is delivered by PR #62 as the content-authoring batch. Production packaging/UI is #54, Galaxy/native compatibility and sustained profiling #55, physical iPad #56. Existing winter/Christmas/Britain/shared source and M6 remain untouched.


## PR #62 review

Owner requested review, fixes, merge and closure of #49 on 16 December 2026. Review found no blocking runtime defects; the main README now links to this delivery and the approved artwork. Fresh formatting verification and Flutter analysis passed, and all 52 relevant tests passed again. Verified ten normalized source hashes, all 42 byte-exact exports, recorded source/gzip costs and both 120-frame / 60-second GIFs. No runtime/artwork/shared-contract changes were needed; packaging and physical-device gates above remain open.
