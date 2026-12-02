#!/usr/bin/env python3
"""Run 18 lane B: a 3x contact sheet of capture frames cropped round the hero (from the Bridge log), clip/frame under each.
  python -I tools/r18b/hero_sheet.py <stem> <first_tick> <last_tick> [step] [w h] [dy]
<stem> = the --out of tools/capture.py (uses <stem>_frames/ and <stem>_log.json)."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw

stem = Path(sys.argv[1])
a, b = int(sys.argv[2]), int(sys.argv[3])
step = int(sys.argv[4]) if len(sys.argv) > 4 else 1
W, H = (int(sys.argv[5]), int(sys.argv[6])) if len(sys.argv) > 6 else (96, 80)
DY = int(sys.argv[7]) if len(sys.argv) > 7 else -20
S, PER = 3, 8
log = json.loads(Path(str(stem) + "_log.json").read_text())
rows = {int(r["f"]): r for r in log["rows"]}
frames = sorted((Path(str(stem) + "_frames")).glob("*.png"))
ticks = [t for t in range(a, b + 1, step) if t < len(frames) and t in rows]
n = len(ticks)
sheet = Image.new("RGB", (PER * W * S, ((n + PER - 1) // PER) * (H * S + 14)), (0, 0, 0))
d = ImageDraw.Draw(sheet)
for k, t in enumerate(ticks):
    r = rows[t]
    im = Image.open(frames[t]).convert("RGB")
    cam = r["Camera"]
    hx = r["Hero"]["x"] - cam["x"] + 320
    hy = r["Hero"]["y"] - cam["y"] + 180 + DY
    c = im.crop((int(hx - W // 2), int(hy - H // 2), int(hx + W // 2), int(hy + H // 2))).resize((W * S, H * S), Image.NEAREST)
    x, y = (k % PER) * W * S, (k // PER) * (H * S + 14)
    sheet.paste(c, (x, y))
    v = r.get("Visual", {})
    d.text((x + 2, y + H * S), f"t{t} {v.get('anim','')}:{v.get('frame','')} {r['Hero'].get('state','')}", fill=(255, 200, 50))
out = Path(str(stem) + f"_sheet_{a}_{b}.png")
sheet.save(out)
print(out, sheet.size)
