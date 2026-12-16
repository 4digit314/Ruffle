# France content v1 — owner artwork review

16 December 2026. **RUFFLE-ME-M8-09 / #51, RUFLE-M8, separate from M6.** Isolated `codex/m8-france-content` worktree based on merged PR #63 (`fb978c5326d1f123f81d3418975a5d48bf2e985f`). Uses finalized shared contract #46 and unchanged approved host #45/#58. **Owner approved the revised French artwork and all four lighting options on 16 December 2026 and explicitly authorised commit, push and a PR for #51.** Production catalogue registration remains #54.

## Detail and lighting revision

Owner requested clearer, more elaborate landmarks and different times of day. Eiffel now has clipped open lattice panels, rear-leg depth, curved arch, lift truss, observation room, deck railings and footings. Louvre has articulated palace bays, pilasters, pediments, arcades, cornices, dormers, roof courses, chimneys, clock pavilion, diamond glass grid, reflections, companion pyramids and a paved/pool courtyard. Arc, chateau, houses, lavender and vines also have more detail. Portrait framing keeps the entire Louvre within the viewport.

Four **fixed** art treatments: daylight, sunset, early evening and late evening. They change sky, sun/moon/stars, ground/material colour, warm windows, street lamps, pools and festival lights. There is no rapid day/night cycle or flashing. The live review tool includes a lighting selector. The Eiffel Tower itself remains unlit; surrounding city/lamps provide the evening atmosphere.

| Composition | Four lighting options | Portrait lighting options |
| --- | --- | --- |
| Eiffel Tower | [Compare](lighting-eiffel-640x400.png) | [Compare](lighting-eiffel-400x640.png) |
| Louvre courtyard | [Compare](lighting-louvre-640x400.png) | [Compare](lighting-louvre-400x640.png) |
| Arc de Triomphe | [Compare](lighting-arc-640x400.png) | — |
| Loire chateau | [Compare](lighting-loire-640x400.png) | — |
| Provence market / lavender | [Compare](lighting-provence-640x400.png) | — |
| Loire harvest | [Compare](lighting-harvest-640x400.png) | — |
| Provencal gathering | [Compare](lighting-festival-640x400.png) | — |
| Travel montage | [Compare](lighting-montage-640x400.png) | — |

Full landmark posters: [Eiffel sunset](poster-eiffel-sunset-1280x800.png), [Eiffel earlyEvening](poster-eiffel-earlyEvening-1280x800.png), [Eiffel lateEvening](poster-eiffel-lateEvening-1280x800.png), [Louvre sunset](poster-louvre-sunset-1280x800.png), [Louvre earlyEvening](poster-louvre-earlyEvening-1280x800.png), [Louvre lateEvening](poster-louvre-lateEvening-1280x800.png). Corresponding `800x1280` portrait files are included.

| Set | Landscape poster | Portrait poster | Ambient / intro / celebration / poster sheets |
| --- | --- | --- | --- |
| Eiffel Tower | [Landscape](poster-eiffel-1280x800.png) | [Portrait](poster-eiffel-800x1280.png) | [Landscape](eiffel-640x400.png), [portrait](eiffel-400x640.png), [split](eiffel-320x400.png) |
| Louvre courtyard | [Landscape](poster-louvre-1280x800.png) | [Portrait](poster-louvre-800x1280.png) | [Landscape](louvre-640x400.png), [portrait](louvre-400x640.png), [split](louvre-320x400.png) |
| Arc de Triomphe | [Landscape](poster-arc-1280x800.png) | [Portrait](poster-arc-800x1280.png) | [Landscape](arc-640x400.png), [portrait](arc-400x640.png), [split](arc-320x400.png) |
| Loire chateau arrival | [Landscape](poster-loire-1280x800.png) | [Portrait](poster-loire-800x1280.png) | [Landscape](loire-640x400.png), [portrait](loire-400x640.png), [split](loire-320x400.png) |
| Provence market / lavender | [Landscape](poster-provence-1280x800.png) | [Portrait](poster-provence-800x1280.png) | [Landscape](provence-640x400.png), [portrait](provence-400x640.png), [split](provence-320x400.png) |
| Loire vineyard / harvest | [Landscape](poster-harvest-1280x800.png) | [Portrait](poster-harvest-800x1280.png) | [Landscape](harvest-640x400.png), [portrait](harvest-400x640.png), [split](harvest-320x400.png) |
| Provencal music / food table | [Landscape](poster-festival-1280x800.png) | [Portrait](poster-festival-800x1280.png) | [Landscape](festival-640x400.png), [portrait](festival-400x640.png), [split](festival-320x400.png) |
| French travel postcards | [Landscape](poster-montage-1280x800.png) | [Portrait](poster-montage-800x1280.png) | [Landscape](montage-640x400.png), [portrait](montage-400x640.png), [split](montage-320x400.png) |

[French montage motion](french-montage-review.gif), [chateau arrival / musicians / gift basket](chateau-arrival-review.gif) and [Loire harvest cart](loire-harvest-review.gif) use sunset, early evening and sunset respectively, and each sample a complete **60-second cycle at 2 fps, true elapsed speed**. Runtime uses the shared 30-step clock. [Live review and reproduction](../../../../docs/m8-france-content.md).

Sheet rows are ambient, six-second intro, three-second celebration and stable poster. Gold rectangles show advisory quiet regions and are absent from runtime. Montage ambient samples visit all seven postcards. Celebration sheets preserve an ambient world start of 30 seconds; scenery does not restart when celebration begins.

The host enters the chateau forecourt on foot at 4–12 seconds, greets the courtyard musicians at 12–16, offers a basket at 16–24 and waves again at 36–42. The invented modern violin/guitar duo makes no claim to a regional folk tradition. The basket follows the approved rig's gift-hand joint; the scene suppresses only its optional box. Shared rig joints and skin stay unchanged. No literal doorway/vehicle arrival is claimed.

Provence has a separate galoubet/tambourin player in modern clothing, a food table and market/lavender scene. The Loire harvest has grape pickers and an unbranded cart; no wine/drinking is required. Eiffel uses original unlit ironwork in all four environments, Louvre uses original compressed courtyard/pyramid geometry, Arc reliefs are abstract, and the Loire chateau is invented representative architecture. No photographs, meshes, songs, lyrics or audio were copied. [Provenance and references](provenance.json).

Three runtime source files: **59,400 normalized UTF-8 bytes / 15,181 gzip bytes**. New bundled media: **0 bytes**. Review-only 62 PNGs and three GIFs: **10,441,710 bytes**. Nine pictures: approximately **206,104–235,016 command bytes** across all four lighting options on the Flutter test renderer. Approved host cache: **21 textures / 3,053,304 decoded bytes**. Figures exclude process/GPU/compositor costs; source gzip does not measure compiled APK cost.

[Manifest](manifest.json) records role timings, seeds, real context anchors, cache observations and validation. Flutter analysis, all 80 relevant tests and the exporter passed. Packaging/UI integration remains #54, Galaxy/native profiling #55 and physical iPad #56. No device build/install or M6 app/data operations occurred.

The [approved content plan](../../../Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires: “Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests.” Owner approval covers all seven individual scenes, the montage, musicians, basket, original landmark interpretations and all four lighting options.
