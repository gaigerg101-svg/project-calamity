#!/usr/bin/env python3
"""Run 63 G: contact sheets of a film folder of tools/r63g/grade_shots (--film=1: a JPEG every 6 ticks = 10 fps).
  python tools/r63g/strip_sheet.py <film dir> [--every=2] [--per=24] [--crop=x,y,w,h]
Writes <film dir>/sheet_NN.jpg: 4 columns at 1x (or the crop at 3x), frame number in each corner's file order.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    d = Path(sys.argv[1])
    every, per, crop = 1, 24, None
    for a in sys.argv[2:]:
        if a.startswith("--every="):
            every = int(a.split("=")[1])
        elif a.startswith("--per="):
            per = int(a.split("=")[1])
        elif a.startswith("--crop="):
            crop = tuple(int(v) for v in a.split("=")[1].split(","))
    files = sorted(d.glob("f*.jpg"))[::every]
    if not files:
        print("no frames in", d)
        return 1
    for k in range(0, len(files), per):
        chunk = files[k:k + per]
        frames = []
        for f in chunk:
            im = Image.open(f).convert("RGB")
            if crop:
                x, y, w, h = crop
                im = im.crop((x, y, x + w, y + h)).resize((w * 3, h * 3), Image.NEAREST)
            frames.append((f.stem, im))
        fw, fh = frames[0][1].size
        cols = 4
        rows = (len(frames) + cols - 1) // cols
        sheet = Image.new("RGB", (fw * cols, (fh + 12) * rows), (12, 12, 16))
        dr = ImageDraw.Draw(sheet)
        for i, (name, im) in enumerate(frames):
            x, y = (i % cols) * fw, (i // cols) * (fh + 12)
            sheet.paste(im, (x, y + 12))
            dr.text((x + 2, y), name, fill=(200, 200, 210))
        out = d / f"sheet_{k // per:02d}.jpg"
        sheet.save(out, quality=88)
        print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
