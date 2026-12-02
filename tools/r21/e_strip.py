"""Run 21 lane E: strips straight from the moves audit's log (no Movie Maker): every tick's exact body pictures (atlas, region, flip, place
relative to his feet), drawn on a plain floor, cropped close round his feet, scaled up. A row per (label, audit json, first tick, last tick).

  python tools/r21/e_strip.py out.png --step=1 --scale=2 "R20 dj=proofs/r21/e/audit_r20.json:490:506" "R21 dj=...:490:506"
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
_img = {}
_logs = {}
BG = (27, 31, 51, 255)
FLOOR = (58, 63, 92, 255)
X0, X1, Y0, Y1 = -44, 44, -72, 6  # the crop round his feet


def atlas(p):
    if p not in _img:
        _img[p] = np.array(Image.open(ROOT / p.replace("res://", "")).convert("RGBA"))
    return _img[p]


def tile(row):
    W, H = X1 - X0, Y1 - Y0
    t = np.zeros((H, W, 4), np.uint8)
    t[:, :] = BG
    t[-Y0:-Y0 + 1, :] = FLOOR
    for L in row.get("lay", []):
        a = atlas(L["p"])
        x, y, w, h = (int(v) for v in L["r"])
        pic = a[y:y + h, x:x + w]
        if L["fl"]:
            pic = pic[:, ::-1]
        ox, oy = int(round(L["x"])) - X0, int(round(L["y"])) - Y0
        for yy in range(h):
            ty = oy + yy
            if ty < 0 or ty >= H:
                continue
            for xx in range(w):
                tx = ox + xx
                if 0 <= tx < W and pic[yy, xx, 3] == 255:
                    t[ty, tx] = pic[yy, xx]
    return t


def main():
    out = sys.argv[1]
    step, scale = 1, 2
    rows = []
    for a in sys.argv[2:]:
        if a.startswith("--step="):
            step = int(a[7:])
        elif a.startswith("--scale="):
            scale = int(a[8:])
        else:
            label, spec = a.split("=", 1)
            path, t0, t1 = spec.rsplit(":", 2)
            if path not in _logs:
                _logs[path] = json.load(open(ROOT / path, encoding="utf-8"))["rows"]
            rows.append((label, [tile(_logs[path][i]) for i in range(int(t0), int(t1) + 1, step)], int(t0)))
    lw = 64
    W = lw + max(len(r[1]) for r in rows) * (X1 - X0 + 2)
    H = len(rows) * (Y1 - Y0 + 12)
    can = np.zeros((H, W, 4), np.uint8)
    can[:, :] = (12, 14, 24, 255)
    for k, (label, tiles, t0) in enumerate(rows):
        y = k * (Y1 - Y0 + 12) + 10
        for j, t in enumerate(tiles):
            x = lw + j * (X1 - X0 + 2)
            can[y:y + t.shape[0], x:x + t.shape[1]] = t
    im = Image.fromarray(can).resize((W * scale, H * scale), Image.NEAREST)
    d = ImageDraw.Draw(im)
    for k, (label, tiles, t0) in enumerate(rows):
        y = (k * (Y1 - Y0 + 12)) * scale
        d.text((4, y + 12 * scale), label, fill=(230, 230, 240))
        for j in range(len(tiles)):
            d.text(((lw + j * (X1 - X0 + 2)) * scale + 2, y), str(t0 + j * step), fill=(150, 150, 170))
    im.save(out)


if __name__ == "__main__":
    main()
