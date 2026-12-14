# WP13 Android playback validation

Run the integration test only on a device suitable for isolated test data. It uses the `com.example.ruffle.wp13test` application ID when `RUFFLE_WP13_ISOLATED=1`; check that this package is not already installed before starting, to avoid replacing existing data. The test creates synthetic event data and removes its temporary database.

The fixture is a generated MP4 compressed with zlib and passed as a Dart define. For example, with FFmpeg, Python and the configured Flutter toolchain available in PowerShell:

```powershell
$fixtureDir = Join-Path $env:TEMP ('ruffle-video-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixtureDir | Out-Null
$video = Join-Path $fixtureDir 'synthetic.mp4'
$defines = Join-Path $fixtureDir 'defines.json'
ffmpeg -v error -f lavfi -i 'color=c=blue:size=640x360:rate=30' -t 12 -c:v libx264 -g 1 -preset ultrafast -pix_fmt yuv420p -movflags +faststart -y $video
python -c "import sys,zlib,base64,json,pathlib; b=pathlib.Path(sys.argv[1]).read_bytes(); pathlib.Path(sys.argv[2]).write_text(json.dumps({'RUFFLE_SYNTHETIC_MP4':base64.b64encode(zlib.compress(b)).decode()}),encoding='utf-8')" $video $defines
$env:RUFFLE_WP13_ISOLATED = '1'
flutter drive --profile --no-pub --driver=test_driver/integration_test.dart --target=integration_test/wp13_playback_test.dart "--dart-define-from-file=$defines"
Remove-Item -LiteralPath $video, $defines -Force
Remove-Item -LiteralPath $fixtureDir -Force
```

The video must exceed the encrypted media chunk size. The test verifies playback readiness and the native first-rendered-frame callback, an explicit read spanning two encrypted chunks, a native seek with a reported playback position, and the raffle controls. The direct read does not prove that the Android decoder itself crossed that boundary. Profile-mode test results do not replace release-device, lifecycle-interruption, long-duration, or representative-media validation.

For the OS lifecycle variant, include "RUFFLE_OS_LIFECYCLE": "true" in the Dart defines file. When the test prints `RUFFLE_READY_FOR_OS_BACKGROUND`, use ADB to send the device to Home and restore the isolated `com.example.ruffle.wp13test` launcher. The test observes the background transition, waits for storage recovery, and requires explicit Resume. This uses synthetic data and a test key store; it is not a force-stop test.

The separate `tool/wp13_force_stop_probe.dart` entry point checks committed-draw recovery with the real Android key store. Build it in profile mode with `RUFFLE_WP13_ISOLATED=1` and verify `com.example.ruffle.wp13test` is absent before installing. Launch the isolated app and wait for `RUFFLE_FORCE_STOP_COMMITTED` in its process-scoped log, then force-stop that package with ADB and launch it again. `RUFFLE_FORCE_STOP_RECOVERED` confirms that the new process opened the encrypted database, recovered the presentation to a non-running state, and saw the same pending draw and remaining ticket. Remove only the isolated app that this test installed. The probe uses synthetic records and a fake available-space measurement; it does not test a force-stop before or during commit or physical power loss.
Add `--dart-define=RUFFLE_MAXIMUM_POOL=true` when building the force-stop probe to exercise a synthetic 100,000-ticket pool. The reported setup-and-draw duration includes pool creation, session insertion and the draw, and excludes fixture seeding and recovery. This is a single profile-mode measurement, not a performance guarantee.

Add `--dart-define=RUFFLE_INTERRUPT_TRANSACTION=true` to leave a synthetic ticket-pool deletion open after the committed draw. Wait for `RUFFLE_TRANSACTION_OPEN` before force-stopping; the recovery checks verify that deletion rolled back. This interrupts a separate synthetic transaction, not the draw command during commit.
