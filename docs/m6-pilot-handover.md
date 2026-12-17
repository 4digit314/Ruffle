# M6 Android pilot preparation and handover record

Prepared 17 December 2026 for #23. **Runbook preparation is complete for the
current M6 manual-test baseline; final pilot delivery and acceptance are pending.**
Use the [runbook](m6-pilot-runbook.md), [manual-test manifest](m6-manual-test-manifest.md)
and [validation evidence](m6-android-validation.md) together. No new rehearsal is
claimed by this form. Keep guest details, device identifiers, keys and raw logs
out of public records.

## Reconciled M6 status after PR #42 deployment

17 December 2026: #21 is Done. #22 M01-M12 and scoped AC10/AC13/AC16 retain
passing evidence with original runtime attribution. PR #42 runtime `0caf3b8`
now includes main's newer themes, passes analysis/26 Flutter tests/15 Android JVM
tests/theme audit/release build, and is installed on the Galaxy in place.
Installed checksum/certificate match the manifest; no uninstall or data clear.
Existing events are readable, T3 retains acknowledged order 2 → 10 → 8, and
M01-M02 retains ticket 109 acknowledged, 1/3 draws and two prizes remaining.
The saved partial-result comparison is complete, not an outstanding manual check.
See the [integration/deployment evidence](m6-main-integration.md).

No unresolved recorded app failure or additional non-deferred M6 acceptance check
is identified. #22 remains Blocked on deferred M13 and AC12 decoder-budget/
further worst-case checks. #23 preparation is complete, but final identity/signing,
final artifact/manifest delivery, final increasing-version update preservation and
operator acceptance remain pending. These depend on resumed signing and #22
acceptance/disposition; no waiver or final AC17 pass is inferred. PR #42 remains
draft/unmerged, so review/merge is still a delivery workflow step. No merge,
new device action, rehearsal or automated acceptance run is part of reconciliation.

## Preparation completed

- [x] Artifact/version/checksum and existing public certificate recorded; the
  connected installed base APK matches the preserved M6 manual-test artifact.
- [x] Install/update instructions include same identity/certificate, increasing
  version, checksum verification and preservation of existing local data.
- [x] Synthetic event/guest/media rehearsal and operator sound/DND preparation
  documented; registration and ticket eligibility are separate.
- [x] Android #21 accepted; #22 M01–M12 pass, with M09 credited to #21's original
  200% text/touch/physical-keyboard build evidence.
- [x] Supporting isolated version-code 1 → 2 update/cold-relaunch preservation
  passes; limitations are recorded. It is not final pilot update acceptance.
- [x] Known firmware limits, recovery/data-loss handling and open deferrals
  included in the operator handover.

## Readiness and deferrals

| Item | Current state | Condition for resuming |
| --- | --- | --- |
| #22 acceptance | Open / Blocked; AC10, AC13, AC16 pass, AC12 open | Resume deferred evidence or obtain an explicit acceptance decision; no waiver inferred |
| M13 OEM transfer | Operator-deferred, Not run | Disposable destination available; synthetic data only |
| Decoder-budget review / further worst-case checks | Operator-deferred | Operator resumes these checks |
| Stable pilot identity / signing custody | Operator-deferred | Agree identity/custody before producing final update pair |
| Final signed pilot / final AC17 update / operator acceptance | Pending, blocked by above | Accepted final artifact and dependency disposition |
| TalkBack | Removed from app requirements | No TalkBack gate |
| iOS / theme research | iOS indefinitely deferred; newer main themes integrated | Original M8 evidence stays separate; combined-build smoke checks recorded above |

## Reference records for later preservation checks

These are the last verified M6 rehearsal states, not a new read of guest data:

| Synthetic event | Recorded state |
| --- | --- |
| T3 | Complete, 3/3, acknowledged order 2 → 10 → 8; persisted after ordinary WARM relaunch |
| M12-reduced-motion | Stopped, 2/3: ticket 3 acknowledged, ticket 9 pending |
| M01-M02 | Two guests registered before first Play, tickets 101–110; stopped at 1/3, ticket 109 acknowledged |

Do not reset, redraw or modify locked fixtures to manufacture a passing result.
If the operator has since used these events, record the actual current state
privately before any future update instead of treating this historical table as
current device truth. Create a fresh synthetic fixture for another rehearsal.

## Operator session card

Before a later accepted pilot session, verify the artifact against its manifest,
confirm Admin unlock works and event date/time zone/prizes/tickets are correct,
and register guests/configure media before first Play locks configuration.
Check the intended speaker/Bluetooth route with Test app sound. Prepare DND
manually where needed; Ruffle does not change system volume or DND on this device.
Use Reduced motion when required and check readable controls at the chosen text
size and tablet orientation.

During the raffle, a committed winner must be acknowledged before another draw.
For interruption, inspect the saved winner/count and use explicit Resume. Use
Stop and its confirmation to return to Results. Completion must show ordered,
distinct results and no further Spin. The existing M01–M12 evidence does not
require repetition during this preparation batch.

## If something fails

For an interrupted presentation, return to the existing raffle, compare its
pending winner/count and Resume only when ready. For a storage error, stop the
operation, retain the installed app/data and record the visible error, version
and preceding action privately. Use normal device authentication if requested.
If it persists, report it for investigation; do not clear storage, uninstall,
change device credentials to repair it, replace the database, reset winners or
export keys. An APK reinstall or signing key cannot recover a lost database key.
For a signature/version conflict, stop installation and compare manifests; an
older APK rollback or uninstall is not an approved recovery procedure.

Known limits: API 36 does not support Ruffle's owned immersive override here;
system bars can remain visible. Restoration covers supported settings the app
owns. Automatic brightness can change independently. No portable backup/export,
cloud recovery or device-transfer recovery is provided. Losing the device,
clearing storage/uninstalling, or losing/invalidation of its database key can
permanently lose records.

## Final acceptance record — leave unchecked until performed

- [ ] #22 accepted or residual acceptance disposition explicitly recorded.
- [ ] Final stable identity and private signing custody agreed.
- [ ] Final source/toolchain/artifact manifest and checksum delivered locally.
- [ ] Final older/newer same-ID/same-certificate increasing-version pair installed
  without uninstall/data clear; prior synthetic event/guest/media/settings and
  ordered/pending results preserved after reopen.
- [ ] Installed final artifact checksum/version match the delivered manifest.
- [ ] Operator accepts the final offline Galaxy rehearsal and known limitations.
- [ ] #23/AC17 and milestone status updated from that evidence.

Record when performed: date; operator; final source/version/hash; tablet model/OS;
older/newer version pair; before/after counts/order/pending status; local install
restrictions; observed outcome; evidence links; any expressly accepted limit.
No acceptance response or release approval is requested while signing and the
other gates remain deferred.
