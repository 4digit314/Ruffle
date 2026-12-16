"""Run the local original winter lab with the normal-binding driver; no M6 app operations."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--android-sdk', required=True)
parser.add_argument('--lab', type=Path, required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
lab = args.lab.resolve()
if (root / 'build').resolve() not in lab.parents:
    raise SystemExit('Use the isolated reference-lab copy under this checkout build directory.')
apk = lab / 'build/app/outputs/flutter-apk/app-profile.apk'
package = 'com.example.ruffle.winter_lab'
if 'applicationId = "' + package + '"' not in (lab / 'android/app/build.gradle.kts').read_text(encoding='utf-8'):
    raise SystemExit('Unexpected lab application ID.')
adb_path = Path(args.android_sdk) / 'platform-tools/adb.exe'
def adb(*a): return subprocess.check_output([str(adb_path), *a], text=True, encoding='utf-8', timeout=40).strip()
devices = [l.split()[0] for l in adb('devices').splitlines() if l.endswith('\tdevice')]
if len(devices) != 1: raise SystemExit('Exactly one authorised Android device is required.')
serial = devices[0]
def shell(*a): return adb('-s', serial, 'shell', *a)
if shell('getprop', 'ro.product.model') != 'SM-X826B': raise SystemExit('Expected acceptance Galaxy.')
foreground = next((l for l in shell('dumpsys','activity','activities').splitlines() if 'topResumedActivity=' in l),'')
if 'com.example.ruffle' in foreground: raise SystemExit('A raffle app is foreground; finish the other phase first.')
before = set(shell('pm','list','packages','com.example.ruffle').splitlines())
if 'package:' + package in before: raise SystemExit('Lab package already exists; preserve its state and use a clean reserved device.')
run = root / 'build/m8-normal-renderers'
run.mkdir(parents=True, exist_ok=True)
baselines = {k: shell('settings','get','system',k) for k in ('peak_refresh_rate','min_refresh_rate')}
rotation = (shell('wm','user-rotation').split()[0], shell('settings','get','system','user_rotation'))
record = {'scope':'Original #43 scene; normal binding and real timers. Short regression evidence, not a renderer ranking or production performance comparison.',
          'apkSha256':hashlib.sha256(apk.read_bytes()).hexdigest(), 'modeOrder':['flutter','compose','video']}
try:
    for key in baselines: shell('settings','put','system',key,'60.0')
    shell('wm','user-rotation','lock','1')
    assert adb('-s',serial,'install','-r',str(apk)).endswith('Success')
    shell('am','start','-n',package + '/com.example.ruffle.winter_lab.MainActivity')
    time.sleep(2)
    pid = shell('pidof',package)
    if not pid.isdigit(): raise RuntimeError('No unique lab process.')
    log = subprocess.Popen([str(adb_path),'-s',serial,'logcat','-v','raw','--pid='+pid],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding='utf-8',errors='replace')
    import threading
    watchdog = threading.Timer(240, log.terminate)
    watchdog.start()
    complete = False
    try:
        with (run/'logcat.txt').open('w',encoding='utf-8') as output:
            for line in log.stdout:
                output.write(line); output.flush()
                if 'WINTER_NORMAL_' in line: print(line.strip(),flush=True)
                if 'WINTER_NORMAL_FAILURE' in line: break
                if 'WINTER_NORMAL_COMPLETE' in line:
                    complete = True; break
    finally:
        watchdog.cancel();log.terminate();log.wait(timeout=10)
    if not complete: raise RuntimeError('Normal-binding renderer checks did not complete.')
    report=json.loads(shell('cat','/sdcard/Android/data/'+package+'/files/m8-normal-renderers.json'))
    assert report['binding']=='WidgetsFlutterBinding'
    for row in report['reports']:
        for sample in [row['before'],*row['samples'],row['after']]:
            assert abs(sample['native']['refreshHz']-60)<.5
        first,last=row['before']['native'],row['after']['native']
        row['cpuPercentOneCoreBasis']=100*(last['processCpuMs']-first['processCpuMs'])/(last['elapsedMs']-first['elapsedMs'])
    (run/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    record['passed']=True
finally:
    shell('am','force-stop',package)
    for key,value in baselines.items():
        shell('settings','delete' if value=='null' else 'put','system',key,*([] if value=='null' else [value]))
    shell('wm','user-rotation','lock',rotation[1])
    if rotation[0]=='free':shell('wm','user-rotation','free')
    record['displayRestored']={key:shell('settings','get','system',key)==value for key,value in baselines.items()}
    record['displayRestored']['rotation']=(shell('wm','user-rotation').split()[0],shell('settings','get','system','user_rotation'))==rotation
    if 'package:'+package in set(shell('pm','list','packages',package).splitlines()):
        record['labRemoved']=adb('-s',serial,'uninstall',package)=='Success'
    record['otherRufflePackageInventoryUnchanged']=set(shell('pm','list','packages','com.example.ruffle').splitlines())==before
    (run/'receipt.json').write_text(json.dumps(record,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(record,indent=2),flush=True)
    assert all(record['displayRestored'].values()) and record['otherRufflePackageInventoryUnchanged']
