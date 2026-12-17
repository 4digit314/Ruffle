"""Prepare the published historical lab for exact-source #55 normal-binding replay.
Creates only a new ignored build copy; does not build/install or operate a device.
"""
import hashlib
import json
from pathlib import Path
import shutil

root = Path(__file__).resolve().parents[1]
source = root / 'experiments/winter_lab'
target = root / 'build/m8-renderer-lab'
manifest = json.loads((root / 'Research/Measurements/M8/2026-12-16-closeout/reference-lab.json').read_text(encoding='utf-8'))
reference = json.loads((root / 'Research/Measurements/M8/2026-12-16-library-galaxy/normal-renderers-source.json').read_text(encoding='utf-8'))
def digest(raw): return hashlib.sha256(raw).hexdigest()
if target.exists():
    raise SystemExit('Preserve the existing build/m8-renderer-lab copy; preparation refuses to overwrite it.')
for record in manifest['files']:
    path = (source / record['path']).resolve()
    if source.resolve() not in path.parents or digest(path.read_bytes()) != record['sha256']:
        raise SystemExit('Reference inventory/hash mismatch: ' + record['path'])
for name, expected in reference['referenceHashes'].items():
    if digest((source / name).read_bytes()) != expected:
        raise SystemExit('Measured reference hash mismatch: ' + name)
for record in manifest['files']:
    destination = target / record['path']
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source / record['path'], destination)
main = target / 'android/app/src/main/kotlin/com/example/ruffle/winter_lab/MainActivity.kt'
raw = main.read_bytes()
marker = b'                "snapshot" -> {'
assert raw.count(marker) == 1
hook = b'                "saveReport" -> { java.io.File(getExternalFilesDir(null), "m8-normal-renderers.json").writeText(call.arguments as String); result.success(null) }\n'
raw = raw.replace(marker, hook + marker).replace(b'\r\n', b'\n').replace(b'\n', b'\r\n')
assert digest(raw) == reference['measuredMainActivitySha256']
main.write_bytes(raw)
driver = (root / 'tool/m8_three_renderer_probe.dart.in').read_bytes().replace(b'\r\n', b'\n').replace(b'\n', b'\r\n')
assert digest(driver) == reference['measuredDriverSha256']
(target / 'lib/normal_probe.dart').write_bytes(driver)
print('Prepared ignored lab copy: all reference hashes and exact measured normal-binding driver/native hook verified.')
