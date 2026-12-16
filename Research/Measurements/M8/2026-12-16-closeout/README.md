# M8 non-iOS closeout verification

16 December 2026. Parent #43 / RUFLE-M8, separate from M6. [Closeout](../../../../docs/m8-closeout.md), [owner-directed iOS deferral](../../../../docs/ios-deferral.md). Base main commit `93d8fba7eb3da0f8a4513edcaaeadaa3c589536b`.

## Checks completed

- Flutter analysis clean; **316 application host tests pass**. The new safe-area check covers all eight families at 1024x768, 768x1024 and 400x768, asymmetric 32/44/16/24 insets and 200% text. It checks full scene extent, control bounds and Skip intro interaction. No iOS test/harness is included or resumed.
- Archived standalone lab: locked offline resolution, clean analysis, **three Flutter tests and two JavaScript motion tests pass**. No native device run, new Remotion render or dependency upgrade was performed.
- `reference-lab.json` inventories 48 explicit original source/asset/config files. Ten critical reference hashes match #55 exactly; all 48 staged archive blobs match the new byte-exact inventory. Git attributes preserve mixed historical line endings and explicitly recognize CRLF for whitespace checking.
- `python tool/prepare_m8_renderer_lab.py` creates the ignored copy and verifies the exact measured normal-binding driver and native report-hook source hashes. Existing copies are preserved rather than overwritten. Its initial line-ending verification failure was corrected locally; only the successful exact-source preparation is claimed.
- Offline packaging verifier passes 191 poster hashes, 50 base keys, eight rights manifests, per-pack budgets and current source hashes. Shared contract/host/drawing sources and approved poster files are unchanged; only winter's intro-control placement and corresponding source disclosure change.
- Staged privacy/scope/whitespace checks pass. No root iOS/native adapter, M6 source/worktree/data, SDK, signing key, APK, raw log, portrait or database is included.

## Final release package

`summary.json` records exact APK/source comparison evidence. Build: `flutter build apk --release`, `lib/main.dart`, same locked SDK/dependencies, universal three ABIs and existing provisional identity/debug release signing. This is a build-only validation artifact, not a signed pilot/store delivery. No device install or app-data operation occurred.

| Measure | Bytes | MiB |
| --- | ---: | ---: |
| Closeout universal APK | 74,074,615 | 70.64 |
| Growth from exact pre-library baseline | 6,227,757 | 5.94 |
| Compressed library assets | 4,043,713 | 3.86 |
| Change in whole APK size from #54 | 0 | 0 |

All 194 current library asset payloads match the built APK; all 191 approved poster files and existing production media are byte-identical to #54. The 48-file historical lab, its MP4 and Research content are not bundled in the app. Approved ceilings remain 6/8/80 MiB (compressed library/growth/total), plus 5 MiB per procedural pack; all pass.

Thirteen native/DEX entries have the same inventory as both exact prior APKs. Ten are byte-identical. In the three ABI copies of `libdartjni.so`, precisely 20 bytes differ within `.note.gnu.build-id`; every byte outside that ELF note is identical. Their individual hashes are disclosed, rather than describing all thirteen binaries as byte-identical. No production native source/dependency change is made.

Two initial `--no-pub` release attempts retained test-plugin registration and failed Java compilation. The normal release invocation regenerates the release-specific plugin list and succeeds without source/dependency changes. SDK inspection established that `--no-pub` skips that regeneration; the earlier concurrent-test hypothesis was not sufficient. Failed attempts remain ignored local history.

Historical #55 sustained/functional APK hashes and results are retained unchanged. This safe-area correction has host/regression/release-package evidence; it does not claim another sustained or physical-device run. All iOS work remains deferred and unvalidated. M6 and general release acceptance remain separate.
