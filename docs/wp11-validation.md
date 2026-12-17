# WP11 validation record

Scope update — 16 December 2026: the operator removed TalkBack from app requirements and acceptance gates. Any TalkBack follow-up requirement below is superseded. Original test observations are retained as history; see the [current implementation plan](../Research/Architecture/Ruffle-Implementation-Plan-v1.2.md).

## Current Android evidence — 14 December 2026

The create/edit acceptance rerun now passes on Galaxy Tab S10+ (SM-X826B), Android 16 / API 36, in landscape and portrait at 200% Flutter text scaling. Both runs created and saved a synthetic event, selected Edit from management, updated its name, saved and verified the encrypted record and route. Input was supplied through controllers; the earlier hands-on keyboard and real-credential checks remain separate evidence. These reruns did not disable networking and are not new offline or IME acceptance runs. The isolated `com.example.ruffle.wp11test` app was removed, and automatic rotation and user rotation were restored to their original values (1 and 0).

Flutter analysis and all 112 local tests pass on implementation `121cb4a`. The last Android baseline passed on `af28445`; subsequent implementation-branch changes added tests only. No new CI was dispatched in this batch. The earlier pending-create/edit notes below are superseded by these passing reruns.

The user has deferred TalkBack/accessibility validation and iOS validation for this batch. The remaining TalkBack-label audit belongs to the M6 accessibility gate; iOS remains the separate M7 parity gate. This records scoped Android evidence and does not claim those gates passed.

WP11 worktree based on main merge `f5e5c8e` (uncommitted at the time of this record).

- Flutter analysis passed. The full Flutter suite passed 111 tests; subsequent listing-filter assertions passed in their targeted test.
- The synthetic profile integration test `integration_test/event_management_ui_test.dart` passed on the Samsung Galaxy Tab S10+ in landscape and portrait with 200% Flutter text scaling. Wi-Fi and cellular data were disabled during the runs and their prior settings and auto-rotation were restored afterwards. The test selected and closed an event, opened a clone with blank date/time, populated those fields programmatically and saved the clone. It used an isolated application ID, a synthetic encrypted database and a test credential.
- The initial test tap was obscured by the temporary lifecycle success banner; the passing runs waited for it to dismiss. Programmatic text input does not establish physical keyboard or IME behavior. The test credential does not validate the Android device-credential prompt.
- This scope does not establish complete TalkBack, keyboard navigation, all filters/actions, real credential, physical iPad or iOS acceptance. Those remain to be tested. No CI workflow was dispatched for WP11.
- After the tablet runs, the default listing order was adjusted to put upcoming events ahead of past events; its filtered listing test passed locally, but that final ordering adjustment was not rerun on the tablet.

## Follow-up validation

- The expanded Galaxy profile test passed in landscape at 200% Flutter text scaling using synthetic data and a test credential. It exercised Close, Re-open, Archive, Include archived, Unarchive, a second Close, and clone/save. This run was not an offline check.
- A separate isolated Galaxy profile test used the Android platform credential implementation. Initial authentication and the fresh authentication for Re-open succeeded. The tester then entered one or more characters into an initially empty synthetic clone event-name field through the Samsung on-screen keyboard; the test passed. The first run used an overly strict exact-string assertion and timed out despite the tester observing input; the corrected run passed.
- For a scoped TalkBack exploration of synthetic event management, TalkBack was temporarily enabled and the tester reported that the event, selection state, archive filter and actions were clear and usable. The manual integration harness timed out because the tester could not find its test-only finish button, so this was not an automated TalkBack test pass and does not establish a complete screen-reader audit. The original accessibility settings were restored and verified. Lifecycle and date dropdowns were subsequently given distinct semantic labels; those later labels were not rechecked by the tester under TalkBack.
- The archive filter was changed to a labelled CheckboxListTile after the first expanded test exposed that tapping the text did not toggle it. The expanded run subsequently passed. No physical iPad or iOS build was available; iOS remains a separate validation gate.
- The hands-on credential/keyboard and TalkBack harnesses require a present operator and are skipped unless run with `--dart-define=RUFFLE_MANUAL_DEVICE=true`; the recorded runs were performed before that opt-in guard was added.
- A follow-up Galaxy create/edit acceptance run failed when automated text entry left required fields empty. The test was changed to deterministic synthetic input, but its rerun lost the ADB connection and did not produce a result; create/edit remains to be revalidated on the tablet. The tablet could not be reconnected during this session.
- Flutter analysis and all 111 local regression tests passed before the final manual-test opt-in guards and create/edit test-input adjustment; final analysis also passed. The Galaxy action and credential tests used the code before the later addition of labels to the lifecycle and date filters; those labels still need device/TalkBack revalidation.


## Local follow-up without a device

- Flutter analysis, repository-wide Dart formatting, and all 111 local tests passed after the final changes. A queued-write regression verifies that clone media and its retry receipt retain the same invocation-time values if the caller changes its list while the transaction is waiting.
- No tablet was connected for this follow-up because its connection was reported to crash Windows. The outstanding Galaxy create/edit and TalkBack-label checks, and iOS validation, remain open.

- A subsequent local search fix uses Unicode lowercase matching for event names and organisers while treating wildcard characters literally. Flutter analysis and all 111 local tests passed with the fix; the earlier Android baseline predates it.
