#!/usr/bin/env python3
"""Run 46 lane F: contact sheets from a capture folder of r46f_fight.tscn (--shots=<dir>).

  python tools/r46f/sheet.py <dir> --cols=3 --scale=1 [--every=1] [--first=0] [--count=9] [--out=<png>] [--label=1]

Frames are taken in name order (s<seed>_f<tick>_<brain>.png). scale 1 = 1x (the stills); 0.5 = a half-size strip sheet.
"""
from __future__ import annotations

import glob
import os
import sys

from PIL import Image, ImageDraw


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 64
    d = sys.argv[1]
    opts = {a.split("=", 1)[0][2:]: a.split("=", 1)[1] for a in sys.argv[2:] if a.startswith("--") and "=" in a}
    cols = int(opts.get("cols", 3))
    scale = float(opts.get("scale", 1))
    every = int(opts.get("every", 1))
    first = int(opts.get("first", 0))
    count = int(opts.get("count", 9))
    label = opts.get("label", "1") == "1"
    fs = sorted(glob.glob(os.path.join(d, "*.png")))
    fs = [f for f in fs if not os.path.basename(f).startswith("sheet")][first::every][:count]
    if not fs:
        print("no frames")
        return 1
    w0, h0 = Image.open(fs[0]).size
    w, h = int(w0 * scale), int(h0 * scale)
    rows = (len(fs) + cols - 1) // cols
    sh = Image.new("RGB", (w * cols, h * rows))
    for i, f in enumerate(fs):
        im = Image.open(f).convert("RGB")
        if scale != 1:
            im = im.resize((w, h), Image.NEAREST)
        if label:
            ImageDraw.Draw(im).text((3, 3), os.path.basename(f)[:-4], fill=(255, 255, 0))
        sh.paste(im, ((i % cols) * w, (i // cols) * h))
    out = opts.get("out", os.path.join(d, "sheet.png"))
    sh.save(out)
    print(out, len(fs))
    return 0


if __name__ == "__main__":
    sys.exit(main())
