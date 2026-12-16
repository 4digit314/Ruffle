# M8 library package measurement

16 December 2026. RUFFLE-ME-M8-12 / #54, RUFLE-M8, separate from M6. [Integration record](../../../../docs/m8-theme-library.md), [machine-readable aggregate](summary.json). No device connection, installation or app-data operation was performed.

## Matching build comparison

Baseline: merged PR #70, `28e661a9442a9684b1e5bb6796b97e6f35276cfe`. Candidate: the isolated `codex/m8-theme-library` implementation. Both use `flutter build apk --release`, `lib/main.dart`, the existing locked Flutter/Android/JDK setup, unchanged provisional identity/debug release signing and all three existing ABIs (armeabi-v7a, arm64-v8a, x86_64). This is a package comparison, not a signed store/pilot release. Local APKs and generated build logs stay ignored.

| Measure | Bytes | MiB |
| --- | ---: | ---: |
| Baseline universal APK | 67,846,858 | 64.70 |
| Packaged universal APK | 74,074,615 | 70.64 |
| Whole APK increase | 6,227,757 | 5.94 |
| New library assets, uncompressed | 4,208,320 | 4.01 |
| New library assets, ZIP compressed | 4,043,712 | 3.86 |

APK SHA-256 values, per-ABI AOT deltas and exact bytes are in `summary.json`. The new asset directory has 194 files: 191 PNG posters and three catalogue/rights/licence records. The PNG payload itself is 4,021,099 bytes. Existing `assets/media` entries are byte-identical. All 194 packaged library hashes match the current assets, including 191 PNGs and catalogue/rights/licence records; no Research/build authoring directory is bundled. Thirteen engine/plugin shared-library and DEX entries were compared and are byte-identical; no native dependency was added. Three `libapp.so` AOT payloads grow by 655,360 / 753,664 / 720,896 uncompressed bytes (arm64 / armv7 / x64). The whole APK increase also includes compressed Dart AOT, icon, asset index, ZIP and signing overhead; it is not the sum of source gzip sizes.

## Per-pack accounting

Source bytes are normalized UTF-8 with LF line endings; gzip is deterministic (`mtime=0`). Source gzip is an authoring budget indicator, not compiled APK cost. Shared host/contract and integration source is hashed once in the bundled rights manifest and is not allocated repeatedly to packs. Poster ZIP costs below are measured from the actual APK. New optional MP4 content is zero bytes; procedural ambient, intro, celebration and static roles are reused. Existing two bundled videos remain unchanged.

| Family | Base presets | Fixed choices | Source UTF-8 bytes | Source gzip bytes | Poster APK compressed bytes | New MP4 bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| winter | 3 | 3 | 18,448 | 5,494 | 71,463 | 0 |
| christmas | 4 | 16 | 46,251 | 11,423 | 435,017 | 0 |
| britain | 7 | 28 | 54,985 | 13,937 | 487,770 | 0 |
| estonia | 8 | 32 | 54,252 | 13,179 | 505,166 | 0 |
| denmark | 7 | 28 | 51,685 | 12,913 | 503,616 | 0 |
| france | 8 | 32 | 59,400 | 15,181 | 751,496 | 0 |
| germany | 8 | 32 | 59,024 | 14,792 | 744,449 | 0 |
| christmasLocations | 5 | 20 | 25,159 | 6,562 | 522,122 | 0 |

Each procedural pack is below the existing 5 MiB provisional compressed-artwork budget even when source gzip and posters are counted together. Compiled per-pack AOT cannot be isolated by assigning shared machine code to a single pack; final cost is the matching complete APK delta above.

## Approved total ceilings

Owner approved the integration and these limits on 16 December 2026: **6 MiB compressed library assets**, **8 MiB whole universal APK increase** over this matching pre-library baseline and **80 MiB total universal release APK**, retaining the existing **5 MiB per procedural pack** budget and separate MP4 accounting. Current measurements meet all approved limits. These are size limits for this packaged configuration, not runtime-memory, thermal or future store-download guarantees. This approval accepts the integration and size limits; PR review/merge and device gates remain separate.

## Reproduction and limits

Use the locked SDK from the M1 toolchain baseline. Capture a clean pre-integration universal release APK first; then build the candidate with the same configuration. Do not run Flutter commands concurrently with a release build. Use standard `flutter build apk --release` so release plugin registration is regenerated correctly. An initial `--no-pub` attempt retained dev-plugin registration; no native code or dependency workaround was introduced. See [Flutter issue #169336](https://github.com/flutter/flutter/issues/169336) for the corresponding upstream report. An arm64-only attempt was rejected by the existing all-ABI dependency locks, which remain unchanged.

```powershell
flutter test --no-pub tool/package_theme_posters_test.dart
python tool/package_theme_library.py
python tool/package_theme_library.py --verify-only
flutter build apk --release
python tool/measure_theme_library.py build/m8-library-baseline.apk build/app/outputs/flutter-apk/app-release.apk
```

This records build/ZIP/host-test evidence only. Fresh-install offline playback, rotation/interruption/lock on the Galaxy, normal-binding renderer comparison and sustained memory/thermal/native compatibility remain #55. Physical iPad fallback/parity remains #56. Neither gate nor M6 is closed by this measurement. No private records, identifiers, raw portraits/logs, imported media or signing material are included.

PR #71 review corrected the theme selector’s missing 1,000-entry limit and refreshed approval metadata. A fresh build and full 315-test run passed. The corrected APK is 32 bytes larger than the first owner-approved measurement; the same approved ceilings are retained. The final package audit also enforces those ceilings and rejects added/removed/changed native entries. No device work or M6 change was performed.
