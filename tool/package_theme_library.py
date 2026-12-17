"""Package derived approved posters and sanitised rights; never edits source artwork.

First run: flutter test --no-pub tool/package_theme_posters_test.dart
Then: python tool/package_theme_library.py
Audit: python tool/package_theme_library.py --verify-only
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'assets/themes'
PACKS = {
    'winter': ('winter', 'Research/Art/M8/winter-v1-provenance.json', 58),
    'christmas': ('christmas', 'Research/Art/M8/Christmas-v2/provenance.json', 65),
    'britain': ('britain', 'Research/Art/M8/Britain-v2/provenance.json', 66),
    'estonia': ('estonia', 'Research/Art/M8/Estonia-v2/provenance.json', 67),
    'denmark': ('denmark', 'Research/Art/M8/Denmark-v2/provenance.json', 68),
    'france': ('france', 'Research/Art/M8/France-v1/provenance.json', 64),
    'germany': ('germany', 'Research/Art/M8/Germany-v1/provenance.json', 69),
    'christmasLocations': ('christmas_location', 'Research/Art/M8/Christmas-locations-v1/provenance.json', 70),
}

def source(path):
    raw = (ROOT / path).read_text(encoding='utf-8').encode('utf-8')
    return {'path': path, 'sha256': hashlib.sha256(raw).hexdigest()}, raw

def verify():
    catalog = json.loads((OUT / 'catalogue.v1.json').read_text(encoding='utf-8'))
    rights = json.loads((OUT / 'sources-rights.v1.json').read_text(encoding='utf-8'))
    assert catalog['version'] == 1 and len(catalog['entries']) == 191
    assert len({e['key'] for e in catalog['entries']}) == 191
    assert len({e['baseKey'] for e in catalog['entries']}) == 50
    for e in catalog['entries']:
        raw = (ROOT / e['thumbnail']).read_bytes()
        assert len(raw) == e['thumbnailBytes']
        assert hashlib.sha256(raw).hexdigest() == e['thumbnailSha256'], e['key']
        assert (ROOT / e['provenance']).is_file()
    for pack in rights['packs']:
        for record in pack['sources']:
            assert source(record['path'])[0] == record
        assert pack['sourceGzipBytes'] + pack['thumbnailBytes'] < 5 * 1024 * 1024
    for record in rights['sharedSources']:
        assert source(record['path'])[0] == record
    assert {p.name for p in (OUT / 'posters').iterdir()} == {
        Path(e['thumbnail']).name for e in catalog['entries']}
    print('Verified 191 offline posters, 50 base keys, eight source/rights packs and current source hashes.')

def package():
    incoming = ROOT / 'build/m8-library-posters'
    catalog = json.loads((incoming / 'catalogue.json').read_text(encoding='utf-8'))
    assert len(catalog['entries']) == 191
    (OUT / 'posters').mkdir(parents=True, exist_ok=True)
    for entry in catalog['entries']:
        name = entry['key'] + '.png'
        raw = (incoming / name).read_bytes()
        assert raw[:8] == b'\x89PNG\r\n\x1a\n'
        assert entry['thumbnail'] == 'assets/themes/posters/' + name
        shutil.copyfile(incoming / name, ROOT / entry['thumbnail'])
        entry['thumbnailBytes'] = len(raw)
        entry['thumbnailSha256'] = hashlib.sha256(raw).hexdigest()
    catalog['workItem'] = 'RUFFLE-ME-M8-12'
    catalog['sourceRights'] = 'assets/themes/sources-rights.v1.json'
    catalog['keyPolicy'] = 'Exact compiled keys only. Authored base keys retain their approved default lighting; other fixed lighting choices have explicit lighting suffixes. No saved key is renamed or reinterpreted.'
    catalog['costBoundary'] = 'Posters are bundled 320x200 thumbnails; runtime posters and short roles are procedural. No new MP4 or native dependency. Source gzip is not APK cost; final APK comparison is in the M8 library delivery record.'
    packs = []
    for family, (stem, provenance, pr) in PACKS.items():
        original = json.loads((ROOT / provenance).read_text(encoding='utf-8'))
        paths = [f'lib/features/media/application/{stem}_theme.dart',
                 f'lib/features/media/presentation/{stem}_scene.dart']
        if family != 'winter':
            paths.insert(1, f'lib/features/media/presentation/{stem}_artwork.dart')
        else:
            paths.insert(1, 'lib/features/media/application/winter_scene_contract.dart')
        data = [source(p) for p in paths]
        raw = b''.join(x[1] for x in data)
        entries = [e for e in catalog['entries'] if e['family'] == family]
        packs.append({'family': family, 'approvalPR': f'https://github.com/4digit314/Ruffle/pull/{pr}',
            'provenance': provenance, 'rights': original.get('rights', 'Original owner-approved Ruffle procedural artwork and host; see source provenance.'),
            'references': original.get('references', []),
            'sources': [x[0] for x in data], 'sourceUTF8Bytes': len(raw),
            'sourceGzipBytes': len(gzip.compress(raw, mtime=0)),
            'entries': len(entries), 'basePresets': len({e['baseKey'] for e in entries}),
            'thumbnailBytes': sum(e['thumbnailBytes'] for e in entries), 'newVideoBytes': 0})
    shared = ['lib/features/media/application/scene_contract.dart',
              'lib/features/media/application/host_motion.dart',
              'lib/features/media/application/winter_clock.dart',
              'lib/features/media/presentation/host_rig.dart',
              'lib/features/media/application/theme_library.dart',
              'lib/features/media/application/bundled_media.dart',
              'lib/features/media/presentation/bundled_theme_scene.dart',
              'lib/features/media/presentation/theme_library_picker.dart',
              'lib/features/media/presentation/media_assignments_screen.dart',
              'lib/features/raffle/presentation/media_surface.dart',
              'lib/features/raffle/presentation/winter_glow.dart']
    rights = {'version': 1, 'workItem': 'RUFFLE-ME-M8-12',
        'artApproval': 'All included artwork and lighting choices owner-approved through the linked merged PRs. Owner approved library integration and total size ceilings on 16 December 2026; see the issue #54 delivery record.',
        'sourceHashEncoding': 'SHA-256 of UTF-8 bytes with CRLF normalised to LF; thumbnail hashes are byte-exact. Historical authoring manifests describe their authoring revisions; this manifest hashes the packaged runtime sources.',
        'sharedSources': [source(p)[0] for p in shared], 'packs': packs,
        'totalThumbnailBytes': sum(e['thumbnailBytes'] for e in catalog['entries']),
        'newVideoBytes': 0, 'nativeDependenciesChanged': False,
        'privacy': 'No raw portraits, event/guest data, user imports, device logs, signing material or third-party fonts. No downloaded photos, music or TV footage. Procedural roles are silent; existing app sound settings and imported encrypted paths remain unchanged.'}
    for name, value in [('catalogue.v1.json', catalog), ('sources-rights.v1.json', rights)]:
        (OUT / name).write_text(json.dumps(value, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    (OUT / 'LICENSE.md').write_text(
        '# Ruffle approved theme library v1\n\n'
        'Original Ruffle procedural artwork and articulated host, approved by the owner through the linked source PRs. '
        'Posters are derived offline from those compiled renderers. No website imagery, private source portraits, third-party fonts, TV footage or music are redistributed. '
        'The source/rights manifest retains pack context references; those references do not license copying external imagery. '
        'Existing media in assets/media retains its separate licence record.\n', encoding='utf-8')
    verify()

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--verify-only', action='store_true')
    args = parser.parse_args()
    verify() if args.verify_only else package()
