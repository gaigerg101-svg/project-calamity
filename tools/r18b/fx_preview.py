#!/usr/bin/env python3
"""Run 18 lane B: every frame of wip fx sheets placed at the hero's boots (pivot on his feet anchor), next to a hero drawing, 4x.
  python -I tools/r18b/fx_preview.py out.png hero_clip hero_frame fx_id [fx_id ...]   (fx from assets/wip/fx/<id>/<id>.png + .json)"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
out, clip, hf, ids = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4:]
S = 4
hm = json.loads((ROOT / "data/anim/hero_pl" / f"{clip}.json").read_text())
cw, chh = hm["cell"]
ax, ay = hm["anchor"]
hero = Image.open(ROOT / "assets/approved/hero_pl" / f"{clip}.png").convert("RGBA").crop((hf * cw, 0, hf * cw + cw, chh))
W, H = 96, 110
rows = []
for fid in ids:
    d = ROOT / "assets/wip/fx" / fid
    if not d.exists():
        d = ROOT / "assets/approved/fx" / fid
    m = json.loads((d / f"{fid}.json").read_text())
    sheet = Image.open(d / f"{fid}.png").convert("RGBA")
    pv = m["meta"]["pixelfx"]["pivot"]
    cells = []
    for fr in m["frames"]:
        f = fr["frame"]
        c = Image.new("RGBA", (W, H), (26, 21, 38, 255))
        fx = sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
        feet = (W // 2, 70)
        c.alpha_composite(fx, (feet[0] - pv[0], feet[1] - pv[1]))
        c.alpha_composite(hero, (feet[0] - ax, feet[1] - ay))
        cells.append(c)
    rows.append((fid, cells))
n = max(len(c) for _, c in rows)
img = Image.new("RGBA", (n * W * S, len(rows) * (H * S + 14)), (0, 0, 0, 255))
dr = ImageDraw.Draw(img)
for r, (fid, cells) in enumerate(rows):
    for k, c in enumerate(cells):
        img.alpha_composite(c.resize((W * S, H * S), Image.NEAREST), (k * W * S, r * (H * S + 14)))
    dr.text((4, r * (H * S + 14) + H * S), fid, fill=(255, 200, 50, 255))
img.save(out)
print(out, img.size)
