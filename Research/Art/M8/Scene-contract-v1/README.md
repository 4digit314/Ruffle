# Shared scene contract v1 review

16 December 2026. [#46](https://github.com/4digit314/Ruffle/issues/46), RUFLE-M8, separate from M6. These contact sheets reuse the **owner-approved** winter scene and host from #44/#45, without introducing new character artwork. [Contract and reproduction commands](../../../../docs/m8-scene-contract-v1.md).

Rows: ambient, intro, celebration, poster. Ambient samples include greeting, gift/alternate greeting and the last 30-step frame before wrap. Finite sequences include endpoints. Gold guides are advisory quiet rectangles and the host root; they are review annotations, not actual app controls. The intro uses the approved foreground arrival vignette; the cabin doorway is a separate artwork-space anchor.

| Preset / animated skin | Landscape | Portrait | Split |
| --- | --- | --- | --- |
| Snowy evening / 01 ink-wash | [640 × 400](evening-640x400.png) | [400 × 640](evening-400x640.png) | [320 × 400](evening-320x400.png) |
| Blue hour / 02 pen-ink | [640 × 400](blueHour-640x400.png) | [400 × 640](blueHour-400x640.png) | [320 × 400](blueHour-320x400.png) |
| Quiet night / 04 pencil-wash | [640 × 400](quietNight-640x400.png) | [400 × 640](quietNight-400x640.png) | [320 × 400](quietNight-320x400.png) |

[Manifest](manifest.json) records preset/rig/source/seed/palette/timing metadata and structural validation. [Provenance inventory](provenance.json) records source/export SHA-256, byte counts and the approved source-art record. Nine PNGs total **1,071,774 bytes**, all development/review artifacts outside runtime assets. New bundled media: **0 bytes**. Compiled Dart size is not measured by this media count; final packaged-library APK remains #54/#55.

Rendered from original procedural code; no source portraits, external illustrations, music or runtime fonts. A local Segoe UI font labels the review sheets; no font file is redistributed. Owner approval of the source artwork is recorded in [winter delivery acceptance](../../../../docs/m8-delivery-acceptance.md). Subsequent family/overlay artwork still requires per-pack review; physical iPad remains #56. These exports do not constitute fresh Galaxy performance or M6 acceptance evidence.
