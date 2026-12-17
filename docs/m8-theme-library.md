# M8 offline theme library v1

16 December 2026. [RUFFLE-ME-M8-12 / #54](https://github.com/4digit314/Ruffle/issues/54), **RUFLE-M8, separate from M6**. Branch `codex/m8-theme-library`, based on merged PR #70 (`28e661a9442a9684b1e5bb6796b97e6f35276cfe`). Owner approved the integration and proposed total size ceilings on 16 December 2026. [Picker review](../Research/Art/M8/Library-v1/README.md), [measured package cost and proposed ceilings](../Research/Measurements/M8/2026-12-16-library-package/README.md).

## Offline catalogue and playback

Publish the approved winter, Christmas, Britain, Estonia, Denmark, France, Germany and Christmas/location packs through one compiled immutable v1 catalogue. It contains **50 base presets including the six existing family montages**, exposed as **191 fixed choices**: three winter presets and four approved lighting options for each of the other 47 presets. The five Christmas/location compositions remain the approved representative set. No additional artwork, family montage or full Cartesian product is introduced.

Every authored base key retains its original default lighting and identity: Christmas late evening, Christmas/location early evening, the other location families daylight, and winter's three existing choices. Other lighting choices use explicit `.lighting-daylight`, `.lighting-sunset`, `.lighting-early-evening` or `.lighting-late-evening` suffixes. Exact compiled lookup rejects unknown versions/lighting keys. No JSON downloaded at runtime can add executable content. `assets/themes/catalogue.v1.json` is the exported disclosure and asset inventory; `sources-rights.v1.json` records actual runtime source and thumbnail hashes, source approval PRs and rights context. Historical art manifests continue to identify their original authoring revisions.

The production Home and future-event media assignment screen offers “Browse built-in themes”, with family/lighting filters and a lazy list of bundled 320×200 posters. Browsing creates no scene, player or host cache. Selecting a theme appends a background assignment with an explicit 60-second dwell; the existing Save action performs the authenticated transactional update. Existing assignments are displayed and preserved until deliberately edited. The legacy still, motion, winter, videos and celebration sound keys/assets remain valid. At M8 delivery, production had 196 bundled entries: 191 theme choices and five other legacy media entries. PR #42 additionally retains the earlier M6 ruffle.winter compatibility key, giving 197 entries without changing the 191 theme choices, lighting identities or artwork.

Playback routes the exact saved key to the unchanged approved renderer, lighting and articulated host. The shared scene schema, clock, timelines, overlay compatibility and host rig are unchanged. Only the active scene owns host preparation/cache. Existing ambient/intro/celebration/poster behavior and reduced-motion fallbacks are reused; no new MP4 is needed. Production adds no new intro assignment policy or automatic lighting cycle. Pause, reveal, lifecycle suspension and disabled tickers stop procedural progression and prevent playlist advance. Dwell resumes after suspension, including an initially paused playlist. Existing video/imported-image paths remain in place; native video decoding is suspended in the background. Draw selection/persistence is unchanged.

## Saved settings and privacy

The existing background-key validation admits the compiled entries. No database migration, default rewrite or event snapshot upgrade is needed. Empty Home settings retain the existing winter default; event fallback retains the existing still. Explicit Home assignments are not replaced when future-event defaults change. First Play freezes all selected theme/lighting keys in the event snapshot; later default changes cannot affect the live event, and locked assignments still reject mutation. Resume keeps those exact references. Encrypted imported media continues through the existing authenticated playback-source path.

Only original approved procedural artwork, derived public thumbnails and sanitized aggregate evidence are added. No research renders/GIFs, raw portraits, font bytes, user imports, guest/event data, device identifiers, raw logs or signing material are bundled. All new roles are silent and existing sound settings remain in force.

## Validation

The existing locked SDK/dependency setup is retained. Offline enforced-lockfile pub resolution passed with no lockfile changes. Formatting and `flutter analyze --no-pub` pass. **315 application tests pass across the full-suite run and a corrected-environment rerun of three subprocess crash/recovery tests.** Those three initially failed to find Flutter on PATH; setting `RUFFLE_FLUTTER_COMMAND` to the locked SDK made all three pass. No code change was required for them. Seven new integration tests cover catalogue immutability/identity, actual bundled PNG decoding, all eight renderers, 200% text/narrow layout, lighting selection, all 191 persisted/locked snapshot keys and production playlist pause/reveal/lifecycle/ticker behavior. Existing pack tests now expect publication in the production catalogue.

The poster exporter rendered all 191 choices through the production router with all 21 host textures prepared, verified opaque edges and emitted deterministic 320×200 PNGs. The packaging audit checks source/asset hashes, provenance paths, inventory and per-pack budgets. The UI exporter captures the production picker at 1280×800, 800×1280 and 320×480 with 200% text on the narrow screen, awaiting image decoding. Fonts used for review labels/icons are loaded only by that exporter; local Segoe UI is not redistributed.

```powershell
flutter analyze --no-pub
# Set this absolute path for subprocess crash/recovery tests when SDK is not on PATH:
$env:RUFFLE_FLUTTER_COMMAND = '<locked SDK>/bin/flutter.bat'
flutter test --no-pub
flutter test --no-pub tool/theme_library_ui_preview_test.dart
python tool/package_theme_library.py --verify-only
```

For data-free interactive review, use `flutter run -t tool/theme_library_review.dart` on an isolated development target. No such installation was performed for this package task.

## Package cost and remaining acceptance

The matching universal release APK increases from **67,846,858 to 74,074,615 bytes** (**+6,227,757 bytes / 5.94 MiB**). The new library directory contributes **4,043,712 compressed bytes / 3.86 MiB**, including 191 posters and catalogue/rights/licence files. New MP4 and native dependency bytes are zero. Existing media and the 13 compared native engine/plugin/DEX files are byte-identical. The measurement record contains hashes, per-pack source/poster costs and per-ABI compiled deltas.

The approved M8 plan requires agreement on total library/APK ceilings after the first measured packaged build. Approved limits are **6 MiB compressed library assets, 8 MiB APK increase and 80 MiB total universal APK**, alongside the existing 5 MiB per-pack provisional budget. Owner approved the integration and these size limits on 16 December 2026. The owner also authorised commit, push and a PR for #54. The issue remains open for PR review and merge. Galaxy fresh-install/native/sustained runtime validation remains #55; physical iPad remains #56. No M6 work, device installation or app-data operation was performed.

## PR #71 review

Review found that the new theme selector did not enforce the existing 1,000-entry playlist limit. It now disables at the limit and rechecks capacity/busy state after the dialog returns, preserving the existing Save contract. Updated stale approval metadata and made the package audit enforce approved ceilings, verify every one of the 194 packaged library files (including current manifests/licence), and reject added/removed/changed engine/plugin/DEX entries.

After the correction, Flutter analysis and the full **315-test suite passed in one run** with the locked SDK path configured for subprocess fixtures. A fresh universal release build passed; the table/aggregate now describe that corrected candidate. The APK is 32 bytes larger than the first approved measurement and remains within all approved ceilings. Approved art, scene contract, host rig, SDK/dependency locks and platform source are unchanged. No device or M6 acceptance claim is added.
