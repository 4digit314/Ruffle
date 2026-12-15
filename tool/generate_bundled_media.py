"""Reproduce Ruffle's original CC0 media; requires a local FFmpeg executable."""
import argparse
import math
from pathlib import Path
import struct
import subprocess
import wave
import zlib

parser = argparse.ArgumentParser()
parser.add_argument("ffmpeg", help="Path to an installed FFmpeg executable")
args = parser.parse_args()
root = Path(__file__).resolve().parent.parent / "assets" / "media"
root.mkdir(parents=True, exist_ok=True)

# A procedural still with generous contrast behind the presentation overlays.
width, height = 1280, 720
rows = bytearray()
for y in range(height):
    rows.append(0)
    for x in range(width):
        glow = max(0, 1 - math.hypot((x-width*.72)/width, (y-height*.3)/height))
        rows.extend((int(12+12*glow), int(20+20*glow), int(45+45*glow)))
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind+data))
(root / "still.png").write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width,height,8,2,0,0,0)) + chunk(b"IDAT",zlib.compress(rows,9)) + chunk(b"IEND", b""))

for name, expressions in [
    ("drift", "r='20+8*sin(X/190+T)':g='28+12*sin(Y/160+T)':b='68+24*sin((X+Y)/360+T)'"),
    ("aurora", "r='34+16*sin((X-Y)/280+T)':g='35+18*sin(X/300-T)':b='64+28*sin(Y/220+T)'"),
]:
    subprocess.run([args.ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-f", "lavfi", "-i",
        "color=c=black:s=1280x720:r=30:d=8,geq=" + expressions,
        "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "20", "-pix_fmt", "yuv420p",
        "-movflags", "+faststart", str(root / (name+".mp4"))], check=True)

# A quiet original three-note cue; no downloaded recordings or third-party score.
rate = 44100
with wave.open(str(root / "celebration.wav"), "wb") as sound:
    sound.setnchannels(1); sound.setsampwidth(2); sound.setframerate(rate)
    frames = bytearray()
    for i in range(int(rate*.9)):
        t = i/rate
        sample = 0.0
        for start, frequency in [(0,523.251),(.15,659.255),(.3,783.991)]:
            age = t-start
            if age >= 0:
                envelope = min(1,age/.015) * math.exp(-age*7)
                sample += .12 * envelope * math.sin(2*math.pi*frequency*age)
        frames.extend(struct.pack("<h", max(-32767,min(32767,int(sample*32767)))))
    sound.writeframes(frames)
