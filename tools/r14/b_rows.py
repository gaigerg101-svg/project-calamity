#!/usr/bin/env python3
"""Run 14 lane B: several frame dirs as rows of one sheet (the laser frames -1..3 in three rooms).

  python -I tools/r14/b_rows.py <out.png> --title T [--scale S] [--first-label N] [--max N] <dir> [<dir> ...]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    a = sys.argv[1:]
    out = Path(a.pop(0))
    opt = {"--title": "", "--scale": "1", "--first-label": "0", "--max": "8"}
    dirs = []
    while a:
        x = a.pop(0)
        if x in opt:
            opt[x] = a.pop(0)
        else:
            dirs.append(Path(x))
    scale, first, mx = int(opt["--scale"]), int(opt["--first-label"]), int(opt["--max"])
    w, h = 640 * scale, 360 * scale
    rows = [sorted(d.glob("f*.png"))[:mx] for d in dirs]
    cols = max((len(r) for r in rows), default=1)
    sheet = Image.new("RGB", (cols * (w + 2), 16 + len(rows) * (h + 14)), (20, 20, 20))
    dr = ImageDraw.Draw(sheet)
    dr.text((2, 2), opt["--title"], fill=(255, 220, 120))
    for j, r in enumerate(rows):
        for k, p in enumerate(r):
            im = Image.open(p).convert("RGB")
            if scale != 1:
                im = im.resize((w, h), Image.NEAREST)
            x, y = k * (w + 2), 16 + j * (h + 14)
            sheet.paste(im, (x, y + 14))
            dr.text((x + 2, y + 1), f"{dirs[j].name}  frame {first + k}", fill=(255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
