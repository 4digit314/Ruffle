# M6 Android pilot validation

Started 15 December 2026 against merged M5 revision `3b0bddf`, on branch
`codex/m6-android-pilot`. The requested milestone is recorded in the repository
as **RUFLE-M6**. This batch is Android only. The Samsung Galaxy Tab S10+,
Android 16, is connected through authorised ADB. iOS acceptance
remains a separate, unpassed project gate.

## Work sequence and evidence

| Package | Current work | Exit evidence still required |
| --- | --- | --- |
| [WP21 / #21](https://github.com/4digit314/Ruffle/issues/21) | Automated adaptive, contrast, touch-target, focus/keyboard, empty/error and enlarged-text rehearsal checks pass | Attended TalkBack raffle and physical accessibility acceptance |
| [WP22 / #22](https://github.com/4digit314/Ruffle/issues/22) | Installed isolated release security/storage/recovery/startup and 30-minute profile load pass as detailed below | Remaining independent release interruption/offline matrix, actual hardware-key invalidation, separately attributed decoder memory, and WP21 acceptance |
| [WP23 / #23](https://github.com/4digit314/Ruffle/issues/23) | Not ready for pilot acceptance | Agreed stable application ID and signing-key custody, signed versioned APK/checksum/manifest, update-preservation rehearsal, installation guide and user acceptance |

The operator explicitly deferred attended TalkBack for this batch on
15 December. Automated semantics checks do not pass physical TalkBack acceptance.
No existing app data is removed or migrated by the test setup. Device integration
must use an isolated synthetic-test package and must never uninstall the main app.

## Presentation accessibility

The saved winning ticket now exposes one labelled live region so assistive
technology can identify the number as a winning ticket when it appears. The
label uses the committed snapshot; presentation never selects another result.
The regression matrix covers 320×700, 800×1280 and 1280×800 logical pixels,
200% text and reduced motion, with keyboard Spin/acknowledgement and held-key
repeat suppression. Results are recorded after execution below.

## Results — 15 December 2026

- Flutter analysis: no issues. Formatting: changed/new Dart files unchanged
  by the format check. `git diff --check` passed.
- Targeted editor, preparation, management semantics and presentation checks:
  all 12 passed. Latest full Flutter suite: all 192 passed, including process-crash
  fixtures. The three presentation sizes each expose one independent labelled
  winning-ticket live region and preserve exactly one draw through held-key
  repeat and acknowledgement.
- Galaxy profile rehearsal: exit zero, `M5_OPERATOR_PASS` and all tests passed.
  The M6 entry point uses the shared M5 observer at 200% text. It committed ticket
  101, acknowledged it, paused, waited two seconds, explicitly resumed to Running,
  confirmed Stop, and verified one retained result and a cleared session on
  Results. The observer scrolls enlarged controls into view before activation.
  Synthetic authentication and automated taps retain the limitations below.
- Rehearsal cleanup force-stopped and uninstalled only `com.example.ruffle.m5test`
  with success. That rehearsal changed no system display, sound or accessibility
  preferences; the later soak temporarily sets and restores the refresh rate.
- Normal Android release build passed (66,609,294 bytes), SHA-256
  `94c689aeb9edf40bd4c369b6f5fda28fa266fef50370627e8ae8beb7364b5d6e`.
  The existing missing Cupertino font-family warning remains. This build still
  uses the provisional application ID and debug signing configuration; it was
  not installed over the main app and is not the signed pilot delivery.
- Android unit tests: all 10 passed with no failures, errors or skips. Latest
  analysis has no issues; formatting checks passed for the changed M6 Dart files.

Local logs: `.project-setup/m6-qa-analysis.log`, `m6-targeted.log`,
`m6-tests-final.log`, `m6-native-tests.log`, `m6-galaxy-operator.log` and
`m6-normal-release-final.log`. They remain ignored. These results begin WP21;
they do not close WP21, WP22, WP23 or the milestone.

## Acceptance procedure

Use the established SDK/JDK/cache configuration in
[the toolchain baseline](m1-toolchain-baseline.md). Run Flutter analysis and the
relevant Flutter tests, followed by the isolated Galaxy profile rehearsal.
Keep raw logs and synthetic databases under ignored local paths.

The M6 operator fixture reuses M5's guarded profile-only package
`com.example.ruffle.m5test` and synthetic database. Set
`RUFFLE_M5_ISOLATED=1` only for this command; no other isolation flags may be set:

```powershell
flutter drive --no-pub --profile --driver=test_driver/integration_test.dart --target=integration_test/m6_operator_test.dart --dart-define=RUFFLE_M5_CONTROLS_ONLY=true --dart-define=RUFFLE_M5_AUTO_CONTROLS=true --keep-app-running -d <authorised-device>
```

Refuse to overwrite an existing isolated package. On completion, force-stop and
remove only that package, then clear the isolation variable. The fixture changes
text scale inside the Flutter test binding and restores it in `finally`; it does
not change Android's font, accessibility, sound or display preferences. Synthetic
admin setup does not test real credential acceptance, and automated taps do not
establish spoken output, physical touch or headset acceptance.

Before WP22 measurements, record the exact revision, build mode, fixture sizes,
firmware, battery/charging/temperature and 60 Hz display baseline. Restore any
owned display preferences after testing. Release storage/durability evidence
must come from the installed release configuration. A profile rehearsal is not
release acceptance. Never infer backup/transfer exclusions from airplane mode.

Pilot delivery remains blocked until the release uses an agreed application ID
and a retained non-debug signing identity. Do not replace an existing installed
application or signing identity to make an installation test pass. Record
unavailable or deferred checks explicitly and leave their issues open.

## Continued QA work

The operator deferred signing as well as attended TalkBack. The
[pilot runbook](m6-pilot-runbook.md) is a preparation document; these deferrals
do not pass the remaining acceptance gates. The parallel themed-animation
feasibility investigation is separate from this baseline.

WP21's extended narrow-window checks found a 97-pixel horizontal overflow in
registration and Guest roster pagination at 320 logical pixels and 200% text.
Previous/Next now wrap. The extended registration/navigation/recovery/empty/error
tests passed after the fix, including six Play/registration/roster empty/error
checks. Presentation checks at all three sizes also pass
text-contrast and Android touch-target guidelines and keyboard traversal to
Controls after the toolbar hides. Physical TalkBack remains untested.

The new soak fixture uses an imported 100 MiB encrypted MP4, consisting of the
original moving 1280×720 H.264 clip plus an ISO BMFF free box. It does not imply
100 MiB of unique video content. The wheel animates continuously, 1,000 real
draws use the production secure sampler, and short cue requests overlap selected
draws. A bounded histogram records Flutter build/raster/total-span timing at
100-microsecond resolution. Stage-budget exceedances and total-span exceedances
are reported separately; neither alone is a direct count of dropped physical
display frames. Host gfxinfo, sampled PSS/native/graphics memory and thermal
observations complement these measurements. Sampled maximum PSS is not an exact
process peak or an independently attributable decoder allocation budget.

The short harness check completed 1,000 unique draws in 187.208 seconds, with
draw p95 79.486 ms; sampled PSS was 337,994–369,407 KiB. Flutter build p95/p99
upper bounds were 1.8/2.9 ms, raster 2.7/5.8 ms and total span 6.6/11.1 ms.
No build/raster stage exceeded the 60 Hz budget; 26 total spans exceeded it.
These are smoke results, not the separate 30-minute acceptance session.

Release probes compile only through the explicit isolated release flag
`RUFFLE_M6_RELEASE_ISOLATED=1` and refuse execution outside their synthetic test
package. The security probe exercises the production key envelope and encrypted
store, actual encrypted-video rendering/seek, live DB/WAL/temp inspection,
missing/tampered envelope, wrong key, corrupted page and a real force-stop with
an open transaction. Tampering an envelope is not a claim of actual hardware
key permanent-invalidation coverage. The startup probe exercises the actual
application/provider bootstrap with a synthetic admin credential for fixture
setup; its main-to-interactive clock excludes engine/OS launch. Host launch
timings are recorded separately. Probe APKs are not pilot artifacts.

Legacy v4 databases containing guest capacities above 1,000 still fail migration
without deleting encrypted data. [Issue #37](https://github.com/4digit314/Ruffle/issues/37)
owns the pending recovery design. New synthetic-fixture success does not prove
that affected legacy data can be recovered; do not clamp/reset those records.

## Completed 30-minute profile load

The isolated profile APK (46,004,223 bytes), SHA-256
`1bf45709c8620385bd484f397fe2d94f08bffd013041caac59954b7ed327de8f`,
ran the fixture described above for **1,800.129 seconds**, completing 1,000
unique durable draws from a 100,000-ticket pool. First preparation took
344.783 ms. The APK was built from the M6 harness subsequently committed in
`528612c`; the later Guest roster Wrap change does not participate in this run.

| Measurement | Result |
| --- | --- |
| Draw commit p50 / p95 / p99 / max | 64.365 / 82.698 / 95.036 / 117.374 ms |
| Flutter measured frames | 107,785 |
| Build p95 / p99 histogram upper bounds | 1.9 / 2.8 ms |
| Raster p95 / p99 histogram upper bounds | 3.8 / 6.9 ms |
| Total-span p95 / p99 histogram upper bounds | 7.4 / 10.5 ms |
| Build / raster stages over 16.667 ms | 0 / 5 (raster: 0.00464%) |
| Total spans over 16.667 ms | 116 (0.1076%) |
| Fixture PSS, 60 samples | 344,981–397,768 KiB |
| Host dumpsys maximum sampled PSS | 424,083 KiB, includes setup/teardown |
| Kernel resident high-water mark | 405,348 KiB, observed during the latter part of the run; excludes external GPU allocations |
| Host native-heap / graphics PSS maxima | 71,828 / 181,450 KiB, includes setup/teardown |
| Battery temperature | 25.1–25.9 °C across host samples |
| Thermal-service status | 0 throughout host samples |

The tablet was USB powered/charging, AC/wireless charging false, with a 60 Hz
display baseline. Memory rose during warm-up and then stayed near a plateau;
this single fixture does not establish a universal memory bound. Android
gfxinfo saw only 16 activity and 9 platform-view frames, so its jank percentages
do not describe the 30-minute Flutter workload. Use the Flutter measurements
above with their stated limits, rather than treating gfxinfo as a complete
SurfaceFlinger/physical dropped-frame trace. Decoder allocations remain grouped
with other platform graphics memory.

The VM driver and test returned exit zero and “All tests passed”. Teardown also
printed the integration-test plugin-detection warning; this was a Flutter drive
run, not a claimed Android instrumentation result. Existing vendor codec optional
query warnings remained while the functional playback assertions passed.
The supplemental kernel-memory monitor reported a missing process at cleanup;
its successfully captured samples remain usable, but it is not a clean-exit test.
The guarded soak runner itself completed successfully. Both refresh preferences
were verified restored to unset, and the isolated package was verified absent.

Ignored local evidence: `m6-soak-1800-flutter.log`, `m6-soak-1800-host.log`,
`m6-soak-1800-gfxinfo.log` and `m6-soak-kernel-memory.log` under `.project-setup`.

## Installed release storage, recovery and startup

The debug-signed **release-mode** synthetic security APK was 55,893,406 bytes,
SHA-256 `55f374c8b062ed670cf1006f97820f379486ce68cea451faa9984c43136bec1e`.
The startup probe SHA-256 was
`b599cb012deedaf85646d05d7c6f6594014efce37516da0233dbe7a14802b435`.
Both used only `com.example.ruffle.m6release`, min SDK 29 / target 36,
version 0.1.0+1, and the production Android encrypted-storage bridge.
They were built from the harness committed in `528612c` and are not signed
pilot artifacts. `scripts/Test-M6Release.ps1` completed with exit zero:

- A fresh 100,000-ticket pool prepared in 258.790 ms.
- Live database/WAL inspection and a populated/indexed 4 MiB temporary table
  found no fixture plaintext markers or SQLite header in the inspected app
  files; SQLite reported in-memory temporary storage. Inspection is limited to
  app-accessible files/descriptors and the stated markers, not forensic proof
  about system/vendor storage.
- Encrypted-source video rendered a frame and sought past 3.5 seconds.
- Wrong key, missing envelope, native AEAD-tampered envelope and a corrupted
  database page failed closed without replacing the existing bytes. Removing
  the temporary faults restored access. Actual permanent hardware-keystore
  invalidation remains untested.
- Force-stop during a real open transaction rolled back the uncommitted pool
  deletion. Recovery retained exactly one draw, pending ticket 1, a dense
  99,999-ticket remaining pool, identical request retry and readable media.
- Packaged manifest/rules disable backup and exclude cloud/transfer domains.
  With Android Backup Manager enabled, an actual `backupnow` request returned
  **“Backup is not allowed”** for the isolated app. OEM device-to-device transfer
  was not executed. No INTERNET permission was packaged; a physical
  network-unavailable/airplane-mode rehearsal remains a separate pending check.
- Five force-stopped startup launches reached interactive Home in
  195.088 / 120.418 / 116.185 / 119.781 / 150.133 ms from Dart main. The first
  created the normal application database; four reopened it. Host-observed
  Home upper bounds were 1,054 / 729 / 642 / 785 / 727 ms, including launch and
  polling overhead. Android `am start -W` TotalTime was 183–227 ms and does not
  itself establish interactive Home timing.
- Each startup measured ten warm Home-to-Play transitions against 50 synthetic
  events. Per-launch p95/max was 33.939 / 33.938 / 31.553 / 36.011 / 33.746 ms,
  below the 500 ms target. Synthetic credentials only set up the fixture.

The release runner uninstalled only its isolated package; both M6 test packages
were independently verified absent afterward. The main app was never replaced.
The same-version probe replacement does not pass the final signed pilot update
test. Raw release logs and backup attempts remain local under `.project-setup`.

## Remaining M6 gates

WP21 still needs the operator-deferred attended TalkBack rehearsal. WP22 retains
independent release interruption/offline coverage, real hardware-key invalidation,
OEM transfer behaviour and separately attributed decoder-memory evidence; M5's
passing interruption runs remain supporting profile evidence. WP23 has a prepared
runbook but remains blocked on WP21/WP22, an agreed application ID, signing and a
version-to-version preservation rehearsal. No issue or milestone is closed by
these results. iOS remains in the project scope and unvalidated in this batch.
