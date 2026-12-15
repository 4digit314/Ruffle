# M6 Android pilot validation

Started 15 December 2026 against merged M5 revision `3b0bddf`, on branch
`codex/m6-android-pilot`. The requested milestone is recorded in the repository
as **RUFLE-M6**. This batch is Android only. The Samsung Galaxy Tab S10+,
Android 16, is connected through authorised ADB. iOS acceptance
remains a separate, unpassed project gate.

## Work sequence and evidence

| Package | Current work | Exit evidence still required |
| --- | --- | --- |
| [WP21 / #21](https://github.com/4digit314/Ruffle/issues/21) | In progress: adaptive presentation, 200% text, committed-winner semantics and keyboard regression checks | Attended TalkBack, focus traversal, contrast, event/registration/error/empty states and complete operator rehearsal |
| [WP22 / #22](https://github.com/4digit314/Ruffle/issues/22) | Acceptance preparation; M5 profile observations are supporting evidence only | Installed release security/storage and force-stop matrix, offline operation, 100k initialisation, 1,000-draw p95, separate 30-minute frame/memory/thermal run |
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

- Flutter analysis: no issues. Formatting: four changed/new Dart files unchanged
  by the format check. `git diff --check` passed.
- Targeted editor, preparation, management semantics and presentation checks:
  all 12 passed. Latest full Flutter suite: all 190 passed, including process-crash
  fixtures. The three presentation sizes each expose one independent labelled
  winning-ticket live region and preserve exactly one draw through held-key
  repeat and acknowledgement.
- Galaxy profile rehearsal: exit zero, `M5_OPERATOR_PASS` and all tests passed.
  The M6 entry point uses the shared M5 observer at 200% text. It committed ticket
  101, acknowledged it, paused, waited two seconds, explicitly resumed to Running,
  confirmed Stop, and verified one retained result and a cleared session on
  Results. The observer scrolls enlarged controls into view before activation.
  Synthetic authentication and automated taps retain the limitations below.
- Cleanup force-stopped and uninstalled only `com.example.ruffle.m5test` with
  success. No system display, sound or accessibility preferences were changed.
- Normal Android release build passed (66,609,294 bytes), SHA-256
  `723a10113d03942593b0042635138ac29446ba938ed2e4791872b07e615b3fe6`.
  The existing missing Cupertino font-family warning remains. This build still
  uses the provisional application ID and debug signing configuration; it was
  not installed over the main app and is not the signed pilot delivery.
- Android unit tests: all 10 passed with no failures, errors or skips. Latest
  analysis has no issues; formatting checks passed for all nine M6 Dart files.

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
registration pagination at 320 logical pixels and 200% text. Previous/Next now
wrap. All eight relevant registration/navigation/recovery/empty/error-state
tests passed after the fix. Presentation checks at all three sizes also pass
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
