# Draft PR #42 code and documentation review

Reviewed 17 December 2026 on codex/m6-android-pilot, following preparation commit
bbd360f. Compared the PR changes against their merge base with main; fetched
main at 7d7ac3d to check integration separately. This review does not change the
installed manual-test runtime 0e2f771 or its acceptance attribution.

## Findings fixed

1. **Release harness could continue after failed ADB preflight.**
   Test-M6Release.ps1 used the package-list output without checking the ADB exit
   code. A host fake reproduced an exit-zero run after the query failed. The
   script now checks preflight and critical install/launch/PID/logcat/force-stop
   commands. Fatal/unhandled exception markers also fail the phase.
2. **Cleanup could report success or target an installation the run did not own.**
   Cleanup previously ran even after failed installation, ignored uninstall
   errors and did not verify removal. It now requires a successful installation,
   attempts uninstall even if stop fails, verifies package absence and reports
   cleanup errors. Backup-attempt exit status is recorded for manual assessment;
   refusal is not automatically credited as backup/OEM acceptance.
3. **Current documentation contradicted completed evidence.**
   The validation header still listed M01/M02 as outstanding and the runbook
   requested already-accepted keyboard checks. Current summaries now match
   GitHub: M01–M12 pass, WP23 preparation is complete, all residual gates remain
   open/deferred. Earlier dated evidence keeps its original source and limits.

A host-only regression at scripts/tests/Test-M6ReleaseGuards.ps1 uses fake ADB,
AAPT and placeholder files, never a real APK/device. It covers failed preflight,
an existing package, failed install/logcat/force-stop/uninstall, and success.
Unique log prefixes keep host-run output separate from device evidence.

Reviewed runtime changes include database lease acquisition/release and engine
teardown, Android route-loss notification, event calendar/time controls and
optional location metadata, presentation focus/repeat handling, default theme
selection and freeze preferences. No additional reproducible runtime defect was
identified in this review. This is not a security certification or new device,
performance, decoder-budget or worst-case acceptance run.

## Verification

- Flutter analysis of lib, test, integration_test and tool: no issues.
- Focused Flutter tests: **19 passed** — event editor, Winter glow,
  presentation screen, security platform, plus three database ownership tests.
- Host fake-ADB release guard tests: **7 passed**. The pre-fix reproduction
  failed because the old harness exited zero after failed package preflight.
- All four M6 driver scripts and the new host guard test parse successfully.
- **33 local documentation links** and git whitespace checks pass.

No deferred driver, device/load acceptance test, CI workflow, build or
installation was run. Existing APK/runtime evidence remains separately
attributed; these changes affect host harnesses and documentation only.

## Remaining integration finding

**PR #42 is not merge-ready:** main 7d7ac3d includes newer theme integration and
GitHub reports conflicts in MainActivity.kt, media_surface.dart and
presentation_screen_test.dart. A non-mutating merge-tree inspection confirms
competing M6/M8 default-background/rendering changes as well as native/test
integration. No merge/rebase or theme change was made: that work stays separate
from this M6 baseline review. Resolve the theme integration and run applicable
regressions before a future merge; current branch tests do not establish that
combined result. Keep the PR draft and unmerged.

## Acceptance boundaries

Signing, M13 OEM transfer, decoder-budget review and further worst-case
automated checks remain explicitly deferred. #22/#23 and M6 stay open/Blocked;
AC12 and final AC17 are not passed or waived. TalkBack remains removed from app
requirements; iOS acceptance and separate animation work retain their own scope.
