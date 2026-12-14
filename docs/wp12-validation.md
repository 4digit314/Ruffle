# WP12 guest registration validation

## Status reconciliation — 14 December 2026

WP12 was merged in PR #38 (`97511ec`, main merge `f5e5c8e`). The later [IME smoke check](https://github.com/4digit314/Ruffle/issues/12#issuecomment-7598505258) used touches on the Samsung keyboard and verified saving, generic confirmation and the authenticated roster. It supersedes the earlier open basic-IME note below. The [Android baseline](https://github.com/4digit314/Ruffle/actions/runs/48628122281) passed on the recovery implementation. Issue #12 is closed for the implemented Android package scope. Full accessibility and physical power-loss checks remain M6 work; iOS validation is deferred for this batch and remains a separate M7 gate.

- Local Flutter analysis and the Flutter test suite passed on 10 December 2026 using Flutter 3.50.2. The suite covers transactional capacity, retries and conflicts, correction authorization and stale edits, receipt migration, rollback, participant projections, route exit, and admin-lock redaction.
- The synthetic profile integration test passed on a Samsung Galaxy Tab S10+ running Android 16 / API 36 with airplane mode enabled and Wi-Fi temporarily disabled. It exercised registration, capacity display and admin-lock privacy at 2x text in landscape (2800 × 1752) and portrait (1752 × 2800). The test used a separate application ID and temporary encrypted fixture; Wi-Fi and automatic rotation were restored.
- The device integration test sets the synthetic field value through the Flutter controller because simulated keyboard entry was cleared on this tablet. It does not validate physical keyboard or IME input. Physical keyboard/IME testing remains open.
- iOS build and physical iPad validation remain open: the baseline records that a Mac/Xcode environment and iPad are unavailable. Android evidence does not establish iOS parity.
- The guest, immutable receipt and pending confirmation now commit in one transaction. Abrupt child-process exits before commit and after commit were tested against encrypted synthetic fixtures: the former rolls back and the latter recovers one saved guest. The recovery screen reveals no guest name and requires an explicit acknowledgement before new entries. These tests are not a physical power-loss test.
- A v6-to-v7 migration preserves existing guests and receipts, but the older schema did not record whether an earlier submission was acknowledged; the new recovery confirmation applies to submissions committed after migration.

- The revised confirmation flow passed the synthetic Galaxy tablet integration test offline on 10 December 2026; field text was supplied programmatically. Flutter analysis, formatting and 108 local tests passed, including child-process termination before and after the commit.
