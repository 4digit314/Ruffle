# M8 French content and travel montage

16 December 2026. [RUFFLE-ME-M8-09 / #51](https://github.com/4digit314/Ruffle/issues/51), **RUFLE-M8, separate from M6**. Branch `codex/m8-france-content`, isolated worktree based on merged PR #63 (`fb978c5326d1f123f81d3418975a5d48bf2e985f`). Uses finalized shared contract #46 / PR #59 and unchanged owner-approved host #45/#58. [Owner artwork review index](../Research/Art/M8/France-v1/README.md). **Owner approved the revised French artwork and all four lighting options on 16 December 2026 and explicitly authorised commit, push and a PR for #51.**

## Storyboard and context

Seven leaf presets: Eiffel Tower; Louvre courtyard; Arc de Triomphe; generic Loire chateau; Provence market/lavender; Loire vineyard/harvest; Provencal music/food table. One montage visits them in that order. All use 60-second ambient, skippable six-second wave intro, three-second basket celebration and stable neutral poster/reduced-motion fallback. The host remains visible across montage transitions.

Montage card boundaries are 0, 9, 18, 27, 36, 44, 52 and 60 seconds. Each card's last second dissolves into the next, including wrap; local world motion is scaled to its card and the next card begins at zero. Montage host waves at 2–6 and 40–46, offers the basket at 20–26 and 52–58. Other leaves wave at 8–14 and offer at 36–44. The chateau instead uses an out-and-back forecourt walk at 4–12, greeting at 12–16, basket at 16–24 and wave at 36–42. Two original contemporary courtyard musicians hold violin/guitar. They are an invented visiting duo, not a Loire folk tradition claim.

The separate Provencal gathering depicts a galoubet/tambourin player and bread/grapes table. It uses contemporary clothing and a silent visual instrument, without costume replicas or a generic all-France music claim. Market lavender sways gently. The harvest cart crosses the foreground with wheel spokes, entirely offscreen at loop wrap; pickers work in generic Loire vines. Food/wine motifs are optional: this pack has bread/grapes, no wine/drinking or runtime audio.

Original detailed Eiffel lattice has no reproduced tower illumination in any lighting option. Louvre palace/pyramid is compressed original geometry, not a downloaded mesh. Arc has an original arch and abstract relief marks, with no traced sculptural groups. Loire architecture is a generic Renaissance-inspired light-stone/slate chateau, not a named estate replica. Context references checked 16 December 2026 (no imagery downloaded or traced):

- [www.toureiffel.paris](https://www.toureiffel.paris/en/business/use-image-of-eiffel-tower): Daytime tower context; original lattice drawing only. No protected illumination sequence, sparkle, downloaded photograph or logo.
- [www.louvre.fr](https://www.louvre.fr/en/explore/the-palace/a-pyramid-for-a-symbol): Cour Napoleon palace/pyramid context; original compressed geometry. No copied architectural mesh, photograph or clearance claim.
- [www.paris.fr](https://www.paris.fr/pages/a-la-decouverte-des-4-arcs-de-triomphe-parisiens-18800): Arc de Triomphe identity; original arch silhouette and abstract relief marks, no traced sculptural groups.
- [www.azay-le-rideau.fr](https://www.azay-le-rideau.fr/decouvrir/l-architecture-du-chateau): Loire Renaissance architecture context. Invented light-stone/slate chateau, not a literal named estate replica.
- [www.aixenprovencetourism.com](https://www.aixenprovencetourism.com/en/aix-en-provence-en/lavender-fields-around-aix-en-provence/): Provence lavender context for original market-side stems.
- [www.dignelesbains-tourisme.com](https://www.dignelesbains-tourisme.com/en/agendas/les-marches/): Provencal produce-market context; invented stall and baskets.
- [www.azay-chinon-valdeloire.com](https://www.azay-chinon-valdeloire.com/experiences/cest-le-temps-des-vendanges/): Loire grape-harvest context; original vineyard, pickers and grape cart, no copied estate or wine branding.
- [www.conservatoire-tpm.fr](https://www.conservatoire-tpm.fr/enseignement/galoubet-tambourin): Provence galoubet and tambourin context. Original silent musician in modern clothing, not a universal French costume/music claim.

These contextual references do not constitute a legal clearance ruling. The [provenance manifest](../Research/Art/M8/France-v1/provenance.json) records originality, approval boundary and exact source/export hashes. Local Segoe UI labels do not distribute font data.

## Revised static drawing and lighting

Owner requested clearer, more elaborate landmarks and different times of day. Eiffel now has clipped open lattice panels, rear-leg depth, curved arch, lift truss, observation room, deck railings and footings. Louvre has articulated palace bays, pilasters, pediments, arcades, cornices, dormers, roof courses, chimneys, clock pavilion, diamond glass grid, reflections, companion pyramids and a paved/pool courtyard. Arc, chateau, houses, lavender and vines also have more detail. Portrait framing keeps the entire Louvre within the viewport.

Four **fixed** art treatments: daylight, sunset, early evening and late evening. They change sky, sun/moon/stars, ground/material colour, warm windows, street lamps, pools and festival lights. There is no rapid day/night cycle or flashing. The live review tool includes a lighting selector. The Eiffel Tower itself remains unlit; surrounding city/lamps provide the evening atmosphere.

## Contract, player and ownership

[france_theme.dart](../lib/features/media/application/france_theme.dart) defines eight immutable versioned `ruffle.france.v1.*` presets, source revision `france-original-ink-wash-v1`, rig v1, ink-wash skin and seeds 5101–5108. Weather, host and overlay seeds are independent of raffle RNG. Host anchor (.80,.78), ground (.80,.86), sky (.5,.2), leaf partner (.93,.78); montage contains only shared anchors. There is no vehicle or doorway anchor. Advisory quiet areas (.40,.25)–(.71,.55) and (.02,.89)–(.98,1) reserve control/text space.

[france_artwork.dart](../lib/features/media/presentation/france_artwork.dart) owns seven size/lighting-bound scenery pictures plus basket/cart cutouts. Resize or lighting changes replace/dispose them; montage reuses the bounded cache. No frame history accumulates. The approved rig cache has 21 textures. `franceRigPose` preserves every joint, root transform, view and expression while disabling only the optional box; a scene basket is placed at the same rig-v1 right-hand joint and counter-rotated to hang level. The shared host/contract sources are unchanged. Clouds, lavender, drumstick and cart use bounded analytic motion. Renderer is the allowed Flutter baseline with no particles or native effect layers.

[france_scene.dart](../lib/features/media/presentation/france_scene.dart) uses the accepted bounded 30-step clock. Pause, reveal, inactive/background, disabled tickers and reduced motion freeze it. Reveal defers moving preset changes until wrap; static/failure mode applies queued changes after reveal ends. Host preparation failure stops motion and shows a stable fallback. Pending preparation and listeners are disposed. Celebration has independent local time while preserving ambient-world time. Lighting is a pack-local `FranceTimeOfDay` selection with no shared-contract/schema change. Like preset changes, it freezes during reveal and then applies at a moving loop boundary or immediately after reveal in static mode. Lighting does not follow wall time or the 60-second world clock. The isolated [review UI](../tool/france_review.dart) has no database/draw authority. Production catalogue registration remains #54.

## Validation and reproduction

Use the locked SDK in [M1 setup](m1-toolchain-baseline.md):

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub test/france_theme_test.dart test/denmark_theme_test.dart test/estonia_theme_test.dart test/britain_theme_test.dart test/christmas_theme_test.dart test/scene_contract_test.dart test/winter_theme_test.dart test/winter_clock_test.dart test/host_rig_test.dart
$env:RUFFLE_REVIEW_FONT = 'C:/Windows/Fonts/segoeui.ttf' # optional local label font
flutter test --no-pub tool/france_preview_test.dart
```

Locked dependency restoration passed; dependencies/lockfile unchanged. Final analysis and **80 relevant tests passed: 15 France plus 65 existing regressions**. France coverage includes definitions/catalogue isolation, all seven montage stages/dissolves and deterministic eight-hour repetition, basket adapter preserving joints, bounded cart route and actual rendered visibility/loop seam, cache resize/disposal and replacement across all lighting options, rendered sky brightness/opaque edges/deterministic round trips, reveal-safe lighting changes, pending host conversion disposal, pause/reveal/background/ticker/reduced motion, preparation failure, intro skip, celebration/ambient continuity, static/animated deferred switching and narrow controls at 200% text. No sustained-device performance claim follows from these local tests.

Exporter passed: 24 role sheets, 16 daylight posters, 12 additional full landmark posters, ten four-lighting comparison sheets and 360 motion frames under ignored `build/m8-france-preview/`. It checks opaque image-edge pixels and releases resources. Motion review lighting is sunset for montage/harvest and early evening for chateau. Each `montage-frames/`, `chateau-frames/`, `harvest-frames/` contains 120 PNGs at 2 fps for 60 seconds. Example encoding, repeated for each sequence:

```powershell
ffmpeg -framerate 2 -i build/m8-france-preview/montage-frames/%03d.png -filter_complex '[0:v]split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a' -loop 0 build/m8-france-preview/french-montage-review.gif
```

Visual checks covered all seven compositions and the four lighting comparisons, portrait Eiffel/Louvre, portrait festival, montage poster, chateau basket attachment and harvest mid-route. Final chateau composition includes the requested courtyard musicians and greeting before the basket offer. Exports are local renderer evidence, not Galaxy/iPad screenshots. Byte-identical labels depend on local font/renderer. Live review: `flutter run -t tool/france_review.dart` on an isolated development target, preserving retained M6 app/data.

## Costs and remaining gates

Three runtime source files: **59,400 normalized UTF-8 bytes / 15,181 gzip bytes**. New bundled media: **0 bytes**. Review-only 62 PNGs and three GIFs: **10,441,710 bytes**. Nine pictures: approximately **206,104–235,016 command bytes** across all four lighting options on the Flutter test renderer. Approved host cache: **21 textures / 3,053,304 decoded bytes**. Figures exclude process/GPU/compositor costs; source gzip does not measure compiled APK cost. No fresh APK delta, total library size or sustained runtime/thermal measurement is claimed.

The [approved plan](../Research/Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires “Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests.” The owner approved this revised French art pack and all four lighting options on 16 December 2026 and authorised commit/push/PR for #51. Production packaging/UI is #54, Galaxy/native compatibility and sustained profiling #55, physical iPad #56. No device build/install, event snapshots, assignment changes or M6 app/data operations occurred. Existing winter/Christmas/Britain/Estonia/Denmark/shared sources remain unchanged.
