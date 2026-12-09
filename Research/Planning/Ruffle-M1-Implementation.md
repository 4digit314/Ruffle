# RUFLE-M1 implementation record

The milestone covers the five feasibility issues in [RUFLE-M1](https://github.com/4digit314/Ruffle/milestone/1). Android feasibility and physical iPad feasibility are separate gates.

| Batch | Issue | Evidence and dependencies |
| --- | --- | --- |
| 1 | [#1 Toolchain and tablet baseline](https://github.com/4digit314/Ruffle/issues/1) | Minimal Flutter baseline, local clean Android release build and installed-device evidence: [toolchain baseline](../../docs/m1-toolchain-baseline.md). Review and CI results are recorded on the issue and PR. |
| 2 | [#2 Encrypted database](https://github.com/4digit314/Ruffle/issues/2) | Android encrypted database and Keystore feasibility: [evidence and remaining limits](../../docs/m1-encryption-feasibility.md). Review and CI results are recorded on the issue and PR. |
| 3 | [#3 Android encrypted media](https://github.com/4digit314/Ruffle/issues/3) | Depends on #2; completed. Device results, constraints and pending evidence: [Android media feasibility](../../docs/m1-android-media-feasibility.md). |
| 4 | [#5 Android capabilities](https://github.com/4digit314/Ruffle/issues/5) | Depends on #1; [device evidence and restoration matrix](../../docs/m1-presentation-feasibility.md). Review, CI and remaining limitations are recorded on the issue and PR. |
| 5 | [#4 iPad feasibility](https://github.com/4digit314/Ruffle/issues/4) | Depends on #1 and #2. User reports Mac/Xcode and iPad are unavailable; physical validation remains pending. |

Batch 1 is a setup probe, not the finished application. The provisional application ID and debug release signature must be replaced before an update-preserving pilot. Keep physical-device backup and transfer testing open for the storage feasibility work.

Batch 2 follow-up: the tablet exercised a real expired replacement Keystore key and monitored app-private file creation during a temporary SQLite workload. The evidence and its limits, including the untested permanent-invalidation exception and release snapshot scope, are documented in the linked feasibility record.
