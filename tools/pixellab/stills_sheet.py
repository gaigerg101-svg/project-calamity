#!/usr/bin/env python3
"""stills_sheet: tile the 3x in-game stills of a folder (r12_stills.gd output) into one labelled sheet (Run 12 lane B).

    python -I tools/pixellab/stills_sheet.py <stills dir> <out.png> [--cols 6]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    cols = int(sys.argv[sys.argv.index("--cols") + 1]) if "--cols" in sys.argv else 6
    files = sorted(p for p in src.glob("*.png"))
    ims = [Image.open(p).convert("RGB") for p in files]
    w = max(i.width for i in ims)
    h = max(i.height for i in ims) + 14
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * w, rows * h), (20, 20, 28))
    d = ImageDraw.Draw(sheet)
    for n, (p, im) in enumerate(zip(files, ims)):
        x, y = (n % cols) * w, (n // cols) * h
        sheet.paste(im, (x, y + 14))
        d.text((x + 3, y + 1), p.stem, fill=(255, 235, 120))
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
