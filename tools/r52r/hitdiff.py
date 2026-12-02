"""Run 52 R: the ticks where two in-game per-tick capture folders differ (row ON vs OFF): python tools/r52r/hitdiff.py <on dir> <off dir>"""
from __future__ import annotations

import glob
import sys

import numpy as np
from PIL import Image


def load(d: str) -> dict[int, str]:
    out = {}
    for f in glob.glob(d + "/*.png"):
        out[int(f.replace(chr(92), "/").split("_")[-2][1:])] = f
    return out


def main() -> None:
    on, off = load(sys.argv[1]), load(sys.argv[2])
    rows = []
    for t in sorted(on):
        if t not in off:
            continue
        a = np.array(Image.open(on[t]).convert("RGB")).astype(int)
        b = np.array(Image.open(off[t]).convert("RGB")).astype(int)
        d = np.abs(a - b).sum(-1) > 40
        if d.sum() > 0:
            ys, xs = np.where(d)
            rows.append((t, int(d.sum()), int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())))
    print(len(rows), "ticks differ")
    for r in rows[:40]:
        print(r)


if __name__ == "__main__":
    main()
