# Christmas v2 — detailed drawing and lighting review

16 December 2026. **#47 / RUFLE-M8; separate from M6. Owner approved 16 December 2026.** Original approved [v1 review](../Christmas-v1/README.md) remains unchanged. This branch is based on merged Denmark PR #63, without the French branch. Shared contract #46 and approved host rig #45/#58 are unchanged. The owner approved this revision and instructed board update and continuation; delivery is tracked on #47.

Fuller curved tree tiers, needle detail, snow loads, baubles and garlands; chimneys, shutters, pane grids, roof snow and icicles; dimensional gifts, bows and patterned wrapping; sleigh scrollwork and deer detail. Interior wainscoting and floorboards are clearer, with snowfall clipped to the outside window.

Four fixed treatments apply to every individual scene and montage: **daylight, sunset, early evening and late evening**. Compare sky, sun/moon/stars, ground/material colour, warm windows, local lighting and reflections. Christmas interiors retain warm materials and show time/weather outside the window. Selected lighting does not cycle with wall time. Daylight is the default except Christmas, which retains late evening. Full additional posters use `poster-PRESET-LIGHTING-1280x800.png` and `800x1280`; lighting values are `daylight`, `sunset`, `earlyEvening`, `lateEvening` (the default uses the shorter poster name).

| Scene | Default full posters | Four lighting options | Role sheets |
| --- | --- | --- | --- |
| tree | [Landscape](poster-tree-1280x800.png) / [portrait](poster-tree-800x1280.png) | [Landscape](lighting-tree-640x400.png) / [portrait](lighting-tree-400x640.png) | [Landscape](tree-640x400.png) / [portrait](tree-400x640.png) / [split](tree-320x400.png) |
| journey | [Landscape](poster-journey-1280x800.png) / [portrait](poster-journey-800x1280.png) | [Landscape](lighting-journey-640x400.png) / [portrait](lighting-journey-400x640.png) | [Landscape](journey-640x400.png) / [portrait](journey-400x640.png) / [split](journey-320x400.png) |
| village | [Landscape](poster-village-1280x800.png) / [portrait](poster-village-800x1280.png) | [Landscape](lighting-village-640x400.png) / [portrait](lighting-village-400x640.png) | [Landscape](village-640x400.png) / [portrait](village-400x640.png) / [split](village-320x400.png) |
| montage | [Landscape](poster-montage-1280x800.png) / [portrait](poster-montage-800x1280.png) | [Landscape](lighting-montage-640x400.png) / [portrait](lighting-montage-400x640.png) | [Landscape](montage-640x400.png) / [portrait](montage-400x640.png) / [split](montage-320x400.png) |

Motion reviews: [christmas-montage-review](christmas-montage-review.gif). Each samples a complete **60-second cycle at 2 fps, true elapsed speed**, in late evening. Other lighting options have static comparisons and rendered cache tests, rather than additional motion GIFs. Runtime uses the unchanged shared clock. Role rows are ambient, intro, celebration and poster. Gold rectangles show advisory quiet regions and are absent from runtime.

Three runtime source files: **46,040 normalized UTF-8 bytes / 11,372 gzip bytes**. New bundled media: **0 bytes**. Review exports: **52 PNGs + 1 GIF / 9,804,200 bytes**. Cache: **6 pictures / approximately 147,064–151,224 command bytes**, plus **21 host textures / 3,053,304 decoded bytes**. Source gzip does not measure compiled APK cost; these figures exclude process/GPU/compositor costs.

Flutter analysis, **68 relevant tests** and the final exporter passed. Final pack regression/detail tests passed after composition corrections. Checks cover all scenes × four lighting treatments, bounded cache replacement, deterministic re-selection, opaque edges, brightness ordering and reveal-safe changes. Christmas also verifies that snowfall cannot enter the room. No device performance or iOS acceptance claim is made.

[Manifest](manifest.json), [provenance/source and export hashes](provenance.json), [review findings and reproduction](../../../../docs/m8-christmas-detail-review.md). Owner approval covers detailed drawing, all four lighting treatments, portrait framing, montage and host/transport continuity. Deliver this pack independently through #47; keep the original v1 delivery record intact. Production catalogue #54, Galaxy/native profiling #55 and physical iPad #56 remain separate.
