# M6 Android pilot validation

Started 15 December 2026 against merged M5 revision `3b0bddf`, on branch
`codex/m6-android-pilot`. The requested milestone is recorded in the repository
as **RUFLE-M6**. This batch is Android only. The Samsung Galaxy Tab S10+,
Android 16, is connected through authorised ADB. iOS acceptance
remains a separate, unpassed project gate.

Review follow-up: [code/documentation findings](m6-pr42-review.md).
The [main integration record](m6-main-integration.md) covers conflict resolution
and combined-source checks. Earlier Galaxy evidence retains its original
runtime/artifact; no new combined-build device acceptance is inferred.
PR #42 remains draft/unmerged.

## Work sequence and evidence

| Package | Current work | Exit evidence still required |
| --- | --- | --- |
| [WP21 / #21](https://github.com/4digit314/Ruffle/issues/21) | Accepted on 17 December: automated matrix and attended touch/physical-keyboard/form retest pass | None for scoped Android WP21; TalkBack removed, iOS remains separate |
| [WP22 / #22](https://github.com/4digit314/Ruffle/issues/22) | AC10/AC13/AC16 and M01–M12 pass; M09 credits accepted #21; restart/Bluetooth defects retested | Operator-deferred M13, decoder-budget review and further worst-case checks; AC12/overall acceptance remain open |
| [WP23 / #23](https://github.com/4digit314/Ruffle/issues/23) | Runbook, verified manual-test manifest and operator handover preparation complete; isolated versioned update supports procedure | #22 acceptance; deferred stable identity/signing; final pilot artifact/manifest, final update preservation and operator acceptance |

## Current reconciled WP22 status — 17 December 2026

M01–M12 pass; M09 credits #21's accepted 200% text/touch/physical-keyboard
rehearsal on 8b08415, without claiming a new ordinary-device run on 0e2f771.
M01 records two saved synthetic guests before first Play on tickets 101–110,
three prizes; M02 records explicit Home still selection/restoration and normal
Winter glow Pause/reveal freeze with Resume/acknowledgement restoring motion.
Scoped AC10, AC13 and AC16 pass. AC13 combines the release audio-focus/lifecycle
matrix and M04–M08/M10, retaining the supported-owned restoration/API 36 limits.
M13 is explicitly operator-deferred because no disposable destination is
available; Not run, not waived. AC12 stays open with decoder-budget review and
further worst-case automated checks deferred. Signing is deferred under #23.
WP23's runbook/manifest/handover preparation is complete; final pilot delivery,
update acceptance and operator sign-off remain pending. #22/#23 remain Blocked.
TalkBack is removed; iOS and parallel animation work remain separate.
The dated evidence below retains its original build, method and limitations.

On 15 December, the operator additionally deferred the decoder-budget review
and further worst-case automated checks for #22, and requested a default theme
animation plus an ordinary local app deployment for manual testing. AC12 stays
open with these deferrals recorded on the issue/board. Signing remains deferred;
TalkBack was subsequently removed from scope on 16 December. The parallel
animation feasibility research stays separate.

The operator explicitly deferred attended TalkBack on 15 December, then removed
it from app requirements and acceptance gates on 16 December. It is not a pending
M6 requirement. Existing semantic labels and the other accessibility requirements
remain in place; no TalkBack validation pass is claimed.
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

On 15 December, the operator deferred signing as well as attended TalkBack;
the TalkBack requirement was removed on 16 December. The
[pilot runbook](m6-pilot-runbook.md) is a preparation document; these deferrals
do not pass the remaining acceptance gates. The parallel themed-animation
feasibility investigation is separate from this baseline.

WP21's extended narrow-window checks found a 97-pixel horizontal overflow in
registration and Guest roster pagination at 320 logical pixels and 200% text.
Previous/Next now wrap. The extended registration/navigation/recovery/empty/error
tests passed after the fix, including six Play/registration/roster empty/error
checks. Presentation checks at all three sizes also pass
text-contrast and Android touch-target guidelines and keyboard traversal to
Controls after the toolbar hides. Physical TalkBack was not tested and is no
longer required following the 16 December scope change.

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
  invalidation was not covered by that earlier probe; the continuation below
  adds real usage-count invalidation without changing device credentials.
- Force-stop during a real open transaction rolled back the uncommitted pool
  deletion. Recovery retained exactly one draw, pending ticket 1, a dense
  99,999-ticket remaining pool, identical request retry and readable media.
- Packaged manifest/rules disable backup and exclude cloud/transfer domains.
  With Android Backup Manager enabled, an actual `backupnow` request returned
  **“Backup is not allowed”** for the isolated app. OEM device-to-device transfer
  was not executed. No INTERNET permission was packaged; a physical
  network-unavailable rehearsal was not covered by that earlier probe; the
  continuation below adds a disconnected-network release rehearsal.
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

## Remaining M6 gates — historical, 15 December 2026

WP21 still needs recorded hands-on controls and enlarged-text rehearsal. Following
the continuation below, WP22 retains attended release split-screen, secure screen
lock/unlock and physical Bluetooth-disconnect checks, OEM transfer behaviour and
review of the decoder memory budget. M5's passing attended interruption runs
remain supporting profile evidence. The memory comparison is an incremental
player/decoder estimate at 720p and 1080p, not a vendor allocator breakdown.
The maximum-resolution result below still needs an explicit budget review.
WP23 has a prepared
runbook but remains blocked on WP21/WP22, an agreed application ID, signing and a
version-to-version preservation rehearsal. No issue or milestone is closed by
these results. iOS remains in the project scope and unvalidated in this batch.

## Automated release continuation — 15 December 2026

The 15 December #22 batch kept signing and attended TalkBack deferred; TalkBack
was removed from requirements on 16 December. Its native
test control is compiled only when `RUFFLE_M6_RELEASE_ISOLATED=1`, checks the
exact isolated application ID, and is absent from the ordinary release source
set. It never changes device credentials or another application's Keystore.

`tool/m6_runtime_probe.dart` runs the real application/provider/lifecycle stack
in release mode without a Flutter test binding. It activates production button
callbacks, while the host runner sends real Android rotation, Home and Back
actions. It requires zero physical networks and a host-verified absence of any
system default network, verifies DND remains ungranted,
and compares restored window capabilities with their captured values. Its
fixture uses synthetic event/ticket data; it does not claim physical touch or
spoken-control acceptance. A deliberately malformed Ready video is inserted
only by the fixture to reach the native parser-error/fallback path; this does
not claim production import validation accepts malformed MP4s.

`tool/m6_invalidation_probe.dart` installs a fresh isolated production-named
envelope alias with a two-operation usage limit. Production envelope write/read
consume the two uses. The retained Android Keystore key must then throw
`KeyPermanentlyInvalidatedException`; two database reopen attempts must fail
without changing database or envelope bytes. This is usage-count invalidation,
not a test that changes the device's lock credentials or biometric enrolment.
The production adapter subsequently follows its missing-alias path; the native
retained-key check establishes the actual permanent-invalidation exception.
The ordinary application bootstrap and its Retry button must also remain on
the explicit key-unavailable screen with both protected files unchanged.

The guarded `scripts/Test-M6Runtime.ps1` requires USB ADB and absent isolated
packages. It captures Wi-Fi/mobile-data/airplane/rotation state, temporarily
disables connectivity, and restores and verifies the captured radio and rotation
preferences in `finally`. It does not change airplane mode, Bluetooth, system
volume, accessibility services or signing. Results are recorded after execution.

The initial isolated launch preflight exposed release shrinking of the reflected
control entry point. The test-only class now has an explicit Keep annotation.
The initial offline attempt also stopped before acceptance work because it
counted a tracked VPN overlay without underlying networks. Both attempts cleaned
up their isolated package; the offline runner verified original radio/rotation
state restored. These failed attempts are not passing acceptance evidence.

The corrected offline condition leaves the VPN untouched. Android's
[`getAllNetworks` reference](https://developer.android.com/reference/android/net/ConnectivityManager#getAllNetworks())
describes tracked network objects, so a raw object count is insufficient here.
The native probe excludes VPN overlays from its physical-network count, and the
host independently requires `Active default network: none` before and after
the rehearsal. Raw connectivity dumps remain local and are not published.

Three video-on/disposed comparisons record separate native-heap and graphics
PSS summaries with a bundled 1280×720 video, avoiding an encrypted-media read
cache in that comparison. These are incremental whole-player/decoder estimates,
not exact attribution of every vendor codec or GPU allocation. The earlier
encrypted-media soak remains the sustained-load evidence.

For the maximum-resolution comparison, run
`python tool/generate_m6_video_fixture.py <installed-ffmpeg>` and build
`flutter build apk --release --no-pub --target=.project-setup/m6-1080p/main.dart`
with `RUFFLE_M6_RELEASE_ISOLATED=1`. The generator scales the original CC0 clip
to 1920×1080 H.264, verifies a full decode, and writes the synthetic fixture and
entry point only under ignored `.project-setup/m6-1080p`. It calls the same
runtime probe with 20 cycles. Embedding this large fixture using a Dart define
exceeded Windows' command-line limit; the generated source avoids that limit.
Run the host script with the saved isolated runtime/invalidation APKs and
`-LogPrefix m6-1080` to keep these logs separate from the bundled-video run.
Neither fixture generation nor this baseline decoder test evaluates themed
animations or changes the parallel research scope.

### Continuation results

`Test-M6Runtime.ps1` completed with exit zero. The ordinary application and
production Android key adapter ran in the isolated release configuration:

- With Wi-Fi/mobile data disabled, the host verified no system default network
  before and after the rehearsal; the app verified zero physical networks.
  A seeded synthetic event, two-ticket pool and background video worked offline.
- Pause remained Paused for two seconds, then explicitly resumed. Real Android
  audio-focus arbitration also paused the presentation; releasing the competing
  request did not auto-resume it. The request used negligible app-local cue gain
  and did not alter system volume or Bluetooth routing.
- Real portrait/landscape rotation, Home/background/return and Back confirmation
  followed by Cancel preserved the original pending ticket/draw identity and
  exactly one result. Home closed and reopened the encrypted database; it
  required explicit Resume. Stop cleared the lease and retained Results.
- A separate malformed-video run reached native parser failure, showed the
  bundled still, allowed one draw, and retained that same winner through Stop.
  The two synthetic runs each have one draw; the overall database has two.
- Brightness, keep-awake, orientation and immersive capabilities matched their
  captured values after Stop. DND stayed ungranted and its filter unchanged.
  No Flutter framework error was captured by the probe.
- A fresh installation exhausted the two-use Android Keystore key. The retained
  handle raised `KeyPermanentlyInvalidatedException`. Two production-store reopen
  attempts returned key-unavailable with identical database/envelope hashes.
  The real bootstrap displayed “Secure storage unavailable” and the explicit
  existing-data-not-replaced message; its Retry also preserved both files.
- Cleanup independently verified both M6/M5 isolated packages absent, Wi-Fi
  restored to its enabled-in-airplane-mode state, mobile-data preference enabled,
  airplane mode unchanged, user rotation free and both refresh preferences unset.
  No main application was installed, replaced, cleared or removed.

| Probe APK | Bytes | SHA-256 |
| --- | ---: | --- |
| Runtime/offline | 66,773,138 | `383db6fa7d9f4ad467791ae05c24c9a29263ea668a15711e3ef2576efcd7e819` |
| Key invalidation/bootstrap | 66,248,850 | `3800c108f7f4ee454dfab601e04e457172e95096b1899206094bc41934edfa8a` |

These are debug-signed release-mode probes, min SDK 29 / target 36, version
0.1.0+1, built from the continuation sources in this PR after `f680e8f`.
They are not pilot artifacts. The memory comparison ran at the unchanged,
system-selected 120 Hz display rate, USB charging, battery temperature 23.0 °C;
do not compare it directly with the earlier 60 Hz encrypted-media soak.

All memory values below are KiB. Pairs are **video on / player disposed**, each
sample taken after three seconds in that phase:

| Cycle | Whole-process PSS | Native heap PSS | Graphics PSS | On-minus-off native + graphics |
| --- | --- | --- | --- | ---: |
| 0 | 284,961 / 275,030 | 49,416 / 47,524 | 168,858 / 159,040 | 11,710 |
| 1 | 313,200 / 275,852 | 48,032 / 48,084 | 188,887 / 159,040 | 29,795 |
| 2 | 320,072 / 290,043 | 48,244 / 48,248 | 198,513 / 168,784 | 29,725 |

This provides an observed 11,710–29,795 KiB incremental native/graphics estimate
for the bundled 720p player/decoder path, separate from the encrypted read-cache
budget. Retained video-off memory rose between these few samples; they do not
establish convergence, a leak, or a maximum-resolution decoder budget. The
30-minute plateau remains the sustained 720p encrypted-load evidence. The
following longer 1080p comparison supplements these early samples; explicit
decoder-budget review remains open under AC12.

Continuation analysis has no issues. Five targeted lifecycle/platform/media
ownership/presentation tests and all 10 Android unit tests pass (zero failures
or errors). The earlier full Flutter suite result remains 192 passed. The
arm64-only ordinary build attempt was rejected by the strict lock state for the
configured ABI set; dependency locks were not changed. The standard all-ABI
ordinary release build subsequently passed (66,609,294 bytes, SHA-256
`e6f66df57dd892a2c17c1007581ea524a633a8c014e782dfe9a610cfadf903df`).
Scanning its compiled DEX payloads found no `ruffle/m6_test` channel; the same
check found that channel in the isolated runtime probe. The ordinary APK was
not installed over the main app. Raw process/connectivity/display/battery
logs remain ignored and local under `.project-setup/m6-*`.

### Maximum-resolution decoder comparison

The generated 1920×1080 H.264 fixture is 1,421,319 bytes, eight seconds, SHA-256
`9621ac07ce280d557fbace2894aef9aff4f4a066b9d95459f36b78bc9cb26ee3`.
It is stored as encrypted media chunks and rendered through the production
reader/decoder path. The probe APK is 72,409,234 bytes, SHA-256
`adced50fa5b7bcc0ac513f2c2175e9d0c089a70fff4652db1eaa1df6932de745`.
The device remained at its system-selected 120 Hz, USB charging, initial battery
temperature 22.8 °C. Each of 20 cycles samples after three seconds playing and
three seconds with the player disposed. This is a decoder churn comparison,
not another 30-minute frame/thermal soak.

All values are KiB, pairs **video on / player disposed**:

| Cycle | Whole-process PSS | Native heap PSS | Graphics PSS | On-minus-off native + graphics |
| --- | --- | --- | --- | ---: |
| 0 | 324,619 / 302,789 | 51,032 / 50,012 | 190,360 / 169,610 | 21,770 |
| 5 | 367,888 / 317,801 | 50,752 / 50,628 | 224,551 / 174,722 | 49,953 |
| 10 | 369,112 / 317,200 | 50,716 / 50,700 | 226,948 / 176,774 | 50,190 |
| 15 | 370,827 / 320,473 | 50,696 / 50,696 | 226,948 / 176,774 | 50,174 |
| 19 | 367,500 / 317,461 | 50,568 / 50,568 | 226,637 / 176,774 | 49,863 |

Across all samples, whole-process PSS was 324,619–375,822 KiB playing and
301,752–324,739 KiB disposed. After the first cycle, native/graphics paired
differences were 49,196–50,856 KiB (48.0–49.7 MiB). Disposed graphics reached
176,774 KiB at cycle 7 and stayed exactly there through cycle 19; native heap
also stayed bounded. Whole-process PSS fluctuated rather than increasing on
every cycle. No unbounded growth was observed within these 20 cycles; this
finite test does not prove absence of leaks.

The paired difference estimates incremental player/decoder native and graphics
costs; it cannot assign every vendor/GPU buffer or retained Flutter surface.
The encrypted source cache is separate (configured bound 8 MiB), and this
fixture is only 1.36 MiB. Maximum resolution and the earlier 100 MiB load are
covered by separate fixtures, not a combined 1080p/100 MiB/60-second workload.
An explicit decoder-budget review and any resulting representative worst-case
fixture remain open; the measurements do not silently establish a new approved
memory limit or close AC12.

The 1080p host run exited zero, including the complete offline/lifecycle/fallback
matrix and a repeated passing fresh-install key-invalidation/bootstrap check.
Both isolated test packages were absent after cleanup, and original radio and
rotation preferences were verified restored. Final Dart probe analysis has no
issues; Python and PowerShell parse checks pass.

## Default theme and ordinary manual-test deployment

At the operator's request, source revision `1630572fb9242261e046ada037e6ffb81284806e`
adds the original bundled **Winter glow** code animation. It is the fallback
for unassigned Home/event backgrounds and is selectable in the existing media
picker. Explicit assigned media is respected. The scene uses bounded procedural
painting, with no imported media, decoder or new dependency. Pause, winner reveal,
app/system reduced motion and disabled ticker mode freeze its animation.
It remains separate from the parallel theme-animation feasibility investigation.

Automated validation covered 194 Flutter tests: the full run passed 191, with
three child-process crash tests initially failing because Flutter was absent
from PATH. All three passed when rerun with `RUFFLE_FLUTTER_COMMAND` set to the
local SDK. An initial new widget fixture stalled on database I/O under the fake
clock; its setup now uses `tester.runAsync`. Final analysis has no issues, and
both new animation/default-media tests pass again after the final visual spacing
adjustment. A concurrent test attempt hit Windows' loaded native-library lock;
its sequential rerun passed. The ordinary all-ABI release build passes with the
previously recorded Cupertino font warning. No further decoder-budget or
worst-case acceptance run was performed after the operator deferred those checks.

Manual-test artifact: 66,674,890 bytes, SHA-256
`e6423da04dc0ceb80790afde8031993e62f7781898c8e152d3b1f63870bad0cc`,
version 0.1.0+1, provisional package `com.example.ruffle`, existing debug signing.
Compiled DEX excludes the M6 control channel. The APK remains local at
`.project-setup/m6-winter-manual-release.apk`.

Following those automated checks, ADB installed the ordinary app and launched
its real main entry point on the Galaxy. The final install used `install -r`;
no storage clear or uninstall was used. The app is the resumed foreground
activity, Home visibly renders Winter glow, and the fresh process log has no
fatal/Flutter error markers. It is left installed and open for the operator's
manual rehearsal. Existing test/research packages were untouched. Screenshot
and raw process logs remain ignored and local. This deployment is not final
signed pilot delivery or a version-to-version update-preservation acceptance.
Signing, decoder-budget review and further worst-case checks stay explicitly
deferred, with remaining attended/OEM acceptance open on #22. TalkBack was
removed from app requirements on 16 December and is no longer an acceptance gate.

## Requirements/status review — 16 December 2026

The operator removed TalkBack from app requirements altogether. WP21, shared
AC15, the technical design, implementation/project plans and runbook reflect
this authorised scope change. Existing semantic labels remain; historical
TalkBack observations and optional legacy probes are not acceptance requirements.
VoiceOver remains an iOS requirement; this Android batch does not validate it.

GitHub is the operator-designated source of test status. Both the GitHub
connector and a direct API read of #22 showed all 13 manual result fields blank,
all manual checkboxes unchecked and zero comments (last issue update
15 December 2026, 17:14 UTC, before this scope update). No reported manual
failure is therefore available to reproduce or fix, and none is marked passed.
The existing manual checklist stays open. Signing, decoder-budget review and
further worst-case automated checks remain explicitly deferred.

This documentation/requirements-only revision passes Flutter analysis with no
issues, project-manifest JSON validation (26 work items, TalkBack absent from
work summaries/acceptance text and iOS VoiceOver retained), and `git diff --check`.
Runtime code and the installed manual-test APK are unchanged by this revision.

## Versioned update rehearsal — 16 December 2026

The remaining #23 installation/update work can be rehearsed while final signing
stays deferred. `tool/m6_update_probe.dart` uses the real Ruffle bootstrap,
production encrypted store/key adapter and presentation stack inside the
guarded `com.example.ruffle.m6release` package. Synthetic administrator
authentication provisions a small fixture: one event, ten tickets, three prizes,
two guests, an encrypted original bundled PNG, saved media/settings, one
acknowledged result and a second unacknowledged winner. It explicitly Stops
before the update, preserving that pending winner and releasing owned window
settings. Both builds use the same source/schema with different fixture stages
and version codes. This does not test an historical release migration or updating
during an active presentation. Direct synthetic provisioning bypasses media
import validation, and synthetic authentication does not pass credential UX.

Build two ordinary all-ABI release-mode probe APKs with
`RUFFLE_M6_RELEASE_ISOLATED=1` and `--target=tool/m6_update_probe.dart`:

| APK | Flutter build arguments | Saved local artifact |
| --- | --- | --- |
| Old | `--build-number=1 --dart-define=RUFFLE_M6_UPDATE_STAGE=seed` | `.project-setup/m6-update-v1.apk` |
| New | `--build-number=2 --dart-define=RUFFLE_M6_UPDATE_STAGE=verify` | `.project-setup/m6-update-v2.apk` |

Both use `flutter build apk --release --no-pub`; strict dependency locks and the
existing debug signing configuration are retained. Clear the isolation flag
after building. Invoke `scripts/Test-M6Update.ps1` with local `-Adb`, `-Aapt`,
`-ApkSigner`, `-OldApk` and `-NewApk` paths. It requires the exact isolated ID,
versions 1 → 2, valid matching certificates, one authorised device and an absent
isolated test package. The runner installs v1, waits for the seeded checkpoint,
force-stops it, replaces it using `install -r` with no intermediate uninstall or
clear-data, verifies installed version 2, and repeats verification after a cold
relaunch. It removes only the owned isolated package afterwards and checks the
ordinary Ruffle base-APK hash is unchanged. If ordinary Ruffle was initially
foreground, it is returned to the foreground. Research packages are not targeted.

The verification compares ordered event/range/guest/media/settings/run/pool/draw
and idempotency records, encrypted-media content hash, frozen snapshot and key
envelope hash with the pre-update checkpoint. Resume must reuse the existing
run, display the same pending result and load the encrypted image; Stop must
retain the same logical records. The checkpoint, APKs and process logs remain
ignored local synthetic fixtures. This is a small update smoke test, with no
decoder-budget or worst-case load measurement. Final stable-identity/signing
and versioned pilot acceptance remain deferred under #23.

### Update rehearsal result

The installed release-mode rehearsal passes on the Galaxy Tab S10+
(SM-X826B), Android 16, on 16 December 2026. Version 1 seeds two guests, two
durable draws from ten tickets, eight remaining tickets and one pending winner.
Version 2 passes the exact ordered-record/hash comparison, resumes the same run
and pending result, loads its encrypted image and Stops without changing those
records. A separate cold process repeats the same verification successfully.
The host verifies installed version codes, valid matching signing certificates,
and absence of the isolated package after cleanup. The ordinary package was
absent before and after the isolated run; no research package was targeted.

| Artifact | Bytes | SHA-256 |
| --- | ---: | --- |
| Version 1 / seed | 66855118 | `43e7f4a6bb9ec45371eceb1f612d0e10c8c002085304951a2b15138112f2ca00` |
| Version 2 / verify | 66773202 | `a52b57fcadcbbbdbb5c6ca6a6f6436464ad3fefc3130abbceda73daff0fe7fb3` |

Flutter analysis reports no issues; both ordinary all-ABI release probe builds,
PowerShell parse check and the installed update/cold-relaunch run pass. The
observer handles Flutter's ResizeImage wrapper around MemoryImage; its initial
direct-provider check timed out after the data-preservation comparisons passed.
The corrected device run above is the acceptance evidence. The fixture also
reauthenticates its inspector after Play intentionally locks Admin. No app defect
or manual-test pass is inferred from these probe corrections.

Local logs, artifact metadata and synthetic checkpoints remain ignored. No
schema/history migration, media-import validation, physical credential rehearsal,
final signing, decoder-budget review or worst-case load acceptance is claimed.
#23 remains open for stable identity/signing, #21/#22 acceptance and the final
pilot installation/update and operator handover.

### Manual-test installation refreshed — 16 December 2026

The ordinary `com.example.ruffle` package was absent at the start of this
rehearsal. After the isolated test cleanup, the previously verified Winter glow
manual artifact (source `1630572`, version 0.1.0+1, 66,674,890 bytes,
SHA-256 `e6423da04dc0ceb80790afde8031993e62f7781898c8e152d3b1f63870bad0cc`)
was installed with `install -r` and launched successfully. The installed base-APK
hash matches the artifact; the fresh process has no fatal/Flutter startup markers.
A local screenshot confirms Home and Winter glow are visible. No ordinary-app
uninstall or data clear was performed; this does not establish recovery of any
prior records from the absent installation. The manual results in #22 remain
blank and unchecked at review. Research packages were not targeted.

## Attended WP21 findings and form improvements — 17 December 2026

The operator recorded A/B passes and [physical-keyboard findings on #21](https://github.com/4digit314/Ruffle/issues/21#issuecomment-7789878010).
A follow-up confirmed Pause/Stop were already visible when Controls was activated;
Controls reveals the toolbar and does not open a separate dialog. Its Enter/Space
activation with the toolbar hidden is now explicitly tested.

Escape doing nothing is a reproduced focus defect. Before any button receives
focus, no descendant routes key events through the presentation shortcut. The new
initial-Escape regression fails at all three screen sizes on the old code.
Commit `512b3bb` adds an autofocus target inside the shortcut subtree, skipped by
Tab traversal. Escape now opens the approved **Stop presentation?** confirmation;
it is not a Pause dialog. Cancel preserves the committed ticket and draw count.
Regressions also traverse to Cancel with Tab/Enter, protect held-key activation,
and reveal hidden controls with both Space and Enter.

The operator additionally requested event form improvements. Commit `8b08415`
adds a calendar picker beside Date and a 24-hour time dropdown with 48 choices
from 00:00 through 23:30. Manual entry remains available for existing values.
Picker choices invalidate the previously selected DST occurrence and mark the
draft dirty; cancelling the calendar preserves the date and dirty state. The
calendar starts with the valid entered date or today in the selected event zone
(device date only when that zone is not yet valid).

Country/city are optional metadata excluded from form, domain and create/edit
service validation. Values are still trimmed and country text is uppercased;
blank values persist as empty strings in the existing schema. Event names,
organiser, date/time/zone, DST choices, ticket and capacity/prize validation remain
enforced. No database migration or runtime dependency is introduced. The technical
design records this operator-approved rule change.

### Combined validation and deployment

- Flutter analysis: no issues.
- All 29 targeted tests pass: event editor, draft, encrypted event service,
  event time, management accessibility, presentation, lifecycle, empty/error and
  Winter glow. The picker tests cover 320×700 and 1280×800 at 200% text, all
  48 time options, selection/cancellation and blank-location save. Encrypted
  service tests cover blank create/reload and free-form location update/reload.
- Standard all-ABI ordinary release build passes, retaining the existing
  provisional identity/debug certificate. No CI dispatched.
- Source `8b08415994691b2c8052831280c6f362eb7518ea`, version 0.1.0+1,
  67,117,422 bytes, SHA-256
  `688e9535aee4df3d1fd165b7cd9b950477803c68f05504022e24c4079d10806c`.
- APK identity and valid matching old/new certificate checked before `install -r`.
  The existing ordinary app was present and its previous checksum was verified.
  No uninstall, data clear or signing change was used. Installed base-APK hash
  matches the new artifact; launch succeeds with no fatal/Flutter startup markers.
  This is a same-version manual-test replacement, not final pilot update acceptance.
- Other test/research packages are untouched. System font scale is still 2.0 for
  the focused retest; the original 1.0 is captured locally for restoration after
  completion. No ordinary database or guest records are extracted/published.

The focused attended retest now covers the new form with blank location,
Escape before Tab and with a pending winner, hidden Controls via Enter/Space,
and keyboard completion with three distinct tickets retained in order.
Those results are pending: C/D, #21/AC15 and overall M6 are not marked passed.
The earlier A/B evidence is retained. Signing, decoder-budget review and further
worst-case automated checks remain deferred. TalkBack is removed from requirements;
iOS acceptance and parallel theme-animation research remain separate.


## WP21 acceptance — 17 December 2026

After deployment of source `8b08415`, the operator confirmed in this session:
**“All steps worked.”** This answers the four focused retest steps: calendar and
half-hour time selection with blank country/city saving; Escape before Tab and
with a pending winner followed by safe Cancel; hidden Controls revealed with
both Space and Enter; and physical-keyboard completion with three distinct
results in order, persistence after reopening and visible focus. Raw winning
ticket values were not supplied and are not invented here.

Together with the recorded A/B passes, the clean analysis, 29 targeted tests,
three-size before/after Escape regression and installed release evidence above,
this completes scoped Android WP21/AC15. #21 can be closed and its board item
marked Done. The installed artifact is unchanged from the recorded combined
build; no new runtime change or test run is needed for this evidence update.

The Galaxy system font setting was restored from 2.0 to the captured original
1.0 (100%) and read back successfully. The restoration record remains local and
ignored. No app data was cleared or extracted. PR #42 remains draft and unmerged.
This does not complete #22, #23, iOS acceptance or M6. Signing, decoder-budget
review and further worst-case automated checks remain deferred. TalkBack remains
removed from requirements; parallel animation research remains separate.


## WP22 restart ownership correction — 17 December 2026

The operator reported **Secure storage unavailable** when reopening the ordinary
Galaxy app. Read-only inspection showed the more specific **Secure storage is
busy. Try again.** The activity/Flutter engine had been recreated in the same
Android process. The Dart port-name ownership registration could survive the
engine that owned it, rejecting subsequent database opens.

Source `f5283042d14a4ee92ae5ee0f8d9ad9dd6fe4ed64` ties Android's canonical-path
ownership lease to its Flutter engine. Normal close releases the matching opaque
token; engine destruction/restart releases only that engine's leases. Live
owners still block other opens. Host adapters retain cross-isolate exclusion.
The worker factory is separate from the ownership closure so a ReceivePort is
never accidentally sent to the database isolate. Key custody, cipher and schema
are unchanged; no timeout-based owner eviction or data reset is introduced.

Validation: clean Flutter analysis; all 28 targeted storage, key-invalidation,
platform, application-bootstrap and presentation-lifecycle tests pass. The final
ownership platform-contract test also passes in the separate three-test adapter
run. All 15 native JVM tests pass, including five new lease tests: duplicate/live
owner rejection, matching close, foreign/stale release rejection, engine teardown
isolation and late old-engine release after replacement. Native tests use
`testDebugUnitTest`; the release-unit-test task does not exist. An initial offline
run lacked a locked plugin test dependency; the normal dependency-resolving run
passed without changing locks. No CI dispatched.

Ordinary release deployment and same-process engine-recreation verification are
recorded below once complete. Attended secure-lock/split-screen/Bluetooth checks
remain pending. OEM transfer is Not run because the operator has no disposable
destination. Signing, decoder-budget review and further worst-case checks remain
deferred. TalkBack is removed from requirements. Parallel animation research is
separate. #22, #23 and M6 remain open.


### Ordinary release deployment and restart verification

The standard all-ABI release build passes. APK source is `f528304`, version
0.1.0+1, 67,117,422 bytes, SHA-256 `deed3859bb5c438fa9b07e6b847790caaaccfadf7eb176aa6e6645ae96743474`. The package/version and
matching valid old/new certificate were checked before `install -r`; the existing
ordinary APK matched the recorded previous artifact. The new installed base-APK
hash matches. Compiled DEX includes the production ownership channel and excludes
`ruffle/m6_test`. The provisional ID/debug signing is retained.

Home renders successfully after the update. Three subsequent Android Back →
launcher-start cycles all keep the **same Linux process**, with three activity
window detachments and four distinct activity/view instances in local logs.
Each WARM activity launch returns to Home, visually verified in all three
screenshots, with no storage-error screen or fatal/unhandled markers in the
captured process log. No force-stop was used for these regression cycles.

No ordinary app uninstall/data clear, key mutation or database extraction was
performed. Existing-record/pending-result confirmation by the operator remains
part of the attended rehearsal; Home alone is not claimed as that evidence.
The ordinary app is left open on Home. System settings and research packages
were untouched. Raw screenshots/logs and deployment checks are local ignored
artifacts. #22 remains In progress for the attended checks and residual gates.


## WP22 operator restart acceptance and resumed rehearsal — 17 December 2026

The operator confirmed: **“App restarts fine now and saved events/results are
visible.”** The restart defect retest and visibility of existing records pass
on source `f528304`; this does not assert a pending winner survived the remaining
secure-lock/split-screen/Bluetooth checks. The installed base-APK SHA-256 was
read back again and matches `deed3859bb5c438fa9b07e6b847790caaaccfadf7eb176aa6e6645ae96743474`.
No code change, reinstall or test rerun is needed for this evidence update.

Read-only rehearsal baseline: font scale 1.0, automatic rotation enabled, user
rotation 0, DND 0/off, brightness 28 with automatic brightness enabled and screen
timeout 600,000 ms. No settings or app data were changed. Attended instructions
cover one unacknowledged reference winner across secure lock/unlock,
split-screen/resize/rotation, physical Bluetooth disconnect and Home/Back Cancel;
then Stop/restoration and ordered completion/reopen. The original #22 checklist
retains remaining theme, denied-DND and reduced-motion observations. #21's earlier
accepted evidence is attributed separately, not relabelled as a new #22 run.

GitHub #22 is updated with the operator confirmation, current artifact and M13
**Not run: no disposable destination device**. Its board status remains In
progress for the attended evidence. Signing, decoder-budget review and further
worst-case automated checks remain deferred. TalkBack is removed from
requirements; parallel animation research is separate. AC12/AC13, #22, #23 and
M6 remain open. No new passing manual result is inferred while awaiting rehearsal.


## WP22 M04, M05 and M07 device evidence — 17 December 2026

Ordinary installed release source `f528304`, synthetic T3 (tickets 1–10, three prizes): reference winner **2**, **1 of 3 draws**, **two prizes remaining**, still unacknowledged.

- **M04 Pass:** secure lock observed; operator unlocked without Resume/Acknowledge. Recovery required explicit Resume and retained ticket/count before and after Resume.
- **M05 Pass:** real Android split-screen, divider resize, portrait OS rotation and return to full-screen landscape retained readable controls and the same winner/count. Host operated actual OS controls. Original automatic rotation restored and verified.
- **M07 Pass:** sustained Home/background return required Resume; Android Back showed “Stop presentation?” and Cancel preserved the same pending winner/count.

Checklist fields updated. M06 physical Bluetooth disconnect/reconnect is next and remains unpassed. No Acknowledge, additional Spin, Stop, reinstall or data reset was performed. Raw device screenshots remain ignored local artifacts; split-screen images include another app and are not published.

#22 remains In progress; AC12/AC13 and overall acceptance stay open. Signing, decoder-budget review and further worst-case automated checks remain deferred. TalkBack is removed from requirements; parallel animation research remains separate. OEM transfer remains Not run (no destination).


## WP22 M06 Bluetooth interruption correction — 17 December 2026

The operator physically disconnected the connected Bluetooth device while T3
remained foreground with unacknowledged ticket 2, 1/3 draws and two prizes left.
The winner/count survived, but Pause/Acknowledge remained available: the app did
not enter the required explicit-Resume state. M06 is failed pending retest.
The operator reconnected and could not confirm hearing the original winner cue;
audibility is unconfirmed, not passed.

Android's interruption handler suppressed notifications when both video handle
and short celebration cue were absent. This happens in the default Winter glow
presentation after the sound has finished. Remove that early return: route loss
still releases native media/audio focus and forwards pause to Dart. The Dart
handler exists only during presentation; it preserves the durable result and
requires explicit Resume. No Bluetooth adapter control, system volume override,
draw or persistence rule changes.

The widget regression sends duplicate native interruption messages with a pending
second winner at three window sizes and 200% text. It checks an unchanged two-result count and pending
winner ticket, visible winner, no Acknowledge while paused, guidance and explicit
Resume back to the same winner. The existing window-platform fake is necessary
for Resume; the new sequence follows the earlier keyboard/timer sequence so the
independent timer assertions retain their baseline. Final targeted Flutter run:
all seven tests pass; source/test/integration Flutter analysis is clean. The first
whole-checkout analysis attempt stalled and was cancelled without a result.
Native tests, release build, update-only deployment and physical retest are
recorded below when complete. No new device pass is inferred from host tests.

#22 remains In progress; signing, decoder-budget review and further worst-case
automated checks remain deferred. TalkBack is removed from requirements. Parallel
animation research stays separate; OEM transfer remains Not run.


### Bluetooth-fix release validation and deployment

All 15 Android JVM tests pass (zero failures/errors). The normal all-ABI release
build passes in 240.5 seconds. Installed source `0e2f771ae590af77ff5b9ad5ca48dc538063af09`, version 0.1.0+1,
67,117,422 bytes, SHA-256 `f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`. The package/version, matching valid old/new
certificate, absence of the M6 control channel and presence of the production
ownership channel were checked before replacement. The installed prior base APK
matched the recorded restart-fixed artifact. `install -r` succeeded; the new
installed base checksum matches. No ordinary uninstall, data clear, key mutation,
database extraction, research-package change or signing change was performed.

Home renders; Play lists the existing T3 and both earlier completed raffles.
The operator confirmed the preflight Test app sound was audible through the
reconnected Bluetooth device. Resuming T3 displays the original unacknowledged
ticket 2, 1/3 draws and two prizes remaining. This demonstrates pending-result
preservation through this replacement; it is not a new version-code migration.
Physical disconnect/reconnect retest remains pending at this deployment entry.


## WP22 M06 physical retest passed — 17 December 2026

Ordinary installed source **0e2f771**, 0.1.0+1, SHA-256 `f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`, Galaxy Tab S10+ / Android 16.

1. Operator confirmed the preflight test sound was audible through Bluetooth.
2. Operator physically disconnected the device while Ruffle stayed foreground, without tapping raffle controls. Ruffle paused and showed **“Audio interrupted. Check speaker routing, then Resume.”**, with Resume/Stop and no Acknowledge.
3. Operator reconnected without tapping raffle controls. Ruffle stayed paused: no automatic resume or draw.
4. One explicit Resume restored Acknowledge/Pause with the **same unacknowledged ticket 2**, **1 of 3 draws**, **two prizes remaining**.

The original between-sounds pause failure is resolved. No additional Spin, Acknowledge, Stop, data reset or key mutation was performed. The physical audio-device model was not recorded. This tests route-loss/reconnect recovery between sounds; it does not claim continuous playback or replay of the winner cue on reconnect. Local ignored screenshots support each observed state.

**M04–M07 are now passed**, with M04/M05/M07 attributed to f528304 and M06 retest to 0e2f771. The issue checklist and board are updated. #22 remains In progress for the other uncompleted acceptance items; AC12/AC13 and overall M6 are not closed by this batch. Signing, decoder-budget review and further worst-case automated checks remain deferred. TalkBack is removed from requirements; parallel animation research remains separate. OEM transfer remains Not run without a disposable destination.


## WP22 M10 Stop and restoration — 17 December 2026

Source `0e2f771`, Galaxy / Android 16: Stop → confirmation → Results retains **ticket 2 exactly once**, **1/3 draws**, **two prizes remaining**, still awaiting acknowledgement.

Read-only window evidence: brightness override `sbrt=0.75` disappears after Stop (default window brightness); flags `81810180 → 81810100` clear keep-awake (`0x80`). System bars stay visible; `vsysui=2500` is unchanged. API 36 does not expose an owned legacy immersive override in this app, so no unsupported full-immersive restoration is claimed. Stopped Results follows actual OS portrait rotation. Automatic rotation was restored/verified at 1, user rotation 0. Android's effective override is UNSPECIFIED with a retained LANDSCAPE request hint; exact earlier requested-value equality was not captured.

Font 1.0, DND 0/off, automatic-brightness mode 1 and timeout 600000 match baseline. Global automatic-brightness level changed from earlier 28 to 100 while automatic mode stayed enabled; app-owned window brightness was released, and the unowned system value was left untouched.

M11 is now underway: resume this same raffle, acknowledge ticket 2, complete the remaining two prizes and verify ordered results after reopening. No data reset. #22 remains In progress. Signing, decoder-budget review and further worst-case automated checks remain deferred. TalkBack is removed; parallel animation research remains separate.


## WP22 M11 completion and reopen persistence — 17 December 2026

**M10 Pass** for supported owned settings: Stop preserved pending ticket **2 exactly once** at 1/3 draws. Window brightness override was released, keep-awake cleared and system bars remained visible. Stopped Results followed actual OS portrait rotation, then original automatic rotation was restored/verified. The checklist records API 36 immersive support limits, retained orientation request hint and the automatic-brightness value change (28 → 100, automatic mode still on) without claiming exact unsupported or uncaptured restoration. No unowned brightness value was overwritten.

**M11 Pass:** resumed the **same T3 run**, acknowledged ticket 2, drew/acknowledged ticket 10 and then ticket 8. Completion showed **3/3 draws**, **zero prizes remaining**, **Complete** and disabled Spin. Results listed exactly three distinct acknowledged winners in draw order **2 → 10 → 8**.

Android Back then closed the activity to the launcher. Ordinary relaunch reported **WARM**, opened Home successfully, and Play listed T3 under Results rather than Resume. Reopened Results retained the identical **2 → 10 → 8** order, all acknowledgements, count and Complete state. This is ordinary activity-close/relaunch persistence evidence, not a cold-process/force-stop claim. No reinstall, data reset, key mutation or database extraction. The tablet is left on completed T3 Results.

Installed source `0e2f771`, version 0.1.0+1, SHA-256 `f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`; synthetic T3 uses tickets 1–10 and three prizes. No app-code change or rebuild was needed for this batch; prior clean analysis, seven targeted Flutter tests, 15 native tests and release validation remain the artifact's automated evidence. Raw screenshots/window evidence remain local ignored artifacts.

**M04–M07, M10 and M11 are now passed.** Checklist and board updated; #22 stays In progress for the other uncompleted acceptance items. AC12/AC13 and overall M6 remain open. Signing, decoder-budget review and further worst-case automated checks remain deferred. TalkBack is removed from requirements; parallel animation research remains separate. OEM transfer remains Not run without a disposable destination.


## WP22 M12 reduced-motion device acceptance — 17 December 2026

Ordinary installed source **0e2f771**, 0.1.0+1, SHA-256 `f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`, Galaxy Tab S10+ / Android 16.

Created fresh synthetic **M12-reduced-motion** from the synthetic T3 configuration: 17 December / UTC, tickets 1–10, three prizes, capacity 10, zero draws. Enabled **event-specific Reduced motion**, saved and explicitly reloaded it **ON before first Play**. Global defaults were unchanged. The event has no assigned media and uses default **Winter glow**.

- **Still theme:** two running captures about 46.6 seconds apart have **zero changed pixels** in two theme-only regions: top `(100,200)–(2500,300)`, 240000 pixels; bottom `(100,1560)–(2500,1620)`, 144000 pixels, in 2800×1752 screenshots. These regions also remain identical in winner, paused, resumed and acknowledged captures. System window/transition animation scales read 1.0; animator scale is unset. No system animation preference was changed.
- **Draw/winner:** Spin produces readable ticket **3**, **1 of 3 draws**, **two prizes remaining**.
- **Controls:** Pause and explicit Resume preserve ticket/count. Acknowledge clears the pending reveal and enables the next Spin. After normal toolbar timeout, Controls reveals Pause/Stop. Stop opens confirmation and Results retains ticket 3 **exactly once, acknowledged**.

The app is left on the stopped M12 event's Results with one acknowledged draw and two prizes remaining. Completed T3 and its 2 → 10 → 8 results are unchanged. This is host-operated ordinary-release device evidence with sampled stillness, not a continuous frame audit or imported GIF/video test. No app defect, code change, rebuild, reinstall or data reset was needed; existing artifact analysis/test/build results remain applicable. Raw screenshots/comparison JSON stay local ignored artifacts.

**M04–M07 and M10–M12 are now passed.** Checklist and board updated; #22 remains In progress for the other uncompleted acceptance items. AC12/AC13 and overall M6 remain open. Signing, decoder-budget review and further worst-case automated checks remain deferred. TalkBack is removed from requirements; parallel animation research remains separate. OEM transfer remains Not run without a disposable destination.


## WP22 M08 denied-DND/manual-preparation acceptance — 17 December 2026

Ordinary installed source **0e2f771**, 0.1.0+1, SHA-256 `f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`, Galaxy Tab S10+ / Android 16.

- **Access ungranted:** Samsung's actual **Do not disturb permission** list shows **ruffle OFF** before and after the rehearsal. No access toggle was touched. The older secure package-list entry was unset, so it was not treated as actual grant proof. The app-detail Settings intent is unsupported on this firmware; the permission list supplied the evidence.
- **Clear limitation, usable Play:** the real preflight says to set Do Not Disturb manually if needed and that Ruffle does not change system sound volume or DND. Resume stays enabled with no permission request. Resumed the stopped synthetic **M12-reduced-motion** run, then Spin produced readable ticket **9** as draw **2 of 3**, one prize remaining.
- **DND unchanged:** global `zen_mode` reads **0/off** at baseline, preflight, running, after the draw, after Stop and final return. No grant/revoke, DND-mode, notification-rule or system-volume mutation was performed.
- **Results preserved:** Stop → confirmation retains draw 1 **ticket 3 acknowledged** and draw 2 **ticket 9 awaiting acknowledgement**, exactly once each. The app is left on these stopped Results with one prize remaining. Completed T3 and order **2 → 10 → 8** are unchanged.

This passes the **already-ungranted permission/manual-preparation path**. It does not claim rejection of a new grant dialog or a new app-owned-DND-rule failure/recovery probe; earlier isolated native evidence remains separately attributed. Device screenshots remain ignored local artifacts; unrelated Settings permission rows are not published. No app defect, code change, rebuild, reinstall or data reset was needed; prior artifact checks remain applicable.

**M04–M08 and M10–M12 are now passed.** Checklist and board updated; #22 remains In progress for the other uncompleted acceptance items. Overall issue/milestone acceptance is not closed by this batch. Signing, decoder-budget review and further worst-case automated checks remain deferred. TalkBack is removed from requirements; parallel animation research remains separate. OEM transfer remains Not run without a disposable destination.


## WP22 checklist and acceptance reconciliation — 17 December 2026

**M03–M12 are now credited as passed.** M03's previously blank entry is supported by the recorded T3 reference ticket 2 and its preservation through M04–M07. M09 is carried forward from the accepted/closed **#21** enlarged-text touch and physical-keyboard rehearsal (source 8b08415, 200% portrait/landscape, C/D focused retest accepted); it is explicitly not labelled a new device run on 0e2f771.

**Scoped AC13 is now checked**: prior release lifecycle/audio-focus evidence plus M04 secure lock, M05 split-screen/rotation, M06 physical Bluetooth and fixed interruption behaviour, M07 Home/Back Cancel, M08 ungranted DND and M10 supported-owned restoration cover its stated scope. M12 supplies additional Pause/Resume/control evidence. Keep the recorded API 36 immersive limitation, orientation/brightness qualifications and ordinary WARM-reopen scope. AC10 and AC16 remain passed. AC12 and overall acceptance stay open.

What remains in **#22**:

1. **M01's missing two-guest setup evidence.** Date/prizes/ten-ticket fixture and baseline are recorded (T3 used 1–10); two synthetic guest registrations before first Play are not recorded. Use a fresh editable fixture for that remaining step; do not reset existing runs.
2. **M02's remaining ordinary-device observations.** Default Home/Play theme appearance is observed. Still verify explicit media selection and normal-motion Winter glow freeze during Pause/winner reveal with appropriate resume. Existing passing widget tests and M12's reduced-motion device stillness are supporting, separately attributed evidence.
3. **M13 OEM transfer — Not run, equipment blocked.** No disposable destination is available; no waiver or pass is inferred from backup refusal.
4. **AC12 decoder-budget review and further worst-case automated checks — deferred**, as instructed. Existing measured load/memory/fallback results keep their limits.

**Signing remains deferred under #23/pilot delivery**, separate from #22's manual gaps. TalkBack is removed from requirements. Parallel animation research and iOS remain separate. No unresolved recorded app failure was found: restart and Bluetooth failures have deployed fixes and passing retests.

Updated the issue's current-status summary, checklist metadata and M01/M02/M03/M09 entries, acceptance criteria, board and validation/runbook summaries. Older dated progress entries remain history. No new test, device action, code change, build or acceptance waiver was performed. #22 remains **In progress** for M01/M02 and the explicit residual gates; PR #42 remains draft/unmerged.


## WP22 M01 preparation and M02 normal-motion acceptance — 17 December 2026

Ordinary installed source **0e2f771**, 0.1.0+1, SHA-256 `f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`, Galaxy Tab S10+ / Android 16. No app change, rebuild, reinstall or data reset was needed; existing artifact analysis/test/build evidence remains applicable.

**M01 passes.** Created fresh synthetic **M01-M02** from T3 configuration, dated **2026-12-17 13:00 UTC**, with **tickets 101–110**, **three prizes** and **capacity 10**. Registered two synthetic guests through the normal form and separately acknowledged each saved-entry confirmation. Before first Play, event details show **Guests 2/10, Draws 0/3, Configuration Editable**, with the intended date/range. Presentation baseline: Reduced motion OFF, prefer landscape ON, committed-result sound ON, routing reminder ON, crop-to-fill ON, single media, 10-second dwell, top-right counter, brightness 75%. This completes the original checklist fixture without changing completed T3 or the started M12 event.

**M02 passes.** Home and future-event media assignments initially empty. Temporarily selected and saved the bundled **Midnight glow** still for Home only; Home visibly rendered that still instead of Winter glow. Removed only that temporary reference, saved, and verified default Winter glow returned. Future-event defaults were left empty. M01-M02 preflight showed **zero event media assignments**, ten eligible tickets and three prizes before first Play, which then used default Winter glow with normal motion.

Compared two theme-only regions, `(100,200)–(2500,300)` and `(100,1560)–(2500,1620)` on 2800×1752 captures: **384,000 sampled pixels** outside controls, wheel, winner text, status bar and taskbar. Samples demonstrate ordinary motion and state-dependent stillness:

| State | Seconds between captures | Changed pixels, top / bottom |
| --- | ---: | ---: |
| Running, before draw | 13.89 | 25,911 / 122 |
| Paused, zero draws | 12.91 | 0 / 0 |
| Explicit Resume, zero draws | 9.02 | 6,282 / 347 |
| Winner 109 pending, 1/3 draws | 13.01 | 0 / 0 |
| After acknowledging 109, 1/3 draws | 9.62 | 20,695 / 152 |

Stop → confirmation retained **ticket 109 acknowledged exactly once**, **1/3 draws**, two prizes remaining. App left on these stopped Results. Completed T3 and started M12 remain unchanged. The initial loading capture was excluded; all compared captures show the actual presentation. This is sampled ordinary-device still/animation evidence, not continuous frame analysis, explicit event-media playback, imported GIF/video coverage or a performance/decoder-budget test. Existing automated explicit-media precedence tests remain separately attributed. Raw screenshots/comparison JSON stay ignored locally; no guest records are committed.

**M01–M12 now pass**, with M09's original #21 attribution retained. #22 is **Blocked** on **M13 OEM transfer** (no disposable destination) and **AC12 decoder-budget review/further worst-case automated checks** (operator-deferred). AC10/AC13/AC16 remain passed; overall issue/M6 remain open. Signing remains deferred under #23. TalkBack is removed from requirements, iOS acceptance remains separate and parallel animation research is untouched.

**M13 use case:** a user replaces or migrates their Samsung tablet using an OEM device-transfer flow. Verify that Ruffle's protected event/guest/media data does not become accessible on the destination despite app-level backup/transfer exclusions. Backup Manager refusal alone does not establish OEM transfer behaviour. Rehearse only with synthetic source data and a disposable destination; do not clear/uninstall the source or export keys. No portable recovery/migration feature is promised. Equipment is unavailable, so no pass or waiver is inferred.


## WP23 runbook and pilot preparation — 17 December 2026

Prepared the [manual-test artifact manifest](m6-manual-test-manifest.md) and
[operator handover/acceptance record](m6-pilot-handover.md), linked from the
[runbook](m6-pilot-runbook.md). They contain completed preparation, synthetic
fixture reference states, install/update checks, known Android 16 limits,
interruption/storage/signature-conflict recovery and unchecked final acceptance
fields. This is documentation preparation, not final pilot delivery.

Read-only reinspection confirms preserved ordinary APK source 0e2f771,
0.1.0+1, 67,117,422 bytes, SHA-256
`f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`.
AAPT confirms provisional com.example.ruffle, min/target 29/36 and three ABIs.
APK signature verification exits zero with the existing debug certificate;
its public SHA-256 fingerprint is recorded in the manifest. The connected
Galaxy's installed ordinary base APK checksum matches this artifact exactly.
No device identifiers, keys or guest data were published. No app launch,
install/update, uninstall, data clear, key change or new functional rehearsal
was performed for this check.

Document link checks and git whitespace checks pass. Runtime source is unchanged;
existing Flutter/native/build evidence remains applicable, so no rebuild or
runtime test repetition was needed. No CI dispatched. #23 remains Blocked on
#22 acceptance and deferred final identity/signing/delivery. M13, decoder-budget
review and further worst-case automated checks remain explicitly deferred;
none is passed or waived. Existing isolated versioned-update evidence supports
the procedure but does not pass final AC17. TalkBack remains removed; iOS and
parallel animation research are separate. PR #42 remains draft/unmerged.


## PR #42 review follow-up — 17 December 2026

[Review findings](m6-pr42-review.md) record fixes to the release harness's ignored
ADB failures and cleanup ownership/removal verification, with a host fake
regression that reproduces the original false-success path. Corrected stale
current M01/M02/WP23 summaries and already-accepted keyboard instructions;
dated device evidence is unchanged.

Flutter analysis of lib/test/integration_test/tool is clean. Nineteen focused
Flutter regressions pass (including three database ownership checks); seven
host-only fake-ADB scenarios pass. All five relevant PowerShell files parse,
33 local documentation links resolve and git whitespace checks pass. No
application runtime change, APK build/install, device acceptance run or CI
dispatch occurred.

GitHub reports PR #42 conflicts with main 7d7ac3d in native setup, media defaults/
rendering and presentation tests. Non-mutating merge-tree inspection confirms
overlap with newer theme integration. That combined baseline is unvalidated
here; keep theme integration separate and the PR draft/unmerged. #22/#23/M6
remain open/Blocked. Signing, M13, decoder-budget review and further worst-case
automated checks remain operator-deferred, with no acceptance pass or waiver.


## PR #42 main integration — 17 December 2026

The operator authorised resolving the three conflicts with main 7d7ac3d while
preserving newer theme work. The [integration record](m6-main-integration.md)
documents combined native initialization, main's theme defaults/router/lifecycle,
retained legacy Winter glow references and both presentation regression suites.
All 191 newer theme choices/art/posters remain unchanged; catalogue count 197
includes the additive legacy key. Shared source hashes are refreshed.

Combined checks pass: clean Flutter analysis, 26 focused Flutter tests, 15 native
JVM tests, ordinary all-ABI release build, source/rights/poster audit, formatting,
66 local links and whitespace checks. The integration record records candidate
APK size/hash, unchanged provisional/debug certificate, production channels and
absent isolated controls. No device installation or new attended acceptance is
claimed. The earlier conflict note above is historical and resolved by this
follow-up. PR stays draft/unmerged; #22/#23/M6 acceptance remains open/Blocked.
Signing, M13, decoder-budget review and further worst-case checks remain deferred.
