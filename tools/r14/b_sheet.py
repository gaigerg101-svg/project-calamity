#!/usr/bin/env python3
"""Run 14 lane B: a contact sheet from a frames dir (f000.png ...), stamped with a title (the git hash).

  python -I tools/r14/b_sheet.py <frames dir> <out.png> [--scale S] [--cols C] [--title T] [--first-label N] [--step N]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def arg(name: str, default: str) -> str:
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def main() -> int:
    d, out = Path(sys.argv[1]), Path(sys.argv[2])
    fs = sorted(d.glob("f*.png"))
    if not fs:
        print("no frames in", d)
        return 1
    scale, cols = int(arg("--scale", "1")), int(arg("--cols", "6"))
    first, step = int(arg("--first-label", "0")), int(arg("--step", "1"))
    title = arg("--title", d.name)
    w, h = 640 * scale, 360 * scale
    rows = (len(fs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (w + 2), 16 + rows * (h + 14)), (20, 20, 20))
    dr = ImageDraw.Draw(sheet)
    dr.text((2, 2), title, fill=(255, 220, 120))
    for k, p in enumerate(fs):
        im = Image.open(p).convert("RGB")
        if scale != 1:
            im = im.resize((w, h), Image.NEAREST)
        x, y = (k % cols) * (w + 2), 16 + (k // cols) * (h + 14)
        sheet.paste(im, (x, y + 14))
        dr.text((x + 2, y + 1), f"t{first + k * step}", fill=(255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
