"""Run 15 lane D: a 12 fps contact sheet (every 5th 60 fps frame) cropped round the hero, at 3x, from a capture.py --keep-frames run.
python tools/r15d/strip.py <stem> <first> <last> [crop_w crop_h]   (stem = proofs/.../name: reads name_frames/ and name_log.json)"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw

stem = Path(sys.argv[1]); a = int(sys.argv[2]); b = int(sys.argv[3])
cw = int(sys.argv[4]) if len(sys.argv) > 4 else 112
ch = int(sys.argv[5]) if len(sys.argv) > 5 else 96
rows = json.load(open(str(stem) + "_log.json"))["rows"]
frames = sorted((stem.parent / (stem.name + "_frames")).glob("f*.png"))
picks = list(range(a, min(b, len(frames) - 1, len(rows) - 1) + 1, 5))
S = 3; cols = 6
sheet = Image.new("RGB", (cols * (cw * S + 4), ((len(picks) + cols - 1) // cols) * (ch * S + 16)), (12, 10, 18))
d = ImageDraw.Draw(sheet)
for k, i in enumerate(picks):
    h = rows[i]["Hero"]; c = rows[i]["Camera"]
    sx = float(h["x"]) - float(c["x"]) + 320; sy = float(h["y"]) - float(c["y"]) + 180
    box = (int(sx - cw / 2), int(sy - ch + 20), int(sx + cw / 2), int(sy + 20))
    im = Image.open(frames[i]).convert("RGB").crop(box).resize((cw * S, ch * S), Image.NEAREST)
    x = (k % cols) * (cw * S + 4); y = (k // cols) * (ch * S + 16)
    sheet.paste(im, (x, y + 14))
    d.text((x + 2, y + 1), "f%d %s vy%.0f" % (i, h.get("state", ""), float(h.get("vy", 0))), fill=(230, 230, 230))
out = str(stem) + "_strip_%d_%d.png" % (a, b)
sheet.save(out); print(out, len(picks), "frames")
