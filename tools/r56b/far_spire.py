#!/usr/bin/env python3
"""Run 56 lane B: the Mill Yard far's rock spire ends in a straight vertical cut at x 682 (where the painted picture ended and its inpainted
widening begins; the lead's final-pass look, 19:40). This shaves the spire's right side into a ragged edge: in each row where the spire
(dark) meets something else at the cut, a seeded 2..7 px run left of the cut takes the colour of the first pixel right of the cut.
No pixel is invented (every new pixel is a colour already in its own row).

    python tools/r56b/far_spire.py [--x=682] [--y0=60] [--y1=200]
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[1:] if a.startswith("--"))}
    x, y0, y1 = int(opts.get("x", 682)), int(opts.get("y0", 60)), int(opts.get("y1", 200))
    p = ROOT / "art/arenas/training56/far.png"
    a = np.asarray(Image.open(p).convert("RGBA")).copy()
    rnd = random.Random(682)
    lum = lambda c: 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    w = 4
    n = 0
    for y in range(y0, y1):
        left, right = a[y, x - 1, :3].astype(int), a[y, x, :3].astype(int)
        if lum(left) < 60 and lum(right) - lum(left) > 12:  # dark spire against a lighter sky / slope: a cut
            w = max(2, min(7, w + rnd.choice((-1, 0, 0, 1))))
            a[y, x - w:x, :3] = a[y, x, :3]
            n += 1
    Image.fromarray(a, "RGBA").save(p)
    print(p, "rows shaved:", n)
    import subprocess  # the flat sky rows above the spire: the widening's colour step at the cut (row-wise, flat rows only)
    subprocess.run([sys.executable, str(ROOT / "tools/r56b/seam_rows.py"), str(p), str(p), f"--x={x}", "--y1=70", "--win=12", "--share=0.6"], check=True, capture_output=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
