#!/usr/bin/env python3
"""Run 15 lane B: measure how far the picture moved in a strip (whole px), independent of the camera's own log.
  python tools/r15/b_measure.py <frames dir> [--box x0,y0,x1,y1] [--range 12]
For each frame: the integer (dx, dy) that best maps the reference box of frame 0 onto this frame (least mean abs difference). Prints one line per frame
and the largest move. A static part of the scene must fill the box (the default is the left third, under the HUD)."""
from __future__ import annotations
import sys
from pathlib import Path
import numpy as np
from PIL import Image


def main() -> int:
    a = sys.argv[1:]
    d = Path(a[0])
    box = tuple(int(v) for v in a[a.index("--box") + 1].split(",")) if "--box" in a else (40, 70, 220, 330)
    rng = int(a[a.index("--range") + 1]) if "--range" in a else 12
    fs = sorted(d.glob("f*.png"))
    ref = np.asarray(Image.open(fs[0]).convert("L"), dtype=np.int16)
    x0, y0, x1, y1 = box
    patch = ref[y0:y1, x0:x1]
    best_all = 0
    for i, f in enumerate(fs):
        im = np.asarray(Image.open(f).convert("L"), dtype=np.int16)
        best = (1e9, 0, 0)
        for dy in range(-rng, rng + 1):
            for dx in range(-rng, rng + 1):
                ys, xs = y0 + dy, x0 + dx
                if ys < 0 or xs < 0 or ys + patch.shape[0] > im.shape[0] or xs + patch.shape[1] > im.shape[1]:
                    continue
                e = float(np.abs(im[ys:ys + patch.shape[0], xs:xs + patch.shape[1]] - patch).mean())
                if e < best[0]:
                    best = (e, dx, dy)
        best_all = max(best_all, abs(best[1]), abs(best[2]))
        print(f"{f.name} shift ({best[1]:+d},{best[2]:+d}) err {best[0]:.1f}")
    print(f"largest move {best_all} px over {len(fs)} frames")
    return 0


if __name__ == "__main__":
    sys.exit(main())
