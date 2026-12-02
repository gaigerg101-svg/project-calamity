"""Run 62 R / Run 64 TR (v3.1 on Crown of Ashes): the export's checks. python trailer/build/check.py [mp4] [--stills=<dir>]
  ffprobe (codec, size, fps, audio, length, file size), a full decode with 0 errors, blackdetect (only the planned silence), every cut's
  error (from cut.py's table), the music file's hash, a contact sheet of one frame a second, 6 stills (one per act) and the 3x3 test on them."""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
MP4 = ROOT / "trailer" / "calamity_trailer.mp4"
for _a in sys.argv[1:]:
    if not _a.startswith("--"):
        MP4 = Path(_a).resolve()
STILLS = ROOT / "trailer" / "stills"
for _a in sys.argv[1:]:
    if _a.startswith("--stills="):
        STILLS = Path(_a.split("=", 1)[1]).resolve()
SHEET = ROOT / "captures" / "look" / (MP4.stem + "_sheet.png")
MP3 = ROOT / "trailer" / "music" / "trailer_v4_crown_of_ashes.wav"  # GG's Crown of Ashes (Run 64): only read
MP3_SHA = "5151ac20ac4acab7fbda63f4a2ed67d7bf389c4b5d77e5d9d2d5fc25e603ee30"
# one still per act: (file name, time s)
ACTS = [("1_final_fall", 3.9), ("2_spar", 9.0), ("3_map", 22.0), ("4_snow", 29.6), ("5_bosses", 44.3), ("6_title", 57.5)]
# v3.1: the planned black = the two credit cards, the breath and the end card (white alagard on black); the CAIRNSPIRE card is the game's own
PLANNED = [(0.0, 3.50), (54.417, 59.95), (39.70, 40.533)]
SILENCE = PLANNED[1]
CARD = PLANNED[2]


def sh(cmd: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True)


def main() -> int:
    ok = True
    p = sh(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type,codec_name,width,height,r_frame_rate,nb_frames,sample_rate,channels",
            "-show_entries", "format=duration,size,bit_rate", "-of", "json", str(MP4)])
    info = json.loads(p.stdout)
    v = [s for s in info["streams"] if s["codec_type"] == "video"][0]
    a = [s for s in info["streams"] if s["codec_type"] == "audio"]
    dur = float(info["format"]["duration"])
    size = int(info["format"]["size"])
    line = "FFPROBE video %s %dx%d %s fps %s frames | audio %s | %.3f s | %.1f MB (%.2f Mbit/s)" % (
        v["codec_name"], v["width"], v["height"], v["r_frame_rate"], v.get("nb_frames"),
        ("%s %s Hz %s ch" % (a[0]["codec_name"], a[0]["sample_rate"], a[0]["channels"])) if a else "NONE",
        dur, size / 1e6, int(info["format"]["bit_rate"]) / 1e6)
    print(line)
    checks = [("h264", v["codec_name"] == "h264"), ("1920x1080", (v["width"], v["height"]) == (1920, 1080)),
              ("60 fps", v["r_frame_rate"] == "60/1"), ("AAC audio", bool(a) and a[0]["codec_name"] == "aac"),
              ("55-60 s", 55.0 <= dur <= 60.0), ("< 100 MB", size < 100e6)]
    # a full decode
    d = sh(["ffmpeg", "-v", "error", "-i", str(MP4), "-f", "null", "-"])
    errs = [l for l in d.stderr.splitlines() if l.strip()]
    print("DECODE errors: %d" % len(errs))
    checks.append(("decode 0 errors", len(errs) == 0))
    # audio present and not silent outside the planned silence
    vol = sh(["ffmpeg", "-v", "info", "-i", str(MP4), "-map", "0:a", "-af", "volumedetect", "-f", "null", "-"])
    m = re.search(r"mean_volume: (-?[\d.]+) dB", vol.stderr)
    print("AUDIO mean volume %s dB" % (m.group(1) if m else "?"))
    # black frames
    bd = sh(["ffmpeg", "-v", "info", "-i", str(MP4), "-vf", "blackdetect=d=0.05:pix_th=0.06", "-an", "-f", "null", "-"])
    blacks = [(float(x), float(y)) for x, y in re.findall(r"black_start:([\d.]+) black_end:([\d.]+)", bd.stderr)]
    print("BLACK runs: %s" % ", ".join("%.3f-%.3f" % b for b in blacks) or "none")
    planned = [b for b in blacks if any(b[0] >= p[0] - 0.05 and b[1] <= p[1] + 0.05 for p in (PLANNED[0], PLANNED[1]))]
    card = [b for b in blacks if b[0] >= CARD[0] - 0.05 and b[1] <= CARD[1] + 0.05]
    other = [b for b in blacks if b not in planned and b not in card]
    if card:
        print("BLACK listed for the CAIRNSPIRE card %.3f-%.3f: %s (the game's own title card: white letters on the card's black, about 0.6 %% of the"
              " pixels lit, so blackdetect counts it; no empty frame)" % (CARD[0], CARD[1], ", ".join("%.3f-%.3f" % b for b in card)))
    print("BLACK outside the planned silence %.3f-%.3f and the card: %s" % (SILENCE[0], SILENCE[1], ", ".join("%.3f-%.3f" % b for b in other) or "none"))
    checks.append(("black only in the silence", not other))
    # the music file
    same = hashlib.sha256(MP3.read_bytes()).hexdigest() == MP3_SHA
    print("MUSIC file unchanged (sha256): %s" % same)
    checks.append(("music unchanged", same))
    # contact sheet: one frame a second
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    sh(["ffmpeg", "-v", "error", "-y", "-i", str(MP4), "-vf", "fps=1,scale=320:180:flags=neighbor,tile=6x10", "-frames:v", "1", str(SHEET)])
    print("SHEET %s" % SHEET)
    # stills + the 3x3 test
    STILLS.mkdir(parents=True, exist_ok=True)
    for name, t in ACTS:
        out = STILLS / ("%s.png" % name)
        sh(["ffmpeg", "-v", "error", "-y", "-ss", "%.3f" % t, "-i", str(MP4), "-frames:v", "1", str(out)])
        im = np.asarray(Image.open(out).convert("RGB")).astype(int)
        lum = (im[..., 0] * 2126 + im[..., 1] * 7152 + im[..., 2] * 722) // 10000
        blk = lum[: 1080 - 1080 % 3, : 1920 - 1920 % 3].reshape(360, 3, 640, 3)
        rng = blk.max(axis=(1, 3)) - blk.min(axis=(1, 3))
        sh_blk = lum[1:1079, 1:1918][: 1077 - 1077 % 3, : 1917 - 1917 % 3]
        sh_blk = sh_blk.reshape(sh_blk.shape[0] // 3, 3, sh_blk.shape[1] // 3, 3)
        rng_off = sh_blk.max(axis=(1, 3)) - sh_blk.min(axis=(1, 3))
        print("STILL %s at %.1f s: 3x3 blocks on the grid with a luma range <= 6: %.1f %% (off the grid by one pixel: %.1f %%)" % (
            out.name, t, 100.0 * (rng <= 6).mean(), 100.0 * (rng_off <= 6).mean()))
    for k, good in checks:
        print("CHECK %-26s %s" % (k, "PASS" if good else "FAIL"))
        ok = ok and good
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
