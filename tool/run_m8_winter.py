"""Isolated M8 Galaxy test; raw device evidence stays in ignored build/m8-runs."""
import argparse
import hashlib
import json
import os
import pathlib
import re
import shutil
import statistics
import subprocess
import threading
import time
from datetime import datetime

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--flutter-sdk', required=True)
parser.add_argument('--android-sdk', required=True)
parser.add_argument('--java-home', required=True)
parser.add_argument('--gradle-cache', required=True)
parser.add_argument('--seconds', type=int, default=60)
parser.add_argument('--mode', choices=('smoke', 'probe'), default='smoke')
parser.add_argument('--allow-foreground-handoff', action='store_true')
parser.add_argument('--paired-split', action='store_true', help='Wait for an attended real Android split-screen pair at the end of smoke.')
parser.add_argument('--attended-auth', action='store_true', help='Request real Galaxy admin credential approval during library smoke.')
parser.add_argument('--library', action='store_true', help='Add packaged-library functional checks to the separate smoke phase.')
parser.add_argument('--enable-hcpp', action='store_true', help='Isolated diagnostic opt-in to supported Vulkan/API34+ SurfaceControl composition.')
parser.add_argument('--no-dart-profiler', action='store_true', help='Disable VM CPU sampling for resource measurement; Android process CPU counters remain active.')
args = parser.parse_args()
if not 15 <= args.seconds <= 1800:
    parser.error('--seconds must be 15..1800')
if args.mode == 'smoke' and args.seconds > 120:
    parser.error('Use --mode probe for sustained measurement; integration smoke has a live test frame scheduler.')
root = pathlib.Path(__file__).resolve().parents[1]
adb_path = pathlib.Path(args.android_sdk) / 'platform-tools/adb.exe'
flutter = pathlib.Path(args.flutter_sdk) / 'bin/flutter.bat'
package = 'com.example.ruffle.m8test'
env = dict(os.environ, JAVA_HOME=args.java_home, ANDROID_HOME=args.android_sdk,
           GRADLE_USER_HOME=args.gradle_cache, RUFFLE_M8_ISOLATED='1')
if any(v == '1' for k, v in env.items() if k.startswith('RUFFLE_WP') or k == 'RUFFLE_M5_ISOLATED'):
    raise SystemExit('Another isolation flag is set; use a separate shell for M8.')

def command(argv, *, binary=False, timeout=20):
    result = subprocess.run(list(map(str, argv)), capture_output=True, timeout=timeout,
                            text=not binary, encoding=None if binary else 'utf-8', env=env)
    if result.returncode:
        # Do not echo argv/device identifiers into console summaries.
        raise RuntimeError('A device command failed; inspect local evidence.')
    return result.stdout

devices = command([adb_path, 'devices'])
serials = [line.split()[0] for line in devices.splitlines() if re.search(r'\sdevice$', line)]
if len(serials) != 1:
    raise SystemExit('Exactly one authorised Android device is required.')
def adb(*argv, **kwargs):
    return command([adb_path, '-s', serials[0], *argv], **kwargs)
model = adb('shell', 'getprop', 'ro.product.model').strip()
if model != 'SM-X826B':
    raise SystemExit('The connected device is not the first acceptance Galaxy model.')
foreground = adb('shell', 'dumpsys', 'activity', 'activities')
resumed = next((line for line in foreground.splitlines() if 'topResumedActivity=' in line), '')
if 'com.example.ruffle' in resumed and package not in resumed and not args.allow_foreground_handoff:
    raise SystemExit('Another Ruffle application is foreground; reserve the tablet first.')
run = root / 'build/m8-runs' / datetime.now().strftime('%Y%m%d-%H%M%S')
run.mkdir(parents=True)
report_path = root / 'build/m8-report.json'
report_path.unlink(missing_ok=True)
baselines = {}
rotation_baseline = None
active = threading.Event()
done = threading.Event()
start_time = [None]
thermals = []
errors = []

def paired_tasks(raw):
    # Inspect only the two acceptance tasks; do not export other app inventory.
    result = {}
    blocks = re.split(r'(?m)(?=^\s*\* Task\{)', raw)
    for key, target in (('ruffle', package), ('settings', 'com.android.settings')):
        for block in blocks:
            header = block.splitlines()[0] if block.splitlines() else ''
            if target not in header or 'visible=true' not in header:
                continue
            mode = re.search(r'\bmode=([^ }]+)', header)
            # Use task summary bounds, not an embedded Settings activity's rectangle.
            bounds = re.search(r'(?m)^\s*bounds=\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]', block)
            root_id = re.search(r'\brootTaskId=(\d+)', header)
            stage = re.search(r'\bstage=([^ }]+)', header)
            if mode and bounds and root_id and stage:
                result[key] = {'mode': mode[1], 'bounds': list(map(int, bounds.groups())),
                               'rootTaskId': int(root_id[1]), 'stage': stage[1]}
                break
    return result


def confirmed_pair(tasks):
    if set(tasks) != {'ruffle', 'settings'}:
        return False
    accepted = ('multi-window', 'split-screen-primary', 'split-screen-secondary')
    if any(t['mode'] not in accepted for t in tasks.values()):
        return False
    if (tasks['ruffle']['rootTaskId'] != tasks['settings']['rootTaskId']
            or tasks['ruffle']['stage'] == tasks['settings']['stage']):
        return False
    a, b = tasks['ruffle']['bounds'], tasks['settings']['bounds']
    return (a[2] > a[0] and a[3] > a[1] and b[2] > b[0] and b[3] > b[1]
            and (a[2] <= b[0] or b[2] <= a[0] or a[3] <= b[1] or b[3] <= a[1]))


def thermal_sampler():
    with (run / 'thermal.jsonl').open('w', encoding='utf-8') as output:
        while not done.is_set():
            if not active.wait(.25):
                continue
            if done.is_set():
                break
            try:
                raw = adb('shell', 'dumpsys', 'thermalservice', timeout=8)
                section = raw.split('Current temperatures from HAL:', 1)[1]
                section = section.split('Current cooling devices', 1)[0]
                sensors = [{'celsius': float(v), 'name': name.strip(), 'status': int(status)}
                           for v, name, status in re.findall(
                               r'Temperature\{mValue=([-\d.]+),.*?mName=([^,}]+),\s*mStatus=(\d+)', section)]
                record = {'seconds': time.monotonic() - start_time[0], 'sensors': sensors}
                if active.is_set():
                    thermals.append(record)
                    output.write(json.dumps(record) + '\n')
                    output.flush()
            except Exception as error:
                errors.append(type(error).__name__)
            done.wait(10)

sampler = threading.Thread(target=thermal_sampler, daemon=True)
try:
    rotation_mode = adb('shell', 'wm', 'user-rotation').strip()
    rotation_value = adb('shell', 'settings', 'get', 'system', 'user_rotation').strip()
    if not re.fullmatch(r'free|lock [0-3]', rotation_mode) or not re.fullmatch(r'[0-3]', rotation_value):
        raise RuntimeError('Cannot capture rotation baseline.')
    rotation_baseline = (rotation_mode.split()[0], rotation_value)
    (run / 'rotation-baseline.json').write_text(json.dumps(rotation_baseline), encoding='utf-8')
    for key in ('peak_refresh_rate', 'min_refresh_rate'):
        original = adb('shell', 'settings', 'get', 'system', key).strip()
        if not re.fullmatch(r'null|\d+(?:\.\d+)?', original):
            raise RuntimeError('Cannot capture display baseline.')
        baselines[key] = original
    (run / 'display-baselines.json').write_text(json.dumps(baselines), encoding='utf-8')
    for key in baselines:
        adb('shell', 'settings', 'put', 'system', key, '60.0')
    if args.mode == 'probe':
        adb('shell', 'wm', 'user-rotation', 'lock', '1')
    (run / 'battery-before.txt').write_text(adb('shell', 'dumpsys', 'battery'), encoding='utf-8')
    sampler.start()
    # Stop an isolated probe left foreground by a diagnostic interruption before
    # attaching logcat; pre-launch output must not become this run's samples.
    adb('shell', 'am', 'force-stop', package)
    flutter_args = (['drive', '--no-pub', '--profile', '--driver=test_driver/m8_winter.dart',
                     '--target=integration_test/m8_winter_test.dart', '--keep-app-running']
                    if args.mode == 'smoke' else ['run', '--no-pub', '--profile',
                     '--target=integration_test/m8_winter_probe.dart'])
    if args.library:
        if args.mode != 'smoke':
            raise ValueError('Library functional checks require smoke mode.')
        flutter_args.append('--dart-define=RUFFLE_M8_LIBRARY=true')
    if args.paired_split:
        if args.mode != 'smoke':
            raise ValueError('Paired split is a separate functional smoke check.')
        flutter_args.append('--dart-define=RUFFLE_M8_PAIRED_SPLIT=true')
    if args.attended_auth:
        if not args.library:
            raise ValueError('Attended auth requires library smoke.')
        flutter_args.append('--dart-define=RUFFLE_M8_ATTENDED_AUTH=true')
    if args.enable_hcpp:
        flutter_args.append('--enable-hcpp')
    if args.no_dart_profiler:
        flutter_args.append('--no-enable-dart-profiling')
    invocation = [os.environ.get('COMSPEC', 'cmd.exe'), '/d', '/c', str(flutter), '-v', *flutter_args,
                  f'--dart-define=RUFFLE_M8_SECONDS={args.seconds}', '-d', serials[0]]
    process = subprocess.Popen(invocation, cwd=root, env=env, stdout=subprocess.PIPE,
                               stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace')
    def timeout():
        subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'], capture_output=True)
    watchdog = threading.Timer(args.seconds + 900, timeout)
    watchdog.start()
    probe_complete = False
    try:
        with (run / 'drive.log').open('w', encoding='utf-8') as log:
            for line in process.stdout:
                log.write(line)
                log.flush()
                if 'M8_EVENT ' not in line:
                    continue
                record = json.loads(line.split('M8_EVENT ', 1)[1])
                name = record['event']
                # Ignore stale lifecycle measurements from an older process.
                # Preparation captures/lifecycle checks can precede this start.
                if name in ('sample', 'measurementEnd', 'complete') and start_time[0] is None:
                    continue
                if name == 'background':
                    # Android forbids an ordinary background app from bringing itself forward.
                    # The external device test owns this transition, after the 1.5 s sample.
                    time.sleep(2.5)
                    adb('shell', 'am', 'start', '-n', package + '/com.example.ruffle.MainActivity')
                elif name == 'orientation' and record['name'] in ('portrait', 'landscape'):
                    adb('shell', 'wm', 'user-rotation', 'lock', '0' if record['name'] == 'portrait' else '1')
                elif name == 'pairedSplitReady':
                    print('M8 PAIRED SPLIT READY: place the isolated M8 app beside Settings in Samsung split-screen.', flush=True)
                elif name == 'pairedSplitObserved':
                    raw = adb('shell', 'dumpsys', 'activity', 'activities')
                    tasks = paired_tasks(raw)
                    receipt = {'tasks': {key: {k: v for k, v in task.items() if k != 'rootTaskId'} for key, task in tasks.items()}, 'pairedSplitConfirmed': confirmed_pair(tasks), 'widgetChecks': record}
                    (run / 'paired-split.json').write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
                    if not receipt['pairedSplitConfirmed']:
                        raise RuntimeError('Multi-window observed but a paired split-screen task mode was not confirmed.')
                    print('M8 paired split-screen task and resize/reveal checks confirmed.', flush=True)
                elif name == 'multiWindow':
                    adb('shell', 'am', 'start', '--windowingMode', '5', '-n', package + '/com.example.ruffle.MainActivity')
                elif name == 'lockReady':
                    print('M8 lock check: please unlock the Galaxy after it wakes.', flush=True)
                    adb('shell', 'input', 'keyevent', '223')
                    time.sleep(2)
                    adb('shell', 'input', 'keyevent', '224')
                elif name == 'libraryComplete':
                    checkpoint = json.loads(adb('shell', 'cat', '/sdcard/Android/data/' + package + '/files/m8-probe-report.json'))
                    (run / 'library-checkpoint.json').write_text(json.dumps(checkpoint, indent=2) + '\n', encoding='utf-8')
                    print('M8 functional: ' + json.dumps(record), flush=True)
                elif name in ('libraryProgress', 'authenticationReady', 'lockObserved'):
                    print('M8 functional: ' + json.dumps(record), flush=True)
                elif name == 'backgroundResult':
                    print('M8 background result: ' + json.dumps(record), flush=True)
                elif name == 'start':
                    start_time[0] = time.monotonic()
                    active.set()
                    print(f'M8 hybrid measurement started: {args.seconds} seconds at requested 60 Hz.', flush=True)
                elif name == 'measurementEnd':
                    active.clear()
                    print('M8 measured interval ended; cleaning synthetic state.', flush=True)
                elif name == 'failure':
                    raise RuntimeError('M8 probe failed; inspect local log.')
                elif name == 'complete':
                    active.clear()
                    print('M8 measurement completed; collecting driver report.', flush=True)
                    if args.mode == 'probe':
                        payload = adb('shell', 'cat', '/sdcard/Android/data/' + package + '/files/m8-probe-report.json')
                        report = json.loads(payload)
                        if report.get('binding') != 'WidgetsFlutterBinding':
                            raise RuntimeError('Probe used an unexpected Flutter binding.')
                        (run / 'report.json').write_text(json.dumps(report), encoding='utf-8')
                        probe_complete = True
                        # Terminate only this run's host logger/tool tree after the
                        # app has saved its report and cleaned its synthetic DB.
                        subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'], capture_output=True)
                        break
                elif name == 'capture' and re.fullmatch(r'[A-Za-z0-9_-]+', record['name']):
                    (run / (record['name'] + '.png')).write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
                    print('Captured M8 ' + record['name'] + '.', flush=True)
                elif name == 'sample' and record['seconds'] >= 60 and int(record['seconds']) % 60 < 12:
                    print(f'M8 active sample: {record["seconds"]:.0f}s.', flush=True)
        result = process.wait()
    finally:
        watchdog.cancel()
        if process.poll() is None:
            subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'], capture_output=True)
    if args.mode == 'smoke' and (result or not report_path.exists()):
        raise RuntimeError(f'M8 driver did not pass; inspect {run / "drive.log"}')
    if args.mode == 'probe' and not probe_complete:
        raise RuntimeError(f'M8 probe did not complete; inspect {run / "drive.log"}')
    if args.mode == 'smoke':
        shutil.copyfile(report_path, run / 'report.json')
    report = json.loads((run / 'report.json').read_text(encoding='utf-8'))
    before, after = report['before'], report['after']
    samples = [before, *report['samples'], after]
    if any(abs(s['refreshHz'] - 60) > .5 for s in samples):
        raise RuntimeError('Observed display mode differed from 60 Hz.')
    duration_ms = after['elapsedMs'] - before['elapsedMs']
    memory = [s['pssKiB'] / 1024 for s in samples]
    apk = root / 'build/app/outputs/flutter-apk/app-profile.apk'
    temperatures = {}
    for name in ('AP', 'BAT', 'SKIN'):
        values = [s['celsius'] for t in thermals for s in t['sensors'] if s['name'] == name]
        if values:
            temperatures[name] = {'observedMaxC': max(values), 'lastActiveC': values[-1]}
    summary = {'model': model, 'mode': args.mode, 'binding': report.get('binding', 'integration fullyLive'),
               'requestedSeconds': args.seconds, 'seconds': report['seconds'],
               'warmupSeconds': report.get('warmupSeconds', 5),
               'hcppSupported': report.get('hcppSupported'),
               'hostCache': report.get('hostCache'),
               'hcppCliOptIn': args.enable_hcpp,
               'dartSamplingProfilerDisabled': args.no_dart_profiler,
               'cpuPercentOneCoreBasis': 100 * (after['cpuMs'] - before['cpuMs']) / duration_ms,
               'pssMiB': {'start': memory[0], 'median': statistics.median(memory), 'end': memory[-1],
                          'sampledMin': min(memory), 'sampledMax': max(memory)},
               'processSamples': len(samples), 'allRefreshSamples60Hz': True,
               'thermalStatuses': sorted(set(s['thermalStatus'] for s in samples)),
               'directThermalSamples': len(thermals), 'directThermalErrors': errors,
               'directThermalCoverageSeconds': [thermals[0]['seconds'], thermals[-1]['seconds']] if thermals else [],
               'temperatures': temperatures, 'apkBytes': apk.stat().st_size,
               'apkSha256': hashlib.sha256(apk.read_bytes()).hexdigest(),
               'nativeDraws': after['views'][0]['draws'] - before['views'][0]['draws'],
               'flutterFrames': report['flutterFrames'], 'flutterFramesOver16667us': report['flutterFramesOver16667us'],
               'buildP95ms': report['buildP95ms'], 'rasterP95ms': report['rasterP95ms']}
    tail = [s for s in samples if s['elapsedMs'] >= after['elapsedMs'] - 600_000]
    if len(tail) > 1:
        summary['finalWindow'] = {
            'seconds': (tail[-1]['elapsedMs'] - tail[0]['elapsedMs']) / 1000,
            'cpuPercentOneCoreBasis': 100 * (tail[-1]['cpuMs'] - tail[0]['cpuMs']) /
                (tail[-1]['elapsedMs'] - tail[0]['elapsedMs']),
            'pssMiBStart': tail[0]['pssKiB'] / 1024,
            'pssMiBEnd': tail[-1]['pssKiB'] / 1024,
            'pssMiBMedian': statistics.median(s['pssKiB'] / 1024 for s in tail),
        }
    (run / 'summary.json').write_text(json.dumps(summary, indent=2), encoding='utf-8')
    print(json.dumps(summary, indent=2), flush=True)
    print('M8 Dart checks passed; restoring device preferences.', flush=True)
finally:
    active.clear()
    done.set()
    if sampler.is_alive():
        sampler.join(timeout=10)
    try:
        adb('shell', 'am', 'force-stop', package)
        (run / 'battery-after.txt').write_text(adb('shell', 'dumpsys', 'battery'), encoding='utf-8')
    finally:
        restoration = {}
        if rotation_baseline is not None:
            # 'free' ignores the optional rotation argument: restore the saved
            # lock value first, then re-enable auto-rotation when originally free.
            adb('shell', 'wm', 'user-rotation', 'lock', rotation_baseline[1])
            if rotation_baseline[0] == 'free':
                adb('shell', 'wm', 'user-rotation', 'free')
            restored_mode = adb('shell', 'wm', 'user-rotation').strip()
            restored_value = adb('shell', 'settings', 'get', 'system', 'user_rotation').strip()
            restoration['rotation'] = (restored_mode.split()[0], restored_value) == rotation_baseline
        for key, original in baselines.items():
            if original == 'null':
                adb('shell', 'settings', 'delete', 'system', key)
            else:
                adb('shell', 'settings', 'put', 'system', key, original)
            restored = adb('shell', 'settings', 'get', 'system', key).strip()
            restoration[key] = restored == original
        (run / 'display-restored.json').write_text(json.dumps(restoration), encoding='utf-8')
        if not all(restoration.values()):
            raise RuntimeError('Display settings could not be restored; inspect saved baselines.')
        print('M8 app stopped; original display preferences restored.', flush=True)
print('M8 test passed. Local evidence: ' + str(run), flush=True)
