# Offline theme library integration review

16 December 2026. RUFFLE-ME-M8-12 / #54, RUFLE-M8, separate from M6. All theme artwork and lighting options are already approved through merged PRs #58, #64–#70. These screenshots review production catalogue selection and packaging; they do not reopen the art or host rig.

The Home/future-event media screen now offers **Browse built-in themes**. Filter by family and lighting, then select a poster to append it to the draft background playlist. The existing Save action applies the change. Browsing uses bundled images and does not start live scenes. Existing assignments and locked event snapshots are retained.

| Review | Image |
| --- | --- |
| Landscape tablet, 1280×800 | [Open](picker-1280x800.png) |
| Portrait tablet, 800×1280 | [Open](picker-800x1280.png) |
| Narrow 320×480, 200% text | [Open](picker-320x480.png) |

![Production picker in landscape](picker-1280x800.png)

All screenshots show the real production picker selecting France / Sunset. The narrow view deliberately wraps long titles and scrolls the list; no overflow was reported. Segoe UI label text is loaded locally by the exporter; font bytes are not retained or bundled. These are host-widget previews, not Galaxy/iPad screenshots. All 191 actual production posters are included under `assets/themes/posters` and checked against the catalogue's SHA-256 values.

[Implementation and validation](../../../../docs/m8-theme-library.md) covers 50 presets/montages, 191 lighting choices, stable saved keys and the shared contract/host. [Measured package cost and proposed total ceilings](../../../Measurements/M8/2026-12-16-library-package/README.md): 70.64 MiB universal APK, +5.94 MiB, with 3.86 MiB compressed library assets. Proposed limits: 80 MiB universal APK, 8 MiB increase and 6 MiB compressed library assets, retaining the existing 5 MiB per-pack provisional budget. Owner approved the integration and proposed size limits on 16 December 2026. The owner also authorised committing, pushing and opening a PR for #54. PR review/merge remains the next acceptance step.

Reproduce with the locked SDK: `flutter test --no-pub tool/theme_library_ui_preview_test.dart`. Interactive data-free review: `flutter run -t tool/theme_library_review.dart` on an isolated development target. No device install/run was performed here. Galaxy/native/sustained validation remains #55, physical iPad #56 and M6 separate.
