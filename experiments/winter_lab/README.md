> Archived original #43 feasibility lab, published at M8 closeout. Its fully-live integration test continuously schedules Flutter frames; do not use those figures as normal-production performance or a renderer ranking. The production library uses the separately approved rig and contract. Use `python tool/prepare_m8_renderer_lab.py` from the repository root to create the exact normal-binding #55 source copy under ignored build storage. The old `run-comparison.ps1` remains historical; it is not the sustained production-hybrid procedure. All iOS work is deferred.

# Winter background comparison

An isolated feasibility app based on completed M5 (`3b0bddf`). It does not open
Ruffle's database or run a real draw. Android package:
`com.example.ruffle.winter_lab`. Production app sources and M6 acceptance work
are unchanged.

The shared scene is an original winter illustration with mountains, a cabin,
twinkling lights and 160 snow particles. All renderers use the same geometry,
colours and motion from `assets/winter.json`: 1920 × 1080, a 20-second loop,
and 30 animation steps per second. The scene crops centrally to fill the app
window. A common Flutter overlay animates continuously and can show a synthetic
winner/celebration over any of the backgrounds.

| Mode | Implementation |
| --- | --- |
| Flutter | CustomPainter, cached static Picture and 30 Hz particle updates |
| Compose | Compose Canvas in an AndroidView, cached Android Picture and 30 Hz particle updates |
| Video | Remotion-rendered H.264 MP4 through Media3 PlayerView in an AndroidView |

Video uses M5's Media3 version and PlayerView approach, but this standalone lab
does not yet exercise the encrypted byte-range bridge or production database
load. It establishes a bundled-media/rendering baseline. Flutter can render the
scene on other platforms; native modes currently target Android only. There is
no iOS feasibility claim.

## Build the content

Install Node.js/npm, then from `remotion`:

```powershell
npm ci
npm run generate
npm test
npm run render
npm run poster
```

The generated JSON and silent MP4 are included so a Flutter build does not need
Node, a browser renderer or internet access for scene production. Authoring
dependencies are pinned in `package-lock.json`. The preview goes into ignored
`build/winter-poster.png`. No external images or fonts are fetched by the scene.
See [asset provenance](assets/PROVENANCE.md).

## Build and run the lab

Use the repository's [toolchain baseline](../../docs/m1-toolchain-baseline.md).
Set the normal `JAVA_HOME`, `ANDROID_HOME` and `GRADLE_USER_HOME` values for your
machine. From this directory:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --profile
flutter run --profile
```

The Compose compiler matches Kotlin 2.4.20. Compose BOM 2025.08.01 is deliberately
pinned for the existing API-36 build setup: the initially tried 2026.12.00 BOM
requires API 37/37.1. The production app's dependencies are not changed.

The activity requests 60 Hz for its own window and reports the actual refresh
rate. Media3 can still cause the Galaxy to select 120 Hz; use the controlled
refresh option below for comparable resource figures. Playback is silent. Keep-awake
applies only while the lab is running. Pause or background suspends the scene;
returning to the app requires explicit Resume. A mode switch starts a fresh loop.

## Automated comparison

With exactly one authorised Android device connected, run using PowerShell 7:

```powershell
./run-comparison.ps1 -FlutterSdk <flutter-directory> `
  -AndroidSdk <android-sdk-directory> -JavaDirectory <jdk-directory> `
  -GradleCache <local-gradle-cache>
```

The default run warms each mode for five seconds, measures it for 25 seconds
(crossing at least one full loop), triggers identical celebrations, and checks
pause/resume. It retains a JSON report under ignored `build/runs/`. The wrapper
stops only the lab app afterward and leaves it installed for manual comparison.
By default, it does not clear data or uninstall any raffle package, change sound/Bluetooth/
accessibility settings, or change global display settings.

For a controlled 60 Hz comparison, add `-Fixed60Hz`. This temporarily sets both
system refresh preferences to 60, validates every reported refresh sample, then
restores and verifies their original values in `finally`. The default run does
not alter those preferences.

Reserve the tablet for this run. The wrapper refuses to take foreground from
another Ruffle app unless `-AllowForegroundHandoff` is supplied after coordinating
device use. Two separate checkouts can build independently, but two tests cannot
reliably share the foreground tablet at the same time.

For an extended feasibility run use `-SecondsPerMode 1800` (about 91 minutes for
three modes). Run in a quiet, controlled device state and repeat in different
mode orders before choosing a renderer on performance grounds. This experiment
is separate from the M6 production media/thermal/recovery acceptance matrix.
For example, repeat with `-ModeOrder 'video,compose,flutter' -Fixed60Hz`.
Measurement uses elapsed wall-clock time. Small `WINTER_START`, `WINTER_SAMPLE`
and `WINTER_COMPLETE` log records retain progress during long runs; the complete
JSON report is written after all modes finish. Display baselines are also saved
locally before a fixed-refresh run changes settings.

## Reading the report

- Flutter build/raster p95 measures Flutter's pipeline only. It excludes native
  Canvas/HWUI, decoder and final compositor work; do not rank the complete
  renderers from these columns alone. The common overlay remains animated.
- p95 retains the most recent 4,096 samples; the over-budget count covers the
  full measured interval and uses a 16.667 ms threshold appropriate to 60 Hz.
- Native Compose reports draw calls and animation progress, not native frame
  deadline misses. Video reports rendered/dropped decoder output frames and
  repeat transitions. A repeat count does not prove a visually perfect seam.
- Process PSS, cumulative process CPU time, battery temperature, charging state
  and thermal status are sampled before, after and every ten seconds. They are
  sampled process/device observations, not GPU-only cost or peak memory.
- The battery broadcast can lag live temperatures. For thermal conclusions,
  separately sample `adb shell dumpsys thermalservice`, using **Current
  temperatures from HAL**, not its cached section. The wrapper only captures
  that service before/after; it does not continuously sample direct sensors.
  Preserve sensor labels and exclude readings collected after the workload stops.
- First native frame/draw latency starts at native-view construction. It is
  distinct from whole-app startup, which is not measured here.
- A short USB-powered profile run cannot establish battery efficiency, sustained
  thermal behaviour, production encrypted-media performance or iOS parity.

Use visual observation or a local screen capture for crop/overlay/loop quality,
and a system trace for native frame pacing before a final architecture decision.
The raw reports and device logs stay local. Summarised evidence belongs in
[the feasibility record](../../docs/winter-background-feasibility.md).
