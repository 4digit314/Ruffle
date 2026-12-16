# M8 London/Britain sub-theme content and travel montage

16 December 2026. [RUFFLE-ME-M8-06 / #48](https://github.com/4digit314/Ruffle/issues/48), **RUFLE-M8, separate from M6**. Branch `codex/m8-britain-content`, isolated worktree based on merged PR #60 (`ddb61def8804217acfd9519d5e0f18bd0fe0e0f0`). Uses finalized shared contract #46 / PR #59 and unchanged owner-approved host #45/#58. [Owner artwork review index](../Research/Art/M8/Britain-v1/README.md).

## Content and storyboard

Every preset uses key prefix `ruffle.britain.v1.` and coordinated 60-second ambient, six-second skippable greeting, three-second gift/gold-stroke celebration and stable procedural poster/reduced-motion fallback.

| Suffix | Original composition and ambient activity |
| --- | --- |
| `westminster` | Elizabeth Tower clock and palace outline, river boat and gentle water/cloud motion. Host greets a guest. |
| `st-pauls` | Dome, drum, portico/columns, twin ogee-capped west towers, forecourt guests and clouds. Host greets a guest. |
| `tower-bridge` | Twin towers, high-level walkway, blue suspension chains and river boat. Host greets a guest. |
| `stately-rail` | Generic English Palladian-style house, trees and connected low entrance wing; distant rail journey and foreground estate car circuit. Host enters car at 6–10 s, stays inside while it drives out and back at 10–14 s, exits 14–18 s; car leaves 18–26 s and returns 54–60 s to meet the next loop’s parked start without a pop. Host enters building 30–34 s, stays inside 34–38 s, exits 38–42 s, greets guests 44–50 s. |
| `edinburgh` | Original compressed castle-complex sketch on rock: palace/hall and curved battery, Scottish flag and piper in invented plaid/kilt; slow hand movement and celebration bunting. |
| `welsh-castle-harp` | Generic original Welsh castle with battlements, daffodil cues, red pennant, bunting and a harp player in contemporary concert clothing; slow hands and triple-row string suggestion. No Scottish pipes/kilt here. |
| `travel-montage` | Six separate ten-second postcards in the order above. Each leaf story runs at 6× speed; one-second eased dissolves at 9–10 s of each postcard. Incoming scene holds time zero during dissolve. One continuous host greets at 8–14 s and 36–42 s, without replaying leaf-specific car/door hiding. Poster recomposes six clipped framed postcards around the single host. |

Non-stately ambient greetings use waves at 8–14 and 36–42 seconds; these do not pretend to be a physical handshake across the space between actors. Foreground celebrations retain current ambient scenery instead of resetting a boat, vehicle or montage postcard. In the stately ambient story the single host intentionally becomes hidden inside the car/building between matched entry/exit cues; finite roles/posters retain its normal visible pose. The approved rig’s exit translation is reflected at the scene level to return from the same nearby car/door without modifying shared host artwork.

## References and provenance

All paths, colours, costumes and vehicles are original procedural Ruffle artwork. Reference pages informed factual context only; no website photos/drawings, traces, TV graphics, stock images, portraits, branding, music or font data are redistributed. Sketches compress landmark proportions and do not claim architectural survey accuracy. The English estate and Welsh castle are generic designs.

- [UK Parliament: towers](https://www.parliament.uk/about/living-heritage/building/palace/architecture/palacestructure/towers-of-parliament/) distinguishes Elizabeth Tower from Big Ben, its bell.
- [St Paul’s map](https://www.stpauls.co.uk/explore-our-map) and [western towers](https://www.stpauls.co.uk/6-western-towers-c-1685-1710) support the dome and ogee/pineapple-finial silhouettes.
- [Tower Bridge engineering](https://www.towerbridge.org.uk/stories/engineering) informs twin towers, high-level walkways and suspension/bascule context; the sketch does not animate a bridge lift.
- [Edinburgh Castle’s Half Moon Battery](https://www.edinburghcastle.scot/see-and-do/highlights/half-moon-battery/) and [Historic Environment Scotland’s castle description](https://portal.historicenvironment.scot/apex/f?p=1505%3A300%3A%3A%3A%3A%3AVIEWTYPE%2CVIEWREF%3Adesignation%2CSM90130) inform the distinct rock/palace/hall/battery complex.
- [VisitScotland: kilts/tartan](https://www.visitscotland.com/things-to-do/culture-history/kilts-tartan) informs Scottish performer cues. The plaid is invented and asserts no clan, regiment or universal everyday dress.
- [Museum Wales: Welsh triple harp](https://museum.wales/collections/online/object/5b3a5f77-19d9-3149-b5e4-53a111de879c/Harp/?field0=string&field1=with_images&value0=cymreigyddion&value1=on) informs the Welsh instrument; contemporary concert clothing avoids inventing a shared British folk costume.

References checked 16 December 2026. [Provenance](../Research/Art/M8/Britain-v1/provenance.json) records exact normalized source and byte-exact PNG/GIF hashes, rights/approval boundaries and costs. Reference URLs are documentation, not runtime network dependencies.

## Contract, player and integration boundary

[britain_theme.dart](../lib/features/media/application/britain_theme.dart) supplies immutable v1 presets, domain-separated visual seeds, shared timelines and responsive viewport geometry. Definitions pass `ScenePreset.validate()`. Common host `(0.80,0.78)`, ground `(0.80,0.86)` and sky `(0.5,0.2)` anchors remain in the viewport. The stately host starts at `(0.83,0.78)` beside its real vehicle `(0.86,0.82)` and doorway `(0.86,0.78)`. Leaf presets declare partner `(0.93,0.78)`; the montage declares only common host/ground/sky anchors. A contextual anchor is a storyboard reference, not a promise of actor presence at every instant. Contextual overlays remain #53 with separate activity/art review.

Quiet regions `(0.40,0.25)–(0.71,0.55)` and `(0.02,0.89)–(0.98,1)` are advisory reservations. Major landmarks sit to the left, host/performer to the right; gentle clouds can cross the quiet sky. Full opaque gradients fill landscape/portrait/split viewports without letterboxing; portrait landmarks fit their allocated width. Actual home/wheel/counter/winner contrast is a production UI integration check under #54/#55, not established by review guides.

[britain_artwork.dart](../lib/features/media/presentation/britain_artwork.dart) caches six scenery pictures plus train/car/boat cut-outs, replacing/disposal of all size-dependent scenery on resize. At most two cached full scenes participate in a dissolve. The static montage directly recomposes six bounded postcards at their own aspect ratio and clips each border. No retained frames, arbitrary downloads or growing size history. Cloud variation uses the independent overlay seed; travel/water/performer motion is analytical and repeats at 60 seconds. There are **zero particles** and snow is disallowed for this family. No runtime audio, MP4 or font was added.

The pack selects the shared allowed Flutter renderer baseline (`nativeEffectLayers: 0`); the overall Flutter/Compose architecture and winter’s Compose snow are unchanged. No native dependency/channel, shared contract, host rig or existing winter/Christmas source was edited.

[britain_scene.dart](../lib/features/media/presentation/britain_scene.dart) uses the accepted bounded 30-step clock. Pause, reveal, background/inactive, disabled tickers and reduced motion stop it. Preset changes requested during reveal wait for a post-reveal wrap in animated mode; static/failure posters apply once reveal ends because they cannot wrap. Host preparation failure stops motion and shows the static/vector fallback. Preparation completion/disposal, listener/observer removal, intro skip and independent celebration/world time follow the accepted player pattern. The isolated [review UI](../tool/britain_review.dart) has no database, draw or acknowledgement authority. No production catalogue registration, assignment/event snapshot changes or M6 app/data operations occur.

## Validation and reproduction

Use the locked Flutter/Dart SDK described in [M1 setup](m1-toolchain-baseline.md):

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub test/britain_theme_test.dart test/christmas_theme_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf' # optional local label font
flutter test --no-pub tool/britain_preview_test.dart
```

Locked dependency restoration passed with no dependency/lockfile changes. Final Flutter analysis passed. All **39** relevant tests passed: **12 Britain tests**, plus 27 Christmas/shared-contract/winter/clock/rig regressions. Coverage includes seven definitions and actual contextual anchors, unchanged existing catalogue, all six postcard stages/dissolves and deterministic eight-hour repetition, an actual rendered car-loop seam regression, car/door hiding and same-side exit translation, bounded caches across frame/resize/disposal, pending host conversion disposal, pause/reveal/background/ticker/reduced motion, preparation failure, intro skip, ambient continuity during celebration, animated deferred preset switches, static queued-switch regression and 320 × 480 review UI at 200% text.

The final preview exporter passed, checking opaque first/last image-edge pixels and disposal, producing **21 contact sheets, 14 landscape/portrait posters and 240 motion frames** under ignored `build/m8-britain-preview/`. Two 120-frame sequences (`montage-frames/000.png` … `119.png`, `stately-frames/000.png` … `119.png`) encode at two frames/s for true 60-second low-frame-rate review GIFs. The reviewed copies are in [Britain-v1](../Research/Art/M8/Britain-v1/README.md). Local Segoe UI labels do not redistribute font data. Byte-identical labelled exports depend on the local renderer/font.

Visual review inspected all six landscape landmark compositions, portrait stately house/St Paul’s, the montage poster and stately role/entry-exit frames. It corrected portrait landmark cropping, guest clothing gaps, montage postcard aspect/clipping, west-tower/Edinburgh silhouettes and paired car/door translation. These are authoring previews, not Galaxy/iPad screenshots. For live review, run `flutter run -t tool/britain_review.dart` on an isolated development target. **Do not install over the retained M6 app**; physical-device review must use an isolated application ID and preserve retained app data/settings. No device build/install was performed here.

## Cost and remaining gates

The three runtime sources total **39,907 normalized UTF-8 bytes / 10,790 gzip bytes**, compressed together in theme/artwork/player order. Added bundled media is **0 bytes**; 35 review PNGs and two GIFs total **3,799,194 bytes**, outside runtime assets. Source gzip does not measure compiled Dart/APK cost. On this Flutter test renderer, nine cached pictures use approximately **95,232 command bytes**, and 21 unchanged host textures use **3,053,304 decoded bytes**. These owned-resource observations exclude process/GPU/compositor costs and are not frame pacing, memory-growth or thermal evidence.

Production catalogue/offline packaging and compiled package delta remain #54; real foreground-control contrast, Galaxy/native compatibility and sustained normal-binding performance remain #54/#55; physical iPad remains #56. No fresh APK build, install, sustained Galaxy trial or physical iOS result is claimed. M6 worktree, app, data and acceptance are untouched.

## Owner artwork review boundary

The [approved content plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires **“Commit only original approved artwork/code”** and per-pack artwork review. On 16 December 2026 the owner explicitly approved the London/Britain artwork and authorised commit, push and a PR for #48. This per-pack approval covers Westminster/Elizabeth Tower, St Paul’s, Tower Bridge, the English stately-house/rail/car story, Edinburgh/Scottish celebration, the Welsh castle/harp celebration and the British travel montage review set. The owner subsequently instructed review, fixes, merge of PR #61 and closure of #48. This finalizes the approved content-authoring batch; production catalogue publication and UI/device validation remain #54/#55/#56. The project GraphQL API was rate-limited during authoring; issue progress was recorded separately through REST.


## PR #61 review and scoped acceptance

The 16 December review found that the stately-house car left and then reappeared abruptly at the 60-second ambient wrap. The rendered regression failed before the fix with 1,303 changed foreground pixels. The car now returns smoothly from offscreen at 54–60 seconds and meets its parked start with zero speed. The test passes after the fix; all 39 relevant tests, Flutter analysis and the preview exporter passed. Format/whitespace and all source/export provenance hashes were checked. No CI checks are configured for this PR.

All 14 owner-approved posters remain byte-identical. Artwork geometry, shared contract, host rig and existing Christmas/winter sources are unchanged. Motion GIFs and affected role sheets were regenerated from the runtime painter, with refreshed hashes and costs; the original authoring base remains recorded.

Owner instruction: “Review PR #61, fix any issues, then merge it and close #48. Keep this separate from M6.” Acceptance closes the Christmas-independent Britain content-authoring scope without asserting a fresh Android build/install, compiled package delta, sustained device trial, production foreground contrast or physical iOS result. Those integration/release gates remain #54/#55/#56. M6 worktree, app, data and acceptance are untouched.
