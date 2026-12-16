"""Fresh-install offline functional M8 phase; never operates on another raffle package."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--flutter-sdk', required=True)
parser.add_argument('--android-sdk', required=True)
parser.add_argument('--java-home', required=True)
parser.add_argument('--gradle-cache', required=True)
parser.add_argument('--split-only', action='store_true', help='Run only the existing winter functional smoke and paired split stage; retain the completed library evidence separately.')
parser.add_argument('--paired-split', action='store_true', help='Add the attended paired split smoke after the full library pass.')
parser.add_argument('--attended-auth', action='store_true')
args = parser.parse_args()
if args.split_only and args.attended_auth:
    parser.error('--attended-auth requires the full library phase')
root = Path(__file__).resolve().parents[1]
adb_path = Path(args.android_sdk) / 'platform-tools/adb.exe'
package = 'com.example.ruffle.m8test'
receipt = root / 'build/m8-library-functional-receipt.json'

def adb(*argv):
    return subprocess.check_output([str(adb_path), *argv], text=True, encoding='utf-8', timeout=30).strip()

devices = [line.split()[0] for line in adb('devices').splitlines() if line.endswith('\tdevice')]
if len(devices) != 1:
    raise SystemExit('Exactly one authorised Android device is required.')
serial = devices[0]
def shell(*argv): return adb('-s', serial, 'shell', *argv)
def packages(): return set(shell('pm', 'list', 'packages', 'com.example.ruffle').splitlines())
if shell('getprop', 'ro.product.model') != 'SM-X826B':
    raise SystemExit('Expected acceptance Galaxy model.')
foreground = next((line for line in shell('dumpsys', 'activity', 'activities').splitlines() if 'topResumedActivity=' in line), '')
if 'com.example.ruffle' in foreground and package not in foreground:
    raise SystemExit('Another raffle app is foreground; reserve the tablet first.')
before = packages() - {'package:' + package}
network = {key: shell('settings', 'get', 'global', key) for key in ('wifi_on', 'mobile_data')}
if network['wifi_on'] not in ('0', '1', '2') or network['mobile_data'] not in ('0', '1'):
    raise SystemExit('Unexpected network baseline; no settings changed.')
result = {'networkBaseline': network, 'scope': 'Isolated M8 profile functional harness; real production widgets/renderers and synthetic encrypted state. Not final signed-release or M6 acceptance.'}
try:
    shell('svc', 'wifi', 'disable')
    shell('svc', 'data', 'disable')
    time.sleep(3)
    wifi_status = shell('cmd', 'wifi', 'status').splitlines()[0]
    assert 'disabled' in wifi_status.lower(), 'Wi-Fi remains active'
    result['networkSettingsDuringOffline'] = {key: shell('settings', 'get', 'global', key) for key in network}
    result['wifiDisabledVerified'] = True
    connectivity = shell('dumpsys', 'connectivity')
    assert 'Active default network: none' in connectivity, 'A default network remains active'
    result['offlineDefaultNetworkAbsent'] = True
    if 'package:' + package in packages():
        shell('am', 'force-stop', package)
        assert adb('-s', serial, 'uninstall', package) == 'Success'
    assert 'package:' + package not in packages()
    result['freshIsolatedInstall'] = True
    print('M8 offline radios verified; fresh isolated functional install starting.', flush=True)
    command = [sys.executable, str(root / 'tool/run_m8_winter.py'),
        '--flutter-sdk', args.flutter_sdk, '--android-sdk', args.android_sdk,
        '--java-home', args.java_home, '--gradle-cache', args.gradle_cache,
        '--mode', 'smoke', '--seconds', '15']
    if not args.split_only: command.append('--library')
    if args.paired_split or args.split_only: command.append('--paired-split')
    if args.attended_auth: command.append('--attended-auth')
    code = subprocess.call(command, cwd=root)
    result['functionalExitCode'] = code
    apk = root / 'build/app/outputs/flutter-apk/app-profile.apk'
    if apk.exists():
        result['apkSha256'] = hashlib.sha256(apk.read_bytes()).hexdigest()
    if code != 0: raise RuntimeError('Functional phase failed; inspect ignored local run evidence.')
finally:
    shell('am', 'force-stop', package)
    for key, service in (('wifi_on', 'wifi'), ('mobile_data', 'data')):
        shell('svc', service, 'enable' if network[key] in ('1', '2') else 'disable')
    time.sleep(3)
    result['networkRestored'] = {key: shell('settings', 'get', 'global', key) == value for key, value in network.items()}
    if 'package:' + package in packages():
        result['isolatedAppRemoved'] = adb('-s', serial, 'uninstall', package) == 'Success'
    result['otherRufflePackageInventoryUnchanged'] = packages() == before
    receipt.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(result, indent=2), flush=True)
    if not all(result['networkRestored'].values()) or not result['otherRufflePackageInventoryUnchanged']:
        raise RuntimeError('Restoration/inventory check failed; inspect local receipt.')
