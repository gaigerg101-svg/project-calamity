#!/usr/bin/env python3
"""Run 45 W: turn PixelLab branch candidates into game art. Binarize alpha (> 127 = 255), crop to the drawing, snap every colour to the `hollow` biome ramp of art/palette.json
(the Forest's own 13 colours, nothing brighter than step 9 so no stray sparkle), print the stand point (the arm's top row at column `stand_col`) and the arm's span.
  python tools/r45w/perch_prep.py <candidate.png> <out.png> [--stand=42]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def ramp() -> np.ndarray:
    p = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    hexes = p["biomes"]["hollow"][:10]  # steps 0..9: the dark teals and the moss, never the pale end
    return np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in hexes], dtype=np.int32)


def main() -> int:
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    stand_col = 42
    for a in sys.argv[3:]:
        if a.startswith("--stand="):
            stand_col = int(a[8:])
    im = np.array(Image.open(src).convert("RGBA"))
    al = im[..., 3] > 127
    ys, xs = np.where(al)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    im, al = im[y0:y1, x0:x1], al[y0:y1, x0:x1]
    r = ramp()
    d = ((im[..., :3].astype(np.int32)[..., None, :] - r[None, None]) ** 2).sum(axis=3)
    out = np.zeros(im.shape, dtype=np.uint8)
    out[..., :3] = r[d.argmin(axis=2)].astype(np.uint8)
    out[..., 3] = np.where(al, 255, 0)
    Image.fromarray(out, "RGBA").save(dst)
    h, w = al.shape
    col = min(stand_col, w - 1)
    top = int(np.where(al[:, col])[0].min()) if al[:, col].any() else 0
    cols = np.where(al.any(axis=0))[0]
    print(json.dumps({"file": str(dst.resolve().relative_to(ROOT)).replace("\\", "/"), "size": [w, h], "stand": [col, top], "span": [int(max(cols.min() + 8, 0)), int(min(col + 6, w - 1))],
                      "crop_from": [int(x0), int(y0)]}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
