#!/usr/bin/env python3
"""Run 45 W: turn a PixelLab prop candidate (a standing piece on a transparent ground) into game art + the row rooms/forest/set_pieces.json needs.
Binarizes alpha (>127), crops to the drawing, keeps its colours (the call passed the Forest's own 11-colour palette), and prints one JSON row:
  file, size, base [col, row] (the floor line: the centre of the lowest opaque rows, one past the lowest row), light {at: [col, row]} when --light is given (the centroid of the warm orange pixels
  in the upper `--light=<fraction>` of the picture: a lantern's flame).
  python tools/r45w/prop_prep.py <candidate.png> <out.png> [--light=0.6]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    im = np.array(Image.open(src).convert("RGBA"))
    al = im[..., 3] > 127
    ys, xs = np.where(al)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    im, al = im[y0:y1, x0:x1].copy(), al[y0:y1, x0:x1]
    im[..., 3] = np.where(al, 255, 0)
    im[~al, :3] = 0
    Image.fromarray(im, "RGBA").save(dst)
    h, w = al.shape
    low = al[h - 4:]
    cols = np.where(low.any(axis=0))[0]
    base = [int(cols.mean()), int(np.where(al.any(axis=1))[0].max()) + 1]
    row = {"file": "res://" + str(dst.resolve().relative_to(ROOT)).replace("\\", "/"), "size": [w, h], "base": base}
    lf = next((float(a[8:]) for a in sys.argv[3:] if a.startswith("--light=")), 0.0)
    if lf > 0:
        warm = (im[..., 0].astype(int) > 190) & (im[..., 1].astype(int) > 120) & (im[..., 2].astype(int) < 130) & al
        warm[int(h * lf):] = False
        wy, wx = np.where(warm)
        if len(wx):
            row["light"] = {"at": [int(wx.mean()), int(wy.mean())], "color": "#dc9a64", "energy": 0.9, "radius": 90}
    print(json.dumps(row))
    return 0


if __name__ == "__main__":
    sys.exit(main())
