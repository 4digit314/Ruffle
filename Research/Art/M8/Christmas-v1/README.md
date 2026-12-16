# Christmas content v1 — owner art review

16 December 2026. **RUFFLE-ME-M8-05 / #47, RUFLE-M8, separate from M6.** Original authoring work based on finalized contract #46 / PR #59 and the approved host #45. **The owner approved this Christmas artwork on 16 December 2026 and explicitly authorised commit, push and a PR for #47.** Approval covers the tree/gifts, Santa/reindeer journey, lit village and festive montage review set. Production catalogue registration remains #54.

| Set | Landscape poster | Portrait poster | Ambient / intro / celebration / poster sheets |
| --- | --- | --- | --- |
| Decorated tree and gift table | [Landscape](poster-tree-1280x800.png) | [Portrait](poster-tree-800x1280.png) | [Landscape](tree-640x400.png), [portrait](tree-400x640.png), [split](tree-320x400.png) |
| Santa and reindeer journey | [Landscape](poster-journey-1280x800.png) | [Portrait](poster-journey-800x1280.png) | [Landscape](journey-640x400.png), [portrait](journey-400x640.png), [split](journey-320x400.png) |
| Festive lit village | [Landscape](poster-village-1280x800.png) | [Portrait](poster-village-800x1280.png) | [Landscape](village-640x400.png), [portrait](village-400x640.png), [split](village-320x400.png) |
| Festive montage | [Landscape](poster-montage-1280x800.png) | [Portrait](poster-montage-800x1280.png) | [Landscape](montage-640x400.png), [portrait](montage-400x640.png), [split](montage-320x400.png) |

The [motion review](festive-montage-review.gif) samples the full 60-second montage at **2 fps, true elapsed speed**. It is a low-frame-rate review GIF, not the 30-step/s runtime or an MP4 shipping asset. The live review entry point in [the authoring record](../../../../docs/m8-christmas-content.md) shows runtime animation and controls. Sheets use gold quiet-region guides; full-size posters have no guides or baked winner text. Celebration sheets sample ambient time 30–33 seconds so the scene continues beneath the short host motif.

The host is reused unchanged, once per frame at normal scene scale. New artwork is original procedural ink/wash-style tree, star/ornaments, gift table/boxes, Santa, sleigh, two reindeer, lit houses, residents and lanterns. No television artwork/music, source portraits, incidental branding, downloaded pictures or runtime fonts/audio. All three leaf scenes share source parts and palette; the montage combines them as three timed postcards and a unified static collage.

[Manifest](manifest.json) records role durations, keys, seeds, real context anchors, cache measurements and validation. [Provenance](provenance.json) records source/export SHA-256 and exact review costs. Twenty PNGs plus the GIF total **3,323,529 bytes**, outside runtime assets. New bundled media is **0 bytes**; the three runtime source files total 32,477 normalized UTF-8 bytes / 8,715 gzip bytes. Those source sizes are **not APK-size measurements**. Host textures: 21 / 3,053,304 decoded bytes. Six cached pictures: about 49,720 command bytes on this Flutter test renderer, excluding process/GPU/compositor costs.

Owner approval covers the new Christmas artwork, composition, Santa/reindeer designs and montage continuity. It is separate from the existing host approval. The owner subsequently instructed review, fixes, merge of PR #60 and closure of #47 for the content-authoring batch; bundling remains #54, Galaxy/native compatibility and sustained profiling #55, physical iPad #56. Winter remains independently selectable in the existing production catalogue. M6 worktree/app/data and acceptance are untouched.
