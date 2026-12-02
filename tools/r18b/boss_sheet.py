#!/usr/bin/env python3
"""Run 18 lane B: capture frames cropped round DESIRE (Bridge log), 3x, names under (its move and the hero's state).
  python -I tools/r18b/boss_sheet.py <stem> <a> <b> [step] [w h] [dy]"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
stem = Path(sys.argv[1])
a, b = int(sys.argv[2]), int(sys.argv[3])
step = int(sys.argv[4]) if len(sys.argv) > 4 else 2
W, H = (int(sys.argv[5]), int(sys.argv[6])) if len(sys.argv) > 6 else (200, 150)
DY = int(sys.argv[7]) if len(sys.argv) > 7 else -60
S, PER = 2, 6
log = json.loads(Path(str(stem) + "_log.json").read_text())
rows = {int(r["f"]): r for r in log["rows"]}
frames = sorted(Path(str(stem) + "_frames").glob("*.png"))
ticks = [t for t in range(a, b + 1, step) if t < len(frames) and t in rows]
sheet = Image.new("RGB", (PER * W * S, ((len(ticks) + PER - 1) // PER) * (H * S + 14)))
d = ImageDraw.Draw(sheet)
for k, t in enumerate(ticks):
    r = rows[t]
    cam = r["Camera"]
    x = r["Desire"]["x"] - cam["x"] + 320
    y = r["Desire"]["y"] - cam["y"] + 180 + DY
    im = Image.open(frames[t]).convert("RGB").crop((int(x - W // 2), int(y - H // 2), int(x + W // 2), int(y + H // 2))).resize((W * S, H * S), Image.NEAREST)
    px, py = (k % PER) * W * S, (k // PER) * (H * S + 14)
    sheet.paste(im, (px, py))
    d.text((px + 2, py + H * S), f"t{t} {r['Desire'].get('move','')} {r['Desire'].get('state','')}", fill=(255, 200, 50))
out = Path(str(stem) + f"_boss_{a}_{b}.png")
sheet.save(out)
print(out, sheet.size)
