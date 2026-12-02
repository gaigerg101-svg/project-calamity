#!/usr/bin/env python3
"""Run 56 lane P, audit row W5-GROUND: the Wasteland's last room before the Eye (w5, world x 18150-19840) kept Run 41's procedural cobble mosaic when
Run 44 A repainted every other screen's earth from the drawn material (tools/r44a/wl_ground.py: its colour test skipped w5's darker mosaic, and play_28's
twin stops at its x 229: a hard vertical seam, soil | mosaic). This bakes the SAME material, the SAME world-wide tiling (x_off 0: the pattern continues
across the seam), over w5's earth body (below the ash cap, inside the rims), into art/arenas/wasteland/r56p/p44/play_NN.png; the ash cap, the rims, every
prop and plank stay as painted. data/world_r56/polish/wasteland/place44.json swaps them in (one line each).
  python tools/r56p/wl_w5_ground.py [--x0 18149]"""
from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r44a"))
import wl_ground  # noqa: E402

OUT = os.path.join(ROOT, "art", "arenas", "wasteland", "r56p", "p44")


def main() -> int:
    x0 = 18149
    for i, a in enumerate(sys.argv):
        if a == "--x0":
            x0 = int(sys.argv[i + 1])
    img, solid, srcs = wl_ground.place41_world("place44")
    # the shown pictures (the r44a twin where it exists) are the base
    shown = img.copy()
    for cid, cx0, tex, _s in srcs:
        twin = os.path.join(ROOT, "art", "arenas", "wasteland", "r44a", "p44", os.path.basename(tex))
        if os.path.exists(twin):
            pic = np.array(Image.open(twin).convert("RGBA"))
            hh, ww = min(pic.shape[0], shown.shape[0]), min(pic.shape[1], shown.shape[1] - cx0)
            shown[:hh, cx0:cx0 + ww] = pic[:hh, :ww]
    # w5's mosaic colours become body colours for this bake only (x >= x0)
    region = shown[:, x0:]
    sol = solid[:, x0:]
    cols = region[sol & (region[..., 3] > 0)][:, :3]
    extra = {tuple(int(v) for v in c) for c in np.unique(cols, axis=0)}
    wl_ground.BODY_COLS = wl_ground.BODY_COLS | extra
    work = shown.copy()
    wl_ground.retexture(work, solid, wl_ground.load_tex(), 0)
    work[:, :x0] = shown[:, :x0]  # only w5 changes
    os.makedirs(OUT, exist_ok=True)
    n = 0
    for cid, cx0, tex, _s in srcs:
        if cx0 + 640 <= x0:
            continue
        a, b = shown[:, cx0:cx0 + 640], work[:, cx0:cx0 + 640]
        if not np.any(a != b):
            continue
        Image.fromarray(np.ascontiguousarray(b), "RGBA").save(os.path.join(OUT, os.path.basename(tex)))
        print("R56P w5 ground:", cid, os.path.basename(tex), "changed px", int(np.any(a != b, axis=-1).sum()))
        n += 1
    print("R56P w5 ground: wrote", n, "pictures into", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
