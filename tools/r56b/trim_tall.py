#!/usr/bin/env python3
"""Run 56 lane B: take the tall trees out of a looping band (the lead, 17:27: no tall dark tree across the far's face): in every column whose
content rises above --top, the pixels above the local skyline (the median top of the nearby short columns, looped) are cleared, so a poplar
becomes part of the bush line it stood in. No pixel is invented; the band keeps its loop.

    python tools/r56b/trim_tall.py <in.png> <out.png> [--top=125] [--win=40]
"""
from __future__ import annotations

import sys

import numpy as np
from PIL import Image


def main() -> int:
    files = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[1:] if a.startswith("--"))}
    top = int(opts.get("top", 125))
    win = int(opts.get("win", 40))
    a = np.asarray(Image.open(files[0]).convert("RGBA")).copy()
    al = a[..., 3] > 127
    h, w = al.shape
    tops = np.array([int(np.argmax(al[:, x])) if al[:, x].any() else h for x in range(w)])
    tall = tops < top
    n = 0
    for x in np.nonzero(tall)[0]:
        near = [tops[(x + d) % w] for d in range(-win, win + 1) if not tall[(x + d) % w]]
        line = int(np.median(near)) if near else top
        a[:line, x, 3] = 0
        n += 1
    Image.fromarray(a, "RGBA").save(files[1])
    print(files[1], "columns trimmed:", n)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
