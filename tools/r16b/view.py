#!/usr/bin/env python3
"""Run 16 lane B: a labelled contact sheet of loose PNGs (PixelLab candidates, takes), integer scale, on the game's night colour, so every
drawing is looked at before it is kept.

  python -I tools/r16b/view.py <out.png> <scale> <cols> <file> [<file> ...]      (a file may be a glob)
"""
from __future__ import annotations

import glob
import sys
from pathlib import Path

from PIL import Image, ImageDraw

BG = (26, 21, 38, 255)


def main() -> int:
    out, sc, cols = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    files: list[str] = []
    for a in sys.argv[4:]:
        files += sorted(glob.glob(a)) if any(c in a for c in "*?") else [a]
    ims = [Image.open(f).convert("RGBA") for f in files]
    w = max(i.width for i in ims)
    h = max(i.height for i in ims)
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * w * sc, rows * (h * sc + 12)), BG)
    d = ImageDraw.Draw(sheet)
    for k, (f, im) in enumerate(zip(files, ims)):
        x, y = (k % cols) * w * sc, (k // cols) * (h * sc + 12)
        sheet.alpha_composite(im.resize((im.width * sc, im.height * sc), Image.NEAREST), (x, y))
        b = im.getbbox() or (0, 0, 0, 0)
        d.text((x + 2, y + h * sc), "%s  %dx%d" % (Path(f).stem, b[2] - b[0], b[3] - b[1]), fill=(255, 201, 52))
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
