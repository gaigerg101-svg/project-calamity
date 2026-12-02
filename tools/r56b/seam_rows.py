#!/usr/bin/env python3
"""Run 56 lane B: hide a vertical seam between a kept picture and its inpainted extension, row by row, in FLAT bands (a sky's gradient
stripes, a lake's surface). For each row: if a window left of the seam and one right of it are each mostly one colour, every pixel of the
right-hand colour from the seam to the picture's end (in that row only) takes the left-hand colour. No pixel is invented.

    python tools/r56b/seam_rows.py <in.png> <out.png> --x=624 [--win=20] [--share=0.6] [--y0=0] [--y1=<h>]
"""
from __future__ import annotations

import sys
from collections import Counter

import numpy as np
from PIL import Image


def main() -> int:
    files = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[1:] if a.startswith("--"))}
    x = int(opts["x"])
    win = int(opts.get("win", 20))
    share = float(opts.get("share", 0.6))
    a = np.asarray(Image.open(files[0]).convert("RGBA")).copy()
    n = 0
    for y in range(int(opts.get("y0", 0)), min(a.shape[0], int(opts.get("y1", a.shape[0])))):
        lw = [tuple(p) for p in a[y, x - win:x]]
        rw = [tuple(p) for p in a[y, x:x + win]]
        cl, nl = Counter(lw).most_common(1)[0]
        cr, nr = Counter(rw).most_common(1)[0]
        if cl == cr or nl < share * win or nr < share * win:
            continue
        row = a[y, x:]
        m = np.all(row == np.array(cr, dtype=a.dtype), axis=1)
        row[m] = np.array(cl, dtype=a.dtype)
        n += 1
    Image.fromarray(a, "RGBA").save(files[1])
    print(files[1], "rows fixed:", n)
    return 0


if __name__ == "__main__":
    sys.exit(main())
