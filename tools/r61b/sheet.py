#!/usr/bin/env python3
"""Run 61 lane B: a contact sheet from a walk's stills between two game times (1x, 4 columns, each frame labelled with its tick).
   python tools/r61b/sheet.py <walk dir> <from_s> <to_s> <out.png> [--every=N]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    d = Path(sys.argv[1]) / "stills"
    a, b = float(sys.argv[2]), float(sys.argv[3])
    out = Path(sys.argv[4])
    every = 1
    for x in sys.argv[5:]:
        if x.startswith("--every="):
            every = int(x.split("=", 1)[1])
    files = []
    for f in sorted(d.iterdir()):
        try:
            tick = int(f.name.split("_", 1)[0])
        except ValueError:
            continue
        if a * 60 <= tick <= b * 60:
            files.append((tick, f))
    files = files[::every]
    if not files:
        print("no stills in range")
        return 1
    cols = 4
    rows = (len(files) + cols - 1) // cols
    sheet = Image.new("RGB", (640 * cols, 372 * rows), (12, 12, 16))
    dr = ImageDraw.Draw(sheet)
    for i, (tick, f) in enumerate(files):
        im = Image.open(f).convert("RGB")
        x, y = (i % cols) * 640, (i // cols) * 372
        sheet.paste(im, (x, y + 12))
        dr.text((x + 4, y), f"{tick / 60.0:.2f} s", fill=(230, 230, 230))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, len(files), "frames")
    return 0


if __name__ == "__main__":
    sys.exit(main())
