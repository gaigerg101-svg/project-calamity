#!/usr/bin/env python3
"""Run 62 lane H: a per-tick sheet of full-frame in-game PNGs (one per tick, sorted by name), cropped to a box, 12 a row, the tick under each,
at 1x (and 3x with --x3), plus the measured "still runs": the longest run of ticks in which the box's pixels do not change by more than
--tol pixels (a held drawing when nothing else moves in the box).
python tools/r62h/sheet_frames.py <dir> <out.png> --crop=x,y,w,h [--every=1] [--tol=12] [--x3] [--cols=12] [--from=0] [--to=9999]"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


def main() -> int:
    d, out = Path(sys.argv[1]), Path(sys.argv[2])
    o = {a[2:].split("=")[0]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[3:] if a.startswith("--")}
    x, y, w, h = (int(v) for v in o["crop"].split(","))
    every = int(o.get("every", "1"))
    tol = int(o.get("tol", "12"))
    cols = int(o.get("cols", "12"))
    fs = sorted(p for p in d.iterdir() if p.suffix == ".png")
    fs = fs[int(o.get("from", "0")):int(o.get("to", "99999"))]
    ims = [np.asarray(Image.open(f).convert("RGB").crop((x, y, x + w, y + h))) for f in fs]
    runs, cur, best, best_at = [], 1, 1, 0
    for i in range(1, len(ims)):
        diff = int((np.abs(ims[i].astype(int) - ims[i - 1].astype(int)).sum(axis=2) > 24).sum())
        if diff <= tol:
            cur += 1
            if cur > best:
                best, best_at = cur, i - cur + 1
        else:
            runs.append(cur)
            cur = 1
    sel = list(range(0, len(ims), every))
    nr = (len(sel) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (w + 1), nr * (h + 11)), (255, 255, 255))
    dr = ImageDraw.Draw(sheet)
    for k, i in enumerate(sel):
        px, py = (k % cols) * (w + 1), (k // cols) * (h + 11)
        sheet.paste(Image.fromarray(ims[i]), (px, py))
        dr.text((px + 1, py + h), "t%d" % i, fill=(0, 0, 0))
    sheet.save(out)
    if "x3" in o:
        sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(str(out).replace("_1x", "_3x"))
    print("%s ticks %d longest still run %d (from t%d)" % (d.name, len(ims), best, best_at))
    return 0


if __name__ == "__main__":
    sys.exit(main())
