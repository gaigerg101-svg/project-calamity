#!/usr/bin/env python3
"""Run 56 lane P, audit row ROAD-FOG: after tools/r56p/road_far_fix.py, the road far picture's flat mist band over the gorge (x 300-640 from y 258
down: one flat tone, std ~3) is replaced by a PixelLab inpaint of that region IN the picture itself (P13b: ridges of pines stepping down into
the gorge, paler with distance), its top edge feathered over FEATHER rows by an ordered dither (no box edge), every colour snapped to the
picture's own colours.  python tools/r56p/road_far_mist.py [<inpaint.png>]  (default tools/r56p/src/p13/p13b.png) -> art/arenas/road/r56p/far_r56p.png"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
FAR = os.path.join(ROOT, "art", "arenas", "road", "r56p", "far_r56p.png")
SRC = os.path.join(ROOT, "art", "arenas", "road", "far.png")
CX, CY = 296, 236          # where the crop sat in the picture
MX, MY = 4, 26             # the mask's corner inside the crop
FEATHER = 12
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0


def main() -> int:
    ip = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "tools", "r56p", "src", "p13", "p13b.png")
    base = np.array(Image.open(FAR).convert("RGBA"))
    inp = np.array(Image.open(ip).convert("RGBA"))
    pal = np.unique(np.array(Image.open(SRC).convert("RGB")).reshape(-1, 3), axis=0).astype(np.int32)
    h, w = inp.shape[:2]
    out = base.copy()
    for y in range(MY, h):
        wy = CY + y
        if wy >= out.shape[0]:
            break
        row = inp[y, MX:w, :3].astype(np.int32)
        d = ((row[:, None, :] - pal[None, :, :]) ** 2).sum(axis=-1)
        snapped = pal[np.argmin(d, axis=1)]
        wgt = min(1.0, (y - MY + 1) / float(FEATHER))
        xs = np.arange(CX + MX, CX + w)
        take = BAY[wy % 4, xs % 4] < wgt
        out[wy, CX + MX:CX + w, :3] = np.where(take[:, None], snapped, out[wy, CX + MX:CX + w, :3])
    end = CY + h  # the crop's last row + 1: the rows under it (to the picture's bottom) continue the patch, mirrored
    for y in range(end, out.shape[0]):
        out[y, CX + MX:CX + w, :3] = out[2 * end - 1 - y, CX + MX:CX + w, :3]
    Image.fromarray(out, "RGBA").save(FAR)
    print("R56P road far mist:", ip, "->", FAR)
    return 0


if __name__ == "__main__":
    sys.exit(main())
