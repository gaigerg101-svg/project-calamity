#!/usr/bin/env python3
"""capture_stills: a stills page from a capture: the hero (cropped around him, 3x as captured) on chosen ticks, labelled with the clip the engine showed.

    python -I tools/pixellab/capture_stills.py proofs/r6/hero/sword_dirs.mp4 proofs/r6/hero/sword_dirs_log.json out.png 190 214 346 ...
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

mp4, logp, out = sys.argv[1], sys.argv[2], sys.argv[3]
ticks = [int(t) for t in sys.argv[4:]]
rows = json.load(open(logp, encoding="utf-8"))["rows"]
tiles = []
with tempfile.TemporaryDirectory() as td:
    for t in ticks:
        png = Path(td) / f"f{t}.png"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", mp4, "-vf", f"select=eq(n\,{t})", "-vframes", "1", str(png)], check=True)
        im = Image.open(png).convert("RGB")
        r = rows[min(t, len(rows) - 1)]
        cam, h, vis = r["Camera"], r["Hero"], r["Visual"]
        k = im.width // 640
        sx = (h["x"] - cam["x"] + 320.0) * k
        sy = (h["y"] - cam["y"] + 180.0) * k
        box = (int(sx - 32 * k), int(sy - 66 * k), int(sx + 32 * k), int(sy + 6 * k))
        tile = im.crop(box).resize((64 * 3, 72 * 3), Image.NEAREST) if k != 3 else im.crop(box)
        d = ImageDraw.Draw(tile)
        d.rectangle((0, 0, tile.width, 22), fill=(20, 20, 30))
        d.text((3, 2), f"t{t} {vis['anim']} {vis['frame']}", fill=(255, 235, 120))
        d.text((3, 12), f"legs {vis['legs']}", fill=(160, 255, 190))
        tiles.append(tile)
W = sum(t.width for t in tiles[:6])
rowsn = (len(tiles) + 5) // 6
sheet = Image.new("RGB", (6 * tiles[0].width, rowsn * tiles[0].height), (30, 30, 44))
for i, t in enumerate(tiles):
    sheet.paste(t, ((i % 6) * t.width, (i // 6) * t.height))
sheet.save(out)
print(out, sheet.size)
