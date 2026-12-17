"""Generate a local 1080p M6 fixture and local Dart entry point from Ruffle's original CC0 clip."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import subprocess
import zlib

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("ffmpeg", help="Installed FFmpeg executable")
args = parser.parse_args()
repo = Path(__file__).resolve().parent.parent
output = repo / ".project-setup" / "m6-1080p"
output.mkdir(parents=True, exist_ok=True)
video = output / "synthetic-1080p.mp4"
subprocess.run([
    args.ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-i",
    str(repo / "assets" / "media" / "drift.mp4"), "-vf", "scale=1920:1080",
    "-t", "8", "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "20",
    "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(video),
], check=True)
inspection = subprocess.run([
    args.ffmpeg, "-hide_banner", "-i", str(video), "-frames:v", "1", "-f", "null", "-",
], capture_output=True, text=True, check=True)
if "1920x1080" not in inspection.stderr or "Video: h264" not in inspection.stderr:
    raise RuntimeError("Fixture is not 1920x1080 H.264")
subprocess.run([args.ffmpeg, "-v", "error", "-i", str(video), "-f", "null", "-"], check=True)
contents = video.read_bytes()
if not 0 < len(contents) <= 100 * 1024 * 1024:
    raise RuntimeError("Fixture exceeds the application import bound")
metadata = {"bytes": len(contents), "sha256": hashlib.sha256(contents).hexdigest(),
            "width": 1920, "height": 1080, "duration_seconds": 8, "memory_cycles": 20}
(output / "metadata.json").write_text(json.dumps(metadata, indent=2), encoding="utf-8")
encoded = base64.b64encode(zlib.compress(contents)).decode("ascii")
chunks = "\n".join("    '" + encoded[i:i + 16000] + "'" for i in range(0, len(encoded), 16000))
(output / "main.dart").write_text(
    "import 'dart:convert';\nimport 'dart:io';\nimport 'dart:typed_data';\n"
    "import '../../tool/m6_runtime_probe.dart' as runtime;\n"
    "Future<void> main() => runtime.runRuntimeProbe(\n"
    "  fixture: Uint8List.fromList(ZLibDecoder().convert(base64Decode(\n"
    + chunks + "))), cycles: 20);\n", encoding="utf-8")
print(json.dumps(metadata))
