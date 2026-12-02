#!/usr/bin/env python3
"""Run 56 lane B: a batch's candidates on ONE grid at 1x beside our kept art (LANE_RULES "GENERATIONS"), + a 4x copy for small things.

    python tools/r56b/grid.py <out_1x.png> --kept=<png>[,<png>] <candidate.png> [...] [--cols=N] [--x4]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    out = Path(sys.argv[1])
    kept: list[str] = []
    cands: list[str] = []
    cols = 4
    x4 = False
    for a in sys.argv[2:]:
        if a.startswith("--kept="):
            kept = [k for k in a.split("=", 1)[1].split(",") if k]
        elif a.startswith("--cols="):
            cols = int(a.split("=", 1)[1])
        elif a == "--x4":
            x4 = True
        else:
            cands.append(a)
    ims = [("KEPT " + Path(k).name, Image.open(k).convert("RGBA")) for k in kept] + [(Path(c).stem, Image.open(c).convert("RGBA")) for c in cands]
    cw = max(i.size[0] for _, i in ims) + 8
    ch = max(i.size[1] for _, i in ims) + 20
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * min(cols, len(ims)), ch * rows), (36, 34, 44, 255))
    d = ImageDraw.Draw(sheet)
    for n, (name, im) in enumerate(ims):
        x, y = (n % cols) * cw, (n // cols) * ch
        sheet.alpha_composite(im, (x + 4, y + 16))
        d.text((x + 4, y + 2), name[:40], fill=(255, 255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    if x4:
        sheet.resize((sheet.size[0] * 4, sheet.size[1] * 4), Image.NEAREST).save(str(out).replace("_1x", "_4x"))
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
