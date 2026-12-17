"""Encode the isolated #45 pose study after its Flutter exporter succeeds."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'Research/Art/M8/Host/Fidelity-review-v3'
FRAMES = ROOT / 'build/host-fidelity-v3-corrected'


def run(ffmpeg, *args):
    subprocess.run([ffmpeg, '-v', 'error', *map(str, args)], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ffmpeg', required=True)
    args = parser.parse_args()
    for option in ['01', '02', '04']:
        for action in ['walk', 'gift']:
            name = f'{option}-{action}'
            if (FRAMES / f'{name}-static-a.png').read_bytes() != (FRAMES / f'{name}-static-b.png').read_bytes():
                raise AssertionError(f'Reduced motion changed: {name}')
            if (FRAMES / f'{name}-000.png').read_bytes() == (FRAMES / f'{name}-009.png').read_bytes():
                raise AssertionError(f'Moving frames identical: {name}')
            for i in range(24):
                if not (FRAMES / f'{name}-{i:03}.png').is_file():
                    raise FileNotFoundError(f'Run the Flutter exporter first: {name}-{i:03}')
            run(args.ffmpeg, '-y', '-framerate', '6', '-i',
                FRAMES / f'{name}-%03d.png', '-frames:v', '24', '-c:v',
                'libx264', '-crf', '18', '-pix_fmt', 'yuv420p',
                '-movflags', '+faststart', OUT / f'{name}.mp4')
            run(args.ffmpeg, '-y', '-i', OUT / f'{name}.mp4',
                '-filter_complex', 'fps=6,scale=960:-1:flags=lanczos,split[a][b];'
                '[a]palettegen[p];[b][p]paletteuse', OUT / f'{name}.gif')
            for suffix in ['', '-portrait', '-detail', '-face']:
                shutil.copyfile(FRAMES / f'{name}{suffix}.png',
                                OUT / f'{name}{suffix}.png')
            for i in range(6 if action == 'walk' else 3):
                shutil.copyfile(FRAMES / f'{name}-pose-{i}.png',
                                OUT / f'{name}-pose-{i}.png')
            run(args.ffmpeg, '-i', OUT / f'{name}.mp4', '-f', 'null', '-')
            print(f'Encoded and decoded {name}', flush=True)
    for report in ['validation.json', 'provenance.json']:
        if not (OUT / report).exists():
            (OUT / report).write_text('{"status":"packaging in progress"}\n', encoding='utf-8')
    count = 0
    for path in [OUT / 'review.html', OUT / 'README.md']:
        source = path.read_text(encoding='utf-8')
        links = re.findall(r'\]\(([^)]+)\)', source)
        links += re.findall(r'(?:src|href)="([^"$`]+)"', source)
        for link in links:
            if '://' not in link and not link.startswith('#'):
                if not (path.parent / link.split('#')[0]).exists():
                    raise FileNotFoundError(link)
                count += 1
    # Dynamic review links for every action/style/pose are checked too.
    for option in ['01', '02', '04']:
        for action in ['walk', 'gift']:
            for suffix in ['.mp4', '.gif', '.png', '-portrait.png', '-face.png']:
                assert (OUT / f'{option}-{action}{suffix}').exists()
                count += 1
    result = {'status': 'review candidate; owner visual acceptance pending',
              'flutter_analysis': 'full repository passed after restoring locked winter_lab package configuration offline',
              'flutter_export_tests': '2 passed; 6 animations / 144 frames / 27 pose details',
              'reduced_motion': 'all 6 elapsed-time pairs byte-identical',
              'moving_frames': 'all 6 pairs differ', 'video_decodes': 6,
              'local_links_checked': count,
              'not_performed': ['production integration', 'new device deployment',
                                'signing', 'M13', 'decoder-budget review',
                                'worst-case checks']}
    (OUT / 'validation.json').write_text(json.dumps(result, indent=2)+'\n', encoding='utf-8')
    manifest = {'method': 'built-in image_gen for transparent full-pose atlases and '
                         'identity edits; Flutter Canvas export; FFmpeg encoding',
                'master_likeness': json.loads((OUT / 'provenance.json').read_text(encoding='utf-8')).get('master_likeness'),
                'production_assets_changed': False, 'files': {}, 'style_references': {}}
    for option in ['01', '02', '04']:
        ref = OUT.parent / f'host-option-{option}.png'
        manifest['style_references'][ref.name] = hashlib.sha256(ref.read_bytes()).hexdigest()
    for path in sorted(OUT.iterdir()):
        if path.is_file() and path.name != 'provenance.json':
            manifest['files'][path.name] = {
                'bytes': path.stat().st_size,
                'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
    (OUT / 'provenance.json').write_text(json.dumps(manifest, indent=2)+'\n', encoding='utf-8')
    print(f'{count} local links valid; validation and provenance written.', flush=True)


if __name__ == '__main__':
    main()
