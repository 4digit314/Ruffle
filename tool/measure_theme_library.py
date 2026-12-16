"""Compare matching universal release APKs without installing them or reading device data."""
import argparse
import hashlib
import json
from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PREFIX = 'assets/flutter_assets/'

def inventory(path):
    with zipfile.ZipFile(path) as archive:
        return {info.filename: {'bytes': info.file_size, 'compressed': info.compress_size,
                'sha256': hashlib.sha256(archive.read(info)).hexdigest()}
                for info in archive.infolist() if not info.is_dir()}

def measure(baseline, packaged, output):
    before, after = inventory(baseline), inventory(packaged)
    catalogue = json.loads((ROOT / 'assets/themes/catalogue.v1.json').read_text(encoding='utf-8'))
    rights = json.loads((ROOT / 'assets/themes/sources-rights.v1.json').read_text(encoding='utf-8'))
    expected = {PREFIX + e['thumbnail'] for e in catalogue['entries']}
    actual = {name for name in after if name.startswith(PREFIX + 'assets/themes/posters/')}
    assert actual == expected
    for entry in catalogue['entries']:
        row = after[PREFIX + entry['thumbnail']]
        assert row['sha256'] == entry['thumbnailSha256'] and row['bytes'] == entry['thumbnailBytes']
    assert not any(name.startswith(PREFIX + 'Research/') or name.startswith(PREFIX + 'build/') for name in after)
    for name in before:
        if name.startswith(PREFIX + 'assets/media/'):
            assert after[name]['sha256'] == before[name]['sha256'], name
    # New Dart imports change libapp.so. Engine/plugin binaries and native DEX must not change.
    native = sorted({name for name in before.keys() | after.keys() if (name.startswith('lib/') and name.endswith('.so') and not name.endswith('/libapp.so')) or (name.startswith('classes') and name.endswith('.dex'))})
    changed_native = [name for name in native if before.get(name, {}).get('sha256') != after.get(name, {}).get('sha256')]
    packs = []
    for pack in rights['packs']:
        keys = [e['thumbnail'] for e in catalogue['entries'] if e['family'] == pack['family']]
        packs.append({'family': pack['family'], 'basePresets': pack['basePresets'],
            'fixedChoices': pack['entries'], 'sourceUTF8Bytes': pack['sourceUTF8Bytes'],
            'sourceGzipBytes': pack['sourceGzipBytes'],
            'posterAPKBytes': sum(after[PREFIX + key]['bytes'] for key in keys),
            'posterAPKCompressedBytes': sum(after[PREFIX + key]['compressed'] for key in keys),
            'newVideoBytes': 0})
    library = {name: value for name, value in after.items() if name.startswith(PREFIX + 'assets/themes/')}
    expected_library = {PREFIX + path.relative_to(ROOT).as_posix(): hashlib.sha256(path.read_bytes()).hexdigest()
                        for path in (ROOT / 'assets/themes').rglob('*') if path.is_file()}
    assert library.keys() == expected_library.keys()
    for name, digest in expected_library.items():
        assert library[name]['sha256'] == digest, name
    aot = [{'abi': name.split('/')[1], 'baselineBytes': before[name]['bytes'],
            'packagedBytes': after[name]['bytes'], 'deltaBytes': after[name]['bytes'] - before[name]['bytes']}
           for name in before if name.endswith('/libapp.so')]
    report = {'workItem': 'RUFFLE-ME-M8-12', 'milestone': 'RUFLE-M8',
        'configuration': 'flutter build apk --release; lib/main.dart; universal armeabi-v7a/arm64-v8a/x86_64; unchanged locked toolchain and debug release signing. Build only, no install.',
        'baseCommit': '28e661a9442a9684b1e5bb6796b97e6f35276cfe',
        'baselineAPKBytes': baseline.stat().st_size, 'baselineAPKSha256': hashlib.sha256(baseline.read_bytes()).hexdigest(),
        'packagedAPKBytes': packaged.stat().st_size, 'packagedAPKSha256': hashlib.sha256(packaged.read_bytes()).hexdigest(),
        'apkDeltaBytes': packaged.stat().st_size - baseline.stat().st_size,
        'libraryAssetBytes': sum(x['bytes'] for x in library.values()),
        'libraryAssetCompressedBytes': sum(x['compressed'] for x in library.values()),
        'libraryAssetFiles': len(library), 'basePresets': 50, 'fixedChoices': 191,
        'newMP4Bytes': 0, 'nativeDependenciesAdded': 0,
        'nativeBinaryAndDexFilesCompared': len(native), 'changedNativeBinaryOrDexFiles': changed_native,
        'aot': aot, 'packs': packs,
        'checks': 'All 194 embedded library asset hashes match the current package, including 191 PNGs and catalogue/rights/licence records; existing assets/media files unchanged; authoring/research/build files excluded.',
        'limits': 'Source gzip is not compiled APK cost. Whole APK delta includes AOT for all three ABIs, icons, manifests, ZIP/signature overhead. No fresh-install device, sustained thermal/memory or physical iOS result is implied. #55/#56 stay open; M6 separate.',
        'ceilingApproval': 'Owner approved integration and size limits on 16 December 2026: 6 MiB compressed library assets, 8 MiB matching universal APK increase, 80 MiB universal APK total; existing 5 MiB per-pack provisional budget retained.',
        'approvedCeilingsBytes': {'compressedLibraryAssets': 6 * 1024**2, 'matchingUniversalAPKIncrease': 8 * 1024**2, 'universalAPKTotal': 80 * 1024**2, 'perProceduralPack': 5 * 1024**2}}
    assert report['libraryAssetCompressedBytes'] <= report['approvedCeilingsBytes']['compressedLibraryAssets']
    assert report['apkDeltaBytes'] <= report['approvedCeilingsBytes']['matchingUniversalAPKIncrease']
    assert report['packagedAPKBytes'] <= report['approvedCeilingsBytes']['universalAPKTotal']
    assert not changed_native, changed_native
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({key: report[key] for key in ['baselineAPKBytes','packagedAPKBytes','apkDeltaBytes','libraryAssetBytes','libraryAssetCompressedBytes','changedNativeBinaryOrDexFiles']}, indent=2))

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('baseline', type=Path)
    parser.add_argument('packaged', type=Path)
    parser.add_argument('--output', type=Path, default=ROOT / 'build/m8-library-package-cost.json')
    args = parser.parse_args()
    measure(args.baseline, args.packaged, args.output)
