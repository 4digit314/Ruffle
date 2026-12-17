# iOS work deferred

16 December 2026. The owner instructed “Defer all iOS work”, confirmed no iOS provisioning is planned, and requested that every remaining iOS issue and the board reflect the decision.

All iOS provisioning, adapter implementation, build/signing, simulator/physical-device validation and cross-platform parity/handover work is **deferred indefinitely**. Resume only on a new owner instruction; there is no restart date. Existing iOS code and historical design remain as-is. Unperformed acceptance is not marked passed or closed.

| Issue | Retained future scope | Disposition |
| --- | --- | --- |
| [#4](https://github.com/4digit314/Ruffle/issues/4) | Physical iPad encrypted database/media feasibility | Open; Blocked by owner deferral |
| [#24](https://github.com/4digit314/Ruffle/issues/24) | Production iOS security/media/platform adapters | Open; Blocked by owner deferral |
| [#25](https://github.com/4digit314/Ruffle/issues/25) | Physical iPad parity, recovery and accessibility | Open; Blocked by owner deferral |
| [#26](https://github.com/4digit314/Ruffle/issues/26) | Cross-platform v1 handover | Open; Blocked by deferred iOS dependencies |
| [#56](https://github.com/4digit314/Ruffle/issues/56) | M8-origin physical iPad theme-library validation | Open; deferred RUFLE-M7 Backlog |

Each issue retains its original scope/unchecked acceptance, with the current decision above it. The #4/#24-#26 board items retain Status **Blocked**; #56 has Status **Backlog** in deferred RUFLE-M7. All retain explicit owner-deferral reasons. The owner moved #56 out of M8 and closed completed M8; no unchecked acceptance was passed or waived. M7 remains open/deferred; no iOS parity is implied by Android completion.

The paused `codex/m8-ipad-validation` checkout retains uncommitted local preparation. No iOS build, device installation or physical acceptance occurred. The shared winter safe-area defect discovered during preparation is addressed separately as non-iOS M8 work; the iPad harness is not delivered or resumed.

Android pilot acceptance, signing, runbook and rehearsal remain M6 work. The iOS deferral neither postpones nor completes M6. [M8 non-iOS closeout](m8-closeout.md) records the content-library delivery separately.
