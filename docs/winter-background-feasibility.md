> Historical feasibility archive, published during M8 closeout on 16 December 2026. The fully-live integration binding continuously scheduled additional Flutter frames. The original figures below describe that instrumented workload and cannot establish normal production performance or a renderer ranking. [#55 validation](m8-galaxy-validation.md) supersedes them with the normal-binding short comparison and actual integrated-hybrid sustained evidence. [M8 closeout](m8-closeout.md) records delivered non-iOS scope and the owner's indefinite iOS deferral. No old acceptance statement overrides those records.

# Winter background feasibility: Galaxy comparison

15 December 2026. Status: corrected short comparison and 30-minute-per-renderer
60 Hz device comparison passed for all three renderers. This is additional theme research, not M6
acceptance or a reopening of completed M5.

## Implementation

The isolated [winter lab](../experiments/winter_lab/README.md) starts from merged
M5 commit `3b0bddf` on branch `codex/winter-background-comparison`. It has its own
Flutter package and Android application ID, `com.example.ruffle.winter_lab`.
No production raffle code, database, authentication, media import path or
milestone status changed.

One generated scene specification supplies original mountains, trees, a cabin,
lights and 160 snow particles to three implementations:

- Remotion 4.0.550 renders a bundled H.264 video; Media3 1.11.1 plays it in the lab.
- Flutter draws the same scene using CustomPainter and cached static geometry.
- Android Compose Canvas draws the same scene through a Flutter platform view.

All use a 1920 × 1080 scene, 20-second loop, 30 animation steps per second and
central cover crop. The common Flutter overlay includes an animated wheel-like
indicator, synthetic ticket text and celebration particles. Scene appearance is
a feasibility illustration, not proposed final event artwork.

The first build with Compose BOM 2026.12.00 failed its AAR SDK metadata checks:
those libraries require API 37/37.1. The lab instead pins BOM 2025.08.01 and a
Compose compiler matching Kotlin 2.4.20, retaining the existing API-36 toolchain.
The Android profile build then succeeded. No SDK upgrade was introduced into
Ruffle's production build.

## Local evidence

- Remotion render and still-image render completed. The still was visually
  inspected for scene geometry and composition.
- FFprobe verified one H.264 video stream, 1920 × 1080, 30/1 fps, 600 frames,
  exactly 20 seconds and 3,406,313 bytes. The actual pixel format is full-range
  `yuvj420p` (4:2:0). There is no audio stream.
- Decoded frame checksums at zero and five seconds differ, confirming this is
  moving footage rather than a static image encoded as a video.
- Two JavaScript tests passed: bounded workload and loop closure, including
  horizontal motion continuity at the wrap.
- Three Flutter tests passed: JavaScript/Dart motion checkpoints, all-particle
  loop closure, and lifecycle pause with explicit resume after foregrounding.
- Two Kotlin/JUnit tests passed: loop closure and a shared-scene coordinate
  checkpoint.
- Flutter analysis passed after the initial lint corrections. Android profile
  compilation succeeded with the pinned Compose dependencies.

Shared scene SHA-256:
`0a22ef693782c1c5df74e160ebcd25fed47c34e9ffecfb14d3796a1dfd115363`.

MP4 SHA-256:
`229cf00807dd08f541a188fb888281ca8f9b5915fecab97d4b11b068bad57de8`.

## Earlier interrupted device attempt

The first profile integration run installed and launched the isolated lab on the
Galaxy tablet and reached both Flutter and Compose scene modes. It did not
complete the three-renderer comparison.

Inspection of that run found only about one Flutter frame per explicit
one-second test pump. The test binding was throttling Flutter while native
rendering could continue. Those timing and resource numbers are invalid for a
renderer comparison and are deliberately omitted here. The harness now requests
`fullyLive` rendering and rejects measurement intervals with too few Flutter
frames. The completed comparison below supersedes that incomplete attempt.

The tablet then had the separate `com.example.ruffle.m5test` app in the foreground.
To avoid disrupting another session, only the winter lab was force-stopped. The
driver consequently exited unsuccessfully. This is not a passing integration
test, a measured Compose-versus-Flutter result, or evidence that video playback
passed on the device. The wrapper now refuses to take foreground from another
Ruffle app without an explicit coordinated handoff option.

Raw logs remain under ignored lab build output. They are not committed because
they may include device or host details. No existing raffle package was cleared
or uninstalled, and no global display, volume, Bluetooth or accessibility setting
was changed.

## Completed corrected comparison

The subsequent fully-live run passed all three renderer checks, but visual
inspection found that Compose's cached Android Picture had been recorded using
the Picture receiver's initial zero width/height. Geometry remained visible,
but the sky gradient was absent. Recording now explicitly uses the shared scene
dimensions. The device test verifies the recorded Picture is 1920 × 1080, and a
local screenshot confirmed the restored gradient. All three modes' scene and
Flutter overlay were visually inspected; video is visibly softer when its 1080p
pixels are enlarged to the tablet display, while live vector edges remain sharp.

A second run in reverse order passed the corrected scene. Both exploratory runs
showed another important difference: the window-local 60 Hz request was honoured
in Flutter and Compose, but Media3 playback caused 120 Hz display operation. Their
resource figures are not used as a controlled three-way performance comparison.

The final run used the new optional `-Fixed60Hz` wrapper setting to temporarily
set both system refresh preferences to 60. All before/after/ten-second refresh
samples were checked against that baseline. Order was Flutter → Compose → video,
with five seconds of warm-up and approximately 25.5 seconds of measurement per
mode, the same continuous Flutter overlay and three matching celebration bursts.
The app was a profile build on the Galaxy Tab S10+ (Android 16), in landscape.

| Renderer | Measured seconds | Flutter frames | Flutter build p95 | Flutter raster p95 | Sampled process PSS | Process CPU / wall time |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Flutter CustomPainter | 25.538 | 1,525 | 2.934 ms | 4.903 ms | 198.4–199.5 MiB | 55.0% |
| Compose Canvas in Flutter | 25.543 | 1,496 | 1.739 ms | 3.300 ms | 331.6–343.5 MiB | 88.3% |
| Remotion MP4 via Media3 | 25.567 | 1,529 | 2.303 ms | 3.449 ms | 357.6–371.4 MiB | 72.8% |

CPU is cumulative process CPU-time delta divided by elapsed wall-time delta;
100% represents one CPU core's worth of time, not the entire tablet. These are
instrumented app-process costs including the common overlay, not GPU-only costs
or battery-power measurements. Memory is the range across four PSS samples per
mode (before, ten seconds, twenty seconds and after), not a peak or an isolated
renderer allocation. The same process visits all modes, so prior libraries,
surfaces and caches can affect later memory samples.

All three passed the frame-count guard, full-loop progress and pause/resume
checks. No measured Flutter build or raster sample exceeded 16.667 ms. That does
not establish native Canvas, decoder or final-compositor frame deadline results:
the Flutter timing columns exclude that work.

Compose advanced 768 animation steps and recorded 766 Canvas draws during its
measurement interval, approximately 30 per second. Its first native draw was
65 ms after view construction. Video reported 769 additional rendered decoder
frames during measurement, one completed loop, zero decoder-dropped frames and
no playback error. Its first decoded/display callback occurred 184 ms after view
construction. These native startup figures are not whole-app startup timings.
Repeat callbacks and decoder counters do not alone prove a perceptually perfect
loop seam. The final fixed-60-Hz log contained none of the buffer-acquisition
warnings observed during an earlier uncontrolled 120 Hz video run; this is an
observation, not a root-cause proof.

The tablet was USB-powered, reported battery level 54%, battery temperature
25.3°C throughout the measured samples, and Android thermal status 0 (none).
This short run does not establish sustained temperature or battery efficiency.

The driver and wrapper exited zero. Both original system refresh preferences
were restored to unset (`null`) and independently queried afterward. The lab
process was absent after cleanup. No raffle package was cleared or uninstalled;
volume, Bluetooth and accessibility settings were untouched.

Local raw report: `experiments/winter_lab/build/runs/20261215-112533/report.json`.
Raw device logs and screenshots remain ignored. Comparison profile APK SHA-256:
`5d6e7313c6691d55ada47b5ac7eca2340e043bd2bdf08be705512694bfb96dcb`.
Flutter analysis, three Flutter regression tests and two Kotlin tests passed
again after the corrections. The two existing JavaScript motion tests remain
unchanged and had passed during content generation.

## Sustained comparison: 30 minutes per renderer at 60 Hz

The Galaxy Tab S10+ completed Flutter, Compose Canvas and Remotion-produced MP4
playback in that order, with 1,800.096, 1,800.067 and 1,800.095 measured seconds
respectively. Each mode had five seconds of warm-up before measurement. The same
winter scene, 30 fps scene motion, animated Flutter overlay and repeated
celebrations remained active. All 546 process/refresh snapshots reported 60 Hz;
all three pause/resume checks passed. The driver reported all tests passed after
90 minutes 21 seconds and the wrapper exited zero.

CPU is application-process CPU time divided by elapsed time: **100% means one
fully occupied CPU core**, not the whole tablet. It includes the Flutter overlay,
native integration and measurement work. First/last five-minute averages use
the approximately ten-second CPU intervals, with boundary intervals weighted by
their overlap. The p95 column describes those intervals, not instantaneous peaks.

| Renderer | Mean CPU | First 5 min | Last 5 min | Interval CPU p95 |
|---|---:|---:|---:|---:|
| Flutter CustomPainter | 54.85% | 54.68% | 54.95% | 55.48% |
| Compose Canvas in Flutter | 87.29% | 88.25% | 86.71% | 89.04% |
| Remotion MP4 / Media3 | 69.36% | 71.33% | 68.52% | 72.30% |

Memory is sampled process proportional set size (PSS), in MiB. Each renderer
has 182 snapshots including measurement boundaries. These are sampled ranges,
not absolute allocation peaks.

| Renderer | Start | Median | End | Sampled range |
|---|---:|---:|---:|---:|
| Flutter CustomPainter | 208.4 | 232.5 | 239.6 | 205.2–239.6 |
| Compose Canvas in Flutter | 364.1 | 370.3 | 383.2 | 357.6–385.1 |
| Remotion MP4 / Media3 | 403.6 | 421.5 | 428.0 | 403.6–428.0 |

The same app process hosted all three modes. Native libraries, renderer caches
and earlier work can therefore contribute to later PSS; this does not isolate
each renderer's standalone memory cost. Flutter ended 31.2 MiB above its starting
PSS, Compose 19.1 MiB above and video 24.3 MiB above. There was no out-of-memory
failure, but this single run does not establish leak-free production behaviour.

### Direct temperature observations

The app's sticky battery broadcast lagged behind live device readings during
the run. Its initially unchanged temperature must not be treated as evidence of
thermal stability. Direct `dumpsys thermalservice` **Current temperatures from
HAL** readings were collected separately; the service's cached-temperature
section was excluded. AP is the device's application-processor sensor label;
these measurements do not isolate GPU temperature or power consumption.

| Renderer | AP observed max / near end | Battery observed max / near end | Skin observed max / near end |
|---|---:|---:|---:|
| Flutter CustomPainter | 29.5 / 29.4°C | 26.2 / 26.1°C | 29.5 / 29.5°C |
| Compose Canvas in Flutter | 30.0 / 29.5°C | 26.1 / 25.4°C | 29.7 / 29.3°C |
| Remotion MP4 / Media3 | 29.8 / 29.0°C | 25.4 / 25.0°C | 29.3 / 28.9°C |

Before the run, direct HAL readings were AP 25.3°C, battery 25.1°C and skin
27.1°C. Continuous direct sampling began approximately 19 minutes into Flutter
after the stale broadcast was identified. Flutter has 60 direct samples covering
19:01–29:51; Compose has 158 covering 0:10–29:50; video has 171 covering
0:10–29:50. Thus Flutter's observed maxima cover its final eleven minutes and
the pre-run baseline, not a complete 30-minute thermal trace. Near-end values
use the last active measurement sample, excluding cooling after completion.
Direct sampling targeted ten-second spacing; host/ADB overhead caused gaps.

Android thermal status remained **0 (none)** in every process snapshot and all
active direct samples. This means no thermal warning was reported; CPU/GPU
frequency traces were not collected, so it is not proof that frequency never
changed. The tablet was USB-powered. Mode order, thermal carryover and unmeasured
ambient conditions prevent an energy-efficiency or comparative cooling ranking.

### Sustained functional evidence and reproducibility

Compose advanced 54,004 animation steps and recorded 53,824 additional native
draws. Video reported 54,004 additional rendered decoder frames, 90 repeat
transitions, zero decoder-dropped frames and no playback error. The common
Flutter pipeline reported 107,487 / 106,913 / 107,396 frames respectively and
zero frames over the lab's 16.667 ms pipeline threshold. Flutter timing does not
measure native HWUI, decoder or final compositor deadlines, and decoder counters
do not establish a perceptually perfect loop seam.

The harness now measures wall-clock duration rather than counting one-second
pumps, and emits small recoverable progress records every ten seconds. The
wrapper saves original refresh preferences before changing them. Flutter
analysis passed before this run. Afterward both display preferences were
independently verified restored to unset (`null`), and the lab process was absent.
No production raffle package or M6 work was changed.

Local evidence is under
`experiments/winter_lab/build/runs/20261215-124210/`: `report.json`,
`thermal-samples.jsonl`, `summary.json`, driver log and before/after service
snapshots. Raw device data remains ignored. The profile comparison APK SHA-256
is `ac0385ccb047df46a8e4b4310c4bda81baa6d90edc23f4bf4f52077cfb49ec94`.

## Recommendation and remaining comparisons

Owner decision, 15 December 2026: adopt a **Flutter + Compose Canvas hybrid**
for theme content creation, with Flutter as the shared baseline and selected
Android effects/content implemented with Compose Canvas. This is a content
flexibility choice, not a measured performance benefit from combining renderers.
Retain optional Remotion-authored clips and native offline playback. Theme briefs
and creative direction will come from the owner; content production remains in
Backlog pending those briefs. Track this independently in
[RUFLE-M8](https://github.com/4digit314/Ruffle/milestone/8),
[RUFFLE-ME-M8-01 / issue #43](https://github.com/4digit314/Ruffle/issues/43).
M6 scope and acceptance remain unchanged.

For this simple illustrated scene, Flutter is the preferred live-animation
baseline: it passed the functional checks with the lowest sampled process CPU
and memory in both controlled runs and avoids an additional native rendering
integration. Compose Canvas works inside Flutter, but this experiment has not
demonstrated a benefit that offsets that integration for Ruffle. This is not a
claim that Compose is generally slower, or a comparison with a wholly native
Compose application.

Remotion-produced MP4 remains a viable option for authored cinematic or complex
backgrounds: native playback worked with the Flutter overlay and no reported
decoder drops. The result does not show that pre-rendering is always cheaper
than procedural drawing; this particular winter scene was cheaper in Flutter.
Production integration should explicitly address actual display refresh policy
rather than assuming a window-local request will hold video at 60 Hz.

Before a final power/performance decision, repeat controlled runs in other mode
orders or fresh processes, collect complete direct thermal traces from the start,
and collect system traces for native frame pacing. M6 production acceptance
remains separate.

Reports keep Flutter pipeline timings, native draw/video counters, sampled PSS,
process CPU, refresh rate, charging state and battery/thermal observations
separate. Flutter frame timings do not measure native Canvas or decoder work.
No power-efficiency ranking is justified by these USB-powered comparisons.

The lab currently uses bundled assets. Testing the same video through the
production encrypted byte-range reader and real raffle workload is a subsequent
integration step. Physical iOS validation remains pending. This experiment does
not claim the separate M6 media soak, recovery or pilot gates are complete.
