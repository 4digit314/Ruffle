# M8 Copenhagen/Denmark content and travel montage

16 December 2026. [RUFFLE-ME-M8-08 / #50](https://github.com/4digit314/Ruffle/issues/50), **RUFLE-M8, separate from M6**. Branch `codex/m8-denmark-content`, isolated worktree based on merged PR #62 (`1329a96dc91c644bc79f2499141fa1ed4656d3fb`). Uses finalized shared contract #46 / PR #59 and unchanged owner-approved host #45/#58. [Owner artwork review index](../Research/Art/M8/Denmark-v1/README.md). **The owner approved this Danish artwork on 16 December 2026 and explicitly authorised commit, push and a PR for #50.**

## Content and storyboard

Every preset uses `ruffle.denmark.v1.` with 60-second ambient, six-second skippable greeting, three-second gift/gold-stroke celebration and stable poster/reduced-motion fallback.

| Suffix | Original composition and ambient activity |
| --- | --- |
| `nyhavn-canal` | Coloured narrow gables, moored sailboat, canal water, pier and unbranded canal boat. Boat arrives 0–8 seconds with host hidden inside; host exits on the same side 8–12, greets 18–24, gives a gift 30–36, boards 42–46; boat leaves 46–54 and remains fully offscreen until wrap. |
| `round-tower` | Simplified brick cylinder, window rows, rooftop observatory and adjoining Trinitatis church wing; gentle clouds. Host greets and gives gifts. No copied royal monogram. |
| `amalienborg-arrival` | Compressed courtyard diagram: four palace facades around an octagonal square with original abstract horse/rider on plinth. Host walks out and back 4–12 seconds, greets 16–22 and gives a gift 36–44. Arrival is a foreground vignette, not a literal doorway exit. |
| `coast-lighthouse` | Representative invented Danish coastal lighthouse, cottage, dunes, grass and slow water motion. Does not assert a named Hirtshals replica. Host greets and gives gifts. |
| `town-cycling` | Original town gables, cycle lane and two contemporary cyclists with bounded pedal/spoke animation. Their wraps occur completely outside the clipped viewport. Host greets from the foreground; the approved host is not given a new cycling rig. |
| `midsummer-square` | Original evening community square with gentle Saint Hans bonfire motif, steady light strings, guests and a visual guitarist. Contemporary clothing; no borrowed folk costume or copied tune/lyrics. Host greets and offers gifts. |
| `travel-montage` | Six separate ten-second postcards in order above, with final one-second eased dissolves. Each leaf story runs at six times speed; incoming scene holds time zero during dissolve. One visible host waves 2–6 and 40–46, gives gifts 20–26 and 52–58; it does not inherit Nyhavn hiding/boarding. Poster recomposes six clipped framed cards around one host. |

Round Tower/coast/cycling/midsummer leaves wave 8–14 seconds and give gifts 36–44. Gift presentation uses the approved action; no physical handshake across separated actors is implied. Nyhavn uses scene translation to reflect the approved exit path without changing the shared rig. In intros/celebrations/posters the host is visible; in ambient boat travel it is intentionally hidden aboard. Celebration drives its own finite host/effect cue while ambient scenery/montage time continues independently.

## References and rights

All paths, colours, buildings, vehicles and contemporary clothing are original procedural Ruffle artwork. Reference pages inform factual context; no downloaded photos, traces, TV graphics, stock images, portraits, branding, recorded music, lyrics or font data are redistributed. Sketches compress proportions rather than claim architectural survey accuracy. Amalienborg is explicitly a compressed four-palace courtyard composition, not one invented palace. Lighthouse/community settings are generic. Modern everyday clothing avoids claiming a universal Danish or Nordic costume. The guitarist is a visual community-music cue, not a named folk performance. No audio is included; future licensed music and sound-setting integration remain separate work.

- [Nyhavn coloured houses, historic harbour and canal-tour context. Original compressed gables, moored sailboat and unbranded canal boat.](https://www.visitcopenhagen.com/copenhagen/planning/nyhavn-gdk474735)
- [Round Tower / spiral ramp / rooftop observatory context; original brick-cylinder and adjoining church-wing silhouette, no copied monogram.](https://www.rundetaarn.dk/en/front-page/)
- [Round Tower and Trinitatis Church form a complex. Simplified adjoining wing rather than an invented detached setting.](https://www.rundetaarn.dk/en/event/experience-the-secrets-of-the-trinitatis-complex/)
- [Four palaces around an octagonal courtyard, with equestrian centre. Original compressed courtyard diagram and abstract horse/rider, no traced sculpture or royal insignia.](https://www.kongehuset.dk/en/palaces-and-the-royal-yacht/amalienborg/)
- [Danish coast and lighthouse context only. The artwork is a representative invented coast/lighthouse, not a Hirtshals replica.](https://www.visitdenmark.com/denmark/plan-your-trip/hirtshals-fyr-lighthouse-gdk594892)
- [Everyday cycling culture; original town cyclists and ordinary contemporary clothing, no national folk-costume claim.](https://denmark.dk/people-and-culture/biking)
- [Saint Hans community-bonfire context; original evening gathering and optional visual guitarist. No copied song or lyrics, no claim of mandatory costume.](https://denmark.dk/people-and-culture/danish-traditions)
- [Sankt Hans Aften midsummer gathering context. Gentle bonfire motif; no copied festival imagery or recorded audio.](https://www.visitdenmark.com/denmark/plan-your-trip/sankt-hans-aften-midsummer-celebrations-gdk1100650)

References checked 16 December 2026. [Provenance](../Research/Art/M8/Denmark-v1/provenance.json) records source/export hashes and rights/approval boundaries. URLs are documentation, not runtime network dependencies.

## Contract, player and integration boundary

[denmark_theme.dart](../lib/features/media/application/denmark_theme.dart) supplies immutable validated v1 presets, domain-separated visual seeds and shared timelines. Snow is disabled and there are zero particles. Common viewport anchors: host `(0.80,0.78)`, ground `(0.80,0.86)`, sky `(0.5,0.2)`. Nyhavn host `(0.83,0.78)` sits beside boat `(0.86,0.82)`; only that leaf declares a vehicle. No set declares a doorway. Leaf partner `(0.93,0.78)` supports guest context; montage has only common anchors. Context anchors describe storyboard positions, not guaranteed actor presence at every instant. Contextual overlays remain #53.

Quiet regions `(0.40,0.25)–(0.71,0.55)` and `(0.02,0.89)–(0.98,1)` are advisory reservations. Landmarks sit left, host/guest right; gentle clouds may cross quiet sky. Opaque gradient/scenery fills landscape, portrait and split viewports without letterboxing; landmarks scale to available width. Actual app wheel/counter/winner contrast needs production integration checks #54/#55.

[denmark_artwork.dart](../lib/features/media/presentation/denmark_artwork.dart) caches six size-bound scenery pictures plus boat/bicycle cut-outs: eight pictures total. Resize disposes/replaces size-bound pictures; no frame history or growing size cache. Dissolves draw at most two cached full scenes. Static montage directly recomposes bounded cards at their own aspect ratio, with per-card clipping and clear space above the host. Cloud variation uses independent overlay seeds; boat, water, cyclists and flame use bounded analytical periodic motion. Renderer is the shared allowed Flutter baseline (`nativeEffectLayers: 0`). Overall Flutter/Compose architecture and winter native snow remain unchanged.

[denmark_scene.dart](../lib/features/media/presentation/denmark_scene.dart) uses the accepted bounded 30-step clock. Pause, reveal, inactive/background, disabled tickers and reduced motion stop it. Preset changes during reveal defer until a later wrap in moving mode; static/failure posters apply queued changes once reveal ends. Host preparation failure stops motion and selects a stable vector/static fallback. Observer/listener disposal, pending preparation cleanup, intro skip and independent celebration/world time follow the accepted player pattern. The isolated [review UI](../tool/denmark_review.dart) has no database, draw or acknowledgement authority. No production catalogue registration, event snapshots, assignment changes, device build/install or M6 app/data operations occur.

## Validation and reproduction

Use the locked SDK in [M1 setup](m1-toolchain-baseline.md):

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub test/denmark_theme_test.dart test/estonia_theme_test.dart test/britain_theme_test.dart test/christmas_theme_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf' # optional local label font
flutter test --no-pub tool/denmark_preview_test.dart
```

Locked dependency restoration passed; dependencies/lockfile unchanged. Final Flutter analysis passed. **65 relevant tests passed: 13 Denmark plus 52 Estonia/Britain/Christmas/shared-contract/winter/clock/rig regressions.** After visual composition corrections the final 13 Denmark tests and exporter passed again. Coverage includes seven definitions, contextual anchors/catalogue isolation, all six montage stages/dissolves and deterministic eight-hour repetition, arrival/boarding hiding/same-side exit, walking return, analytical boat/cyclist routes and actual rendered foreground loop seams, bounded cache across montage/resize/disposal, pending host conversion disposal, pause/reveal/background/ticker/reduced motion, preparation failure, intro skip, ambient continuity during celebration, animated/static deferred preset switches and narrow review controls at 200% text.

Exporter passed and produced 21 role sheets, 14 landscape/portrait posters and 360 motion frames under ignored `build/m8-denmark-preview/`. It checks opaque first/last image-edge pixels and releases resources. Each `montage-frames/`, `boat-frames/` and `cycling-frames/` sequence contains 120 PNGs at 2 fps for a true 60-second cycle. Example FFmpeg encoding (repeat for boat/cycling sequences):

```powershell
ffmpeg -framerate 2 -i build/m8-denmark-preview/montage-frames/%03d.png -filter_complex '[0:v]split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a' -loop 0 build/m8-denmark-preview/danish-montage-review.gif
```

Visual inspection covered all six compositions, portrait Round Tower/midsummer, montage poster, cycling role sheet and Nyhavn exit frame. Corrections removed coastal-cottage windows below its base, connected the four palace bases with a courtyard plane, separated guests from the bonfire and cleared the host from montage cards. Review exports are not Galaxy/iPad screenshots. Local label font data is not distributed; byte-identical labelled exports depend on local renderer/font. For live review use `flutter run -t tool/denmark_review.dart` on an isolated development target. Preserve the retained M6 app/data; do not install over it.

## Costs and remaining gates

Three runtime source files: **38,164 normalized UTF-8 bytes / 10,164 gzip bytes**. New bundled media: **0 bytes**. Review-only 35 PNGs and three GIFs: **4,544,861 bytes**. Eight pictures: approximately **96,864 command bytes** on the Flutter test renderer. Approved host cache: **21 textures / 3,053,304 decoded bytes**. Figures exclude process/GPU/compositor costs; source gzip does not measure compiled APK cost. No new APK delta, total library size or sustained runtime/thermal measurement is claimed.

The owner approved the concrete [art review pack](../Research/Art/M8/Denmark-v1/README.md) on 16 December 2026 and authorised commit/push/PR, satisfying the art gate in the [approved plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md). #50 is delivered by PR #63 as the content-authoring batch. Production packaging/UI is #54, Galaxy/native compatibility and sustained profiling #55, physical iPad #56. Existing winter/Christmas/Britain/Estonia/shared source and M6 remain untouched.


## PR #63 review

Owner requested review, fixes, merge and closure of #50 on 16 December 2026. Review found no blocking runtime defects; the main README now links to this delivery and the approved artwork. Fresh formatting verification and Flutter analysis passed, and all 65 relevant tests passed again. Verified ten normalized source hashes, all 38 byte-exact exports, recorded source/gzip costs and three 120-frame / 60-second GIFs. No runtime/artwork/shared-contract changes were needed; packaging and physical-device gates above remain open.
