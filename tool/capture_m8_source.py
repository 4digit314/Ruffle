"""Record public-safe source identity; keep APK/raw logs in ignored build/."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('run', type=Path)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
run = args.run.resolve()
if root / 'build' not in run.parents:
    parser.error('Run must be inside this checkout build directory.')
apk = root / 'build/app/outputs/flutter-apk/app-profile.apk'
archive = run / 'measured-app-profile.apk'
if archive.exists() and archive.read_bytes() != apk.read_bytes():
    raise SystemExit('Existing measured APK differs; refusing overwrite.')
shutil.copyfile(apk, archive)
def git(*argv):
    return subprocess.check_output(['git', *argv], cwd=root, encoding='utf-8').strip()
paths = set(git('diff', '--name-only', 'HEAD').splitlines())
paths.update(git('ls-files', '--others', '--exclude-standard').splitlines())
paths = sorted(p for p in paths if p.startswith(('lib/', 'android/', 'integration_test/', 'tool/', 'test/', 'test_driver/'))
               and (root / p).is_file())
record = {
    'baseCommit': git('rev-parse', 'HEAD'),
    'branch': git('branch', '--show-current'),
    'sourceState': 'local uncommitted M8 work, measured before final documentation',
    'apkBytes': archive.stat().st_size,
    'apkSha256': hashlib.sha256(archive.read_bytes()).hexdigest(),
    'files': {p: hashlib.sha256((root / p).read_bytes()).hexdigest() for p in paths},
}
(run / 'source-identity.json').write_text(json.dumps(record, indent=2) + '\n', encoding='utf-8')
print(json.dumps({key: record[key] for key in ('baseCommit', 'branch', 'apkBytes', 'apkSha256')}))
