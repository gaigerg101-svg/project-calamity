#!/usr/bin/env python3
"""Run 52 W: a contact strip of per-tick pictures (the observer's --pics folders or the lead's --joins folders).

  python tools/r52w/strip.py --dir=<folder of NNNN.png> --frames=a:b [--step=1] [--cols=6] [--scale=0.5] [--out=<png>] [--crop=x,y,w,h]
Each cell is labelled with its frame index (one frame = one tick in --pics folders). Frame PRE (60 in --pics) is the first tick of the new scene.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    d = Path(args["dir"])
    a, b = (int(x) for x in args.get("frames", "0:12").split(":"))
    step = int(args.get("step", "1"))
    cols = int(args.get("cols", "6"))
    sc = float(args.get("scale", "0.5"))
    crop = [int(x) for x in args["crop"].split(",")] if args.get("crop") else None
    idx = list(range(a, b, step))
    ims: list[tuple[int, Image.Image]] = []
    for i in idx:
        p = d / f"{i:04d}.png"
        if p.exists():
            im = Image.open(p).convert("RGB")
            if crop:
                im = im.crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
            im = im.resize((max(1, int(im.width * sc)), max(1, int(im.height * sc))), Image.NEAREST)
            ims.append((i, im))
    if not ims:
        print("no frames")
        return 1
    w, h = ims[0][1].size
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * w, rows * (h + 12)), (10, 10, 14))
    dr = ImageDraw.Draw(sheet)
    for n, (i, im) in enumerate(ims):
        x, y = (n % cols) * w, (n // cols) * (h + 12)
        sheet.paste(im, (x, y + 12))
        dr.text((x + 2, y), str(i), fill=(255, 255, 160))
    out = Path(args.get("out", str(d / f"strip_{a}_{b}.png")))
    sheet.save(out)
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
