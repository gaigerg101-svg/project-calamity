#!/usr/bin/env python3
"""tile: lay PixelLab frames out as a labelled contact sheet for looking (not for the game).

    python -I tools/pixellab/tile.py <out.png> [--scale 3] [--bg 56,54,70] <dir or pngs>... (one row per dir)
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("rows", nargs="+")
    ap.add_argument("--scale", type=int, default=3)
    ap.add_argument("--bg", default="56,54,70")
    ap.add_argument("--crop", action="store_true", help="crop every frame to the union box of all frames")
    a = ap.parse_args()
    bg = tuple(int(v) for v in a.bg.split(","))
    rows: list[list[Image.Image]] = []
    for r in a.rows:
        p = Path(r)
        files = sorted(p.glob("*.png")) if p.is_dir() else [p]
        rows.append([Image.open(f).convert("RGBA") for f in files])
    if a.crop:
        import numpy as np
        x0, y0, x1, y1 = 10**6, 10**6, -1, -1
        for row in rows:
            for im in row:
                ys, xs = np.where(np.array(im)[..., 3] > 0)
                if len(ys):
                    x0, y0, x1, y1 = min(x0, xs.min()), min(y0, ys.min()), max(x1, xs.max()), max(y1, ys.max())
        box = (max(0, x0 - 2), max(0, y0 - 2), x1 + 3, y1 + 3)
        rows = [[im.crop(box) for im in row] for row in rows]
    cw = max(i.width for row in rows for i in row)
    ch = max(i.height for row in rows for i in row)
    k = a.scale
    sheet = Image.new("RGBA", (max(len(r) for r in rows) * (cw * k + 4), len(rows) * (ch * k + 4)), bg + (255,))
    d = ImageDraw.Draw(sheet)
    for ri, row in enumerate(rows):
        for ci, im in enumerate(row):
            cell = Image.new("RGBA", (cw, ch), bg + (255,))
            cell.alpha_composite(im, ((cw - im.width) // 2, ch - im.height))
            sheet.paste(cell.resize((cw * k, ch * k), Image.NEAREST), (ci * (cw * k + 4), ri * (ch * k + 4)))
            d.text((ci * (cw * k + 4) + 3, ri * (ch * k + 4) + 2), str(ci), fill=(255, 255, 0, 255))
    sheet.convert("RGB").save(a.out)
    print(a.out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
