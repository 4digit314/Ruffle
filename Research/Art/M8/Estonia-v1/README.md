# Tallinn/Estonia content v1 — owner artwork review

16 December 2026. **RUFFLE-ME-M8-07 / #49, RUFLE-M8, separate from M6.** Isolated `codex/m8-estonia-content` worktree based on merged PR #61 (`2bfd817cdb546c15e30027e4d93724c841fcfb59`). Uses finalized shared contract #46 and unchanged approved host #45/#58. **The owner approved this Tallinn/Estonian artwork on 16 December 2026 and explicitly authorised commit, push and a PR for #49.** Approval covers the seven individual sub-themes and travel montage review set. Production catalogue registration remains #54.

| Set | Landscape poster | Portrait poster | Ambient / intro / celebration / poster sheets |
| --- | --- | --- | --- |
| Tallinn / Raekoja plats | [Landscape](poster-oldTown-1280x800.png) | [Portrait](poster-oldTown-800x1280.png) | [Landscape](oldTown-640x400.png), [portrait](oldTown-400x640.png), [split](oldTown-320x400.png) |
| Niguliste | [Landscape](poster-niguliste-1280x800.png) | [Portrait](poster-niguliste-800x1280.png) | [Landscape](niguliste-640x400.png), [portrait](niguliste-400x640.png), [split](niguliste-320x400.png) |
| Tallinn TV Tower | [Landscape](poster-tvTower-1280x800.png) | [Portrait](poster-tvTower-800x1280.png) | [Landscape](tvTower-640x400.png), [portrait](tvTower-400x640.png), [split](tvTower-320x400.png) |
| Saaremaa / windmill, coast and ferry | [Landscape](poster-saaremaa-1280x800.png) | [Portrait](poster-saaremaa-800x1280.png) | [Landscape](saaremaa-640x400.png), [portrait](saaremaa-400x640.png), [split](saaremaa-320x400.png) |
| Kihnu community | [Landscape](poster-kihnu-1280x800.png) | [Portrait](poster-kihnu-800x1280.png) | [Landscape](kihnu-640x400.png), [portrait](kihnu-400x640.png), [split](kihnu-320x400.png) |
| Setomaa / Seto celebration | [Landscape](poster-setomaa-1280x800.png) | [Portrait](poster-setomaa-800x1280.png) | [Landscape](setomaa-640x400.png), [portrait](setomaa-400x640.png), [split](setomaa-320x400.png) |
| Song and Dance Celebration | [Landscape](poster-songDance-1280x800.png) | [Portrait](poster-songDance-800x1280.png) | [Landscape](songDance-640x400.png), [portrait](songDance-400x640.png), [split](songDance-320x400.png) |
| Estonian travel postcards | [Landscape](poster-montage-1280x800.png) | [Portrait](poster-montage-800x1280.png) | [Landscape](montage-640x400.png), [portrait](montage-400x640.png), [split](montage-320x400.png) |

[Estonian montage motion](estonian-montage-review.gif) and [Saaremaa ferry story](saaremaa-ferry-review.gif) each sample a complete **60-second cycle at 2 fps, true elapsed speed**. These are review GIFs; runtime uses the shared 30-step clock. The [live review tool and reproduction steps](../../../../docs/m8-estonia-content.md) allow closer review.

Sheet rows are ambient, six-second intro, three-second celebration and static poster. Gold rectangles show advisory quiet regions and are absent from runtime. Montage ambient samples visit all seven postcards. Celebration sheets preserve an ambient world start of 30 seconds; the scenery does not restart when celebration begins.

Kihnu uses a coastal craft setting and original fine vertical red skirt stripes. Setomaa uses a separate inland farm/lead-and-chorus composition with dark overdress, white apron, red/white blouse and simplified silver brooch/coin jewellery. They do not share one generic folk costume or borrowed music. These are simplified celebratory adult figures, not replicas or claims about all residents. Song and Dance uses two separate venue vignettes. Saaremaa is a generic island coast/post-mill/ferry collage rather than a literal Angla harbour. No recorded audio or copied lyrics are included.

Review host continuity: Old Town walking 4–12 seconds returns to the starting position; gift cue 16–24 seconds. Saaremaa boarding 8–12, hidden during out-and-back crossing 12–24, same-side exit 24–28; ferry leaves 32–42 and eases back 52–60 before the next loop. Montage keeps one continuous visible host and does not inherit leaf-specific boarding/hiding. Its poster recomposes seven separate clipped postcards.

[Manifest](manifest.json) records role timings, seeds, real context anchors, cache observations and validation. [Provenance](provenance.json) records references, source/export hashes, rights and approval boundaries. **24 role sheets, 16 full posters and two GIFs total 5,016,084 bytes**, outside runtime assets. New bundled media: **0 bytes**. Three runtime source files: **40,923 normalized UTF-8 bytes / 10,482 gzip bytes**, not compiled APK cost. Nine pictures use approximately **124,480 command bytes** on the test renderer; 21 approved host textures use **3,053,304 decoded bytes**, excluding process/GPU/compositor costs.

Flutter analysis, all 52 relevant tests and the exporter passed; the 13 Estonia tests and exporter passed again after the shoreline correction. Physical Galaxy/native profiling and iPad validation remain separate #55/#56 gates; production packaging/UI remains #54. No device build/install or M6 app/data operations occurred.

The [approved content plan](../../../Planning/Ruffle-M8-Content-Implementation-Plan-v1.0.md) requires per-pack review and “Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests.” Owner approval covers these seven individual sets, montage, regional references and host/ferry continuity. PR #62 delivers the authoring batch; the owner subsequently instructed review, fixes, merge and closure of #49. Existing winter/Christmas/Britain/shared source and M6 are untouched.
