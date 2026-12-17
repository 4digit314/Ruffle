# Denmark content v1 — owner artwork review

16 December 2026. **RUFFLE-ME-M8-08 / #50, RUFLE-M8, separate from M6.** Isolated `codex/m8-denmark-content` worktree based on merged PR #62 (`1329a96dc91c644bc79f2499141fa1ed4656d3fb`). Uses finalized shared contract #46 and unchanged approved host #45/#58. **The owner approved this Danish artwork on 16 December 2026 and explicitly authorised commit, push and a PR for #50.** Approval covers the six individual sub-themes and Danish travel montage review set. Production catalogue registration remains #54.

| Set | Landscape poster | Portrait poster | Ambient / intro / celebration / poster sheets |
| --- | --- | --- | --- |
| Nyhavn canal | [Landscape](poster-nyhavn-1280x800.png) | [Portrait](poster-nyhavn-800x1280.png) | [Landscape](nyhavn-640x400.png), [portrait](nyhavn-400x640.png), [split](nyhavn-320x400.png) |
| Round Tower | [Landscape](poster-roundTower-1280x800.png) | [Portrait](poster-roundTower-800x1280.png) | [Landscape](roundTower-640x400.png), [portrait](roundTower-400x640.png), [split](roundTower-320x400.png) |
| Amalienborg arrival | [Landscape](poster-amalienborg-1280x800.png) | [Portrait](poster-amalienborg-800x1280.png) | [Landscape](amalienborg-640x400.png), [portrait](amalienborg-400x640.png), [split](amalienborg-320x400.png) |
| Danish coast / lighthouse | [Landscape](poster-coast-1280x800.png) | [Portrait](poster-coast-800x1280.png) | [Landscape](coast-640x400.png), [portrait](coast-400x640.png), [split](coast-320x400.png) |
| Town cycling | [Landscape](poster-cycling-1280x800.png) | [Portrait](poster-cycling-800x1280.png) | [Landscape](cycling-640x400.png), [portrait](cycling-400x640.png), [split](cycling-320x400.png) |
| Midsummer / community square | [Landscape](poster-midsummer-1280x800.png) | [Portrait](poster-midsummer-800x1280.png) | [Landscape](midsummer-640x400.png), [portrait](midsummer-400x640.png), [split](midsummer-320x400.png) |
| Danish travel postcards | [Landscape](poster-montage-1280x800.png) | [Portrait](poster-montage-800x1280.png) | [Landscape](montage-640x400.png), [portrait](montage-400x640.png), [split](montage-320x400.png) |

[Danish montage motion](danish-montage-review.gif), [Nyhavn boat arrival](nyhavn-arrival-review.gif) and [town cycling](town-cycling-review.gif) each sample a complete **60-second cycle at 2 fps, true elapsed speed**. These are review GIFs; runtime uses the shared 30-step clock. The [live review tool and reproduction steps](../../../../docs/m8-denmark-content.md) allow closer review.

Sheet rows are ambient, six-second intro, three-second celebration and stable poster. Gold rectangles show advisory quiet regions and are absent from runtime. Montage ambient samples visit all six postcards. Celebration sheets preserve an ambient world start of 30 seconds; scenery does not restart when celebration begins.

Nyhavn uses original coloured gables, a moored sailing boat and an unbranded canal boat. In its ambient story the host is hidden aboard during arrival 0–8 seconds, exits 8–12, greets 18–24, gives a gift 30–36 and boards 42–46. The boat leaves 46–54 and stays fully offscreen through wrap. Host remains visible in intros/celebrations/posters and throughout the montage; the montage does not inherit leaf-specific boat hiding. Amalienborg uses four compressed palaces around an octagonal courtyard, with original abstract horse/rider. The coast is invented representative Danish scenery, not a named lighthouse replica. Town cyclists are separate original people, leaving the shared host rig unchanged.

Midsummer uses a restrained bonfire, light strings, community guests and an optional visual guitarist. Contemporary clothing fits the activity; no generic Nordic folk costume, copied song, lyrics, event branding or recorded music is included. This is a stylized community square, not a depiction of a named performance. Slow flame motion has no sparks/strobe.

[Manifest](manifest.json) records role timings, seeds, real context anchors, cache observations and validation. [Provenance](provenance.json) records references, source/export hashes, rights and approval boundaries. **21 role sheets, 14 full posters and three GIFs total 4,544,861 bytes**, outside runtime assets. New bundled media: **0 bytes**. Three runtime source files: **38,164 normalized UTF-8 bytes / 10,164 gzip bytes**, not compiled APK cost. Eight pictures use approximately **96,864 command bytes** on the test renderer; 21 approved host textures use **3,053,304 decoded bytes**, excluding process/GPU/compositor costs.

Flutter analysis, all 65 relevant tests and the exporter passed; the 13 Denmark tests and exporter passed again after final composition corrections. Packaging/UI integration remains #54, Galaxy/native profiling #55 and physical iPad #56. No device build/install or M6 app/data operations occurred.

The [approved content plan](../../../Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires per-pack review and “Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests.” Owner approval covers these six individual scenes, montage, references and host/boat/cyclist continuity. PR #63 delivers the authoring batch; the owner subsequently instructed review, fixes, merge and closure of #50. Existing winter/Christmas/Britain/Estonia/shared source and M6 are untouched.
