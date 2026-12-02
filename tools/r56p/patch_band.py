#!/usr/bin/env python3
"""Run 56 lane P: paste a repaired crop (a PixelLab inpaint of a crop of our own picture) back into a copy of that picture.
Only pixels inside the mask rect change; alpha is cut to 0 / 255; every new colour is snapped (nearest in Lab-ish RGB) to the colours the
picture(s) named by --pal already use (the band's own palette: never a foreign colour).
  python tools/r56p/patch_band.py <src.png> <crop.png> <x0> <y0> <mx> <my> <mw> <mh> <out.png> [--pal a.png,b.png]
(x0, y0) = where the crop sits in src; (mx, my, mw, mh) = the mask rect inside the crop."""
import sys

import numpy as np
from PIL import Image


def main() -> int:
    a = sys.argv[1:]
    src, crop, x0, y0, mx, my, mw, mh, out = a[0], a[1], *map(int, a[2:8]), a[8]
    pal_files = [src]
    if "--pal" in a:
        pal_files = a[a.index("--pal") + 1].split(",")
    s = np.array(Image.open(src).convert("RGBA"))
    c = np.array(Image.open(crop).convert("RGBA"))
    cols = []
    for pf in pal_files:
        p = np.array(Image.open(pf).convert("RGBA"))
        cols.append(p[p[..., 3] > 127][:, :3])
    pal = np.unique(np.concatenate(cols), axis=0).astype(np.int32)
    reg = c[my:my + mh, mx:mx + mw].astype(np.int32)
    op = reg[..., 3] > 127
    rgb = reg[..., :3]
    d = ((rgb[:, :, None, :] - pal[None, None, :, :]) ** 2 * np.array([3, 4, 2])).sum(axis=-1)
    snapped = pal[np.argmin(d, axis=-1)]
    outreg = np.zeros_like(reg)
    outreg[..., :3] = np.where(op[..., None], snapped, 0)
    outreg[..., 3] = np.where(op, 255, 0)
    s[y0 + my:y0 + my + mh, x0 + mx:x0 + mx + mw] = outreg.astype(np.uint8)
    Image.fromarray(s, "RGBA").save(out)
    print(f"R56P patch: {out} ({int(op.sum())} opaque px in the mask, palette {len(pal)} colours)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
