#!/usr/bin/env python3
"""Run 45 W: turn a PixelLab snag candidate (a tall dead trunk with a jagged top, a side stub and a root flare) into game art + the numbers game/world/forest/perch.gd needs.
Binarizes alpha, crops to the drawing, snaps every colour to the `hollow` biome ramp of art/palette.json (steps 0-9), and prints one JSON row:
  file, size, stand [col, row] (where a bird's feet are: the median top of the central columns), flat [c0, c1] (the trunk's columns at that row: the one-way slab), stub {c0, c1, r0, r1}
  (the side stub: the hive's cord end hangs under its tip), slices {top: [0, t], mid: [m0, m1], bot: [b, h]} (the trunk is rebuilt to any height: top once, mid repeated, bot once).
  python tools/r45w/snag_prep.py <candidate.png> <out.png> [--shift=-2]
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
    biome = next((a[8:] for a in sys.argv[3:] if a.startswith("--biome=")), "hollow")  # Run 45 W: the Snow's ice gates snap to "belltower" (the Snow's dusk blues)
    hexes = p["biomes"][biome][:10]
    return np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in hexes], dtype=np.int32)


def main() -> int:
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    im = np.array(Image.open(src).convert("RGBA"))
    al = im[..., 3] > 127
    ys, xs = np.where(al)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    im, al = im[y0:y1, x0:x1], al[y0:y1, x0:x1]
    r = ramp()
    d = ((im[..., :3].astype(np.int32)[..., None, :] - r[None, None]) ** 2).sum(axis=3)
    out = np.zeros(im.shape, dtype=np.uint8)
    shift = int(next((a[8:] for a in sys.argv[3:] if a.startswith("--shift=")), "0"))  # steps down the ramp (negative = darker): the Forest's orange-lit trunks need a darker snag than the Deep's night
    idx = np.clip(d.argmin(axis=2) + shift, 0, len(r) - 1)
    rim = next((int(a[6:]) for a in sys.argv[3:] if a.startswith("--rim=")), -1)  # a lit rim: opaque pixels with air to their left (or above) go up to ramp step `rim` (the place's light on the trunk's edge)
    if rim >= 0:
        left = np.zeros_like(al)
        left[:, 1:] = ~al[:, :-1]
        left[:, 0] = True
        above = np.zeros_like(al)
        above[1:, :] = ~al[:-1, :]
        edge = al & (left | above)
        idx = np.where(edge, np.maximum(idx, rim), idx)
    out[..., :3] = r[idx].astype(np.uint8)
    out[..., 3] = np.where(al, 255, 0)
    Image.fromarray(out, "RGBA").save(dst)
    h, w = al.shape
    right = np.array([np.where(al[y])[0].max() if al[y].any() else -1 for y in range(h)])
    left = np.array([np.where(al[y])[0].min() if al[y].any() else w for y in range(h)])
    mid_rows = slice(int(h * 0.5), int(h * 0.8))
    base_r = int(np.median(right[mid_rows]))
    base_l = int(np.median(left[mid_rows]))
    stub_rows = [y for y in range(int(h * 0.7)) if right[y] > base_r + 3]
    stub = {}
    if stub_rows:
        s0, s1 = min(stub_rows), max(stub_rows)
        stub = {"c0": base_r - 2, "c1": int(right[s0:s1 + 1].max()), "r0": s0, "r1": s1}
    top_rows = [int(np.where(al[:, c])[0].min()) for c in range(base_l + 3, base_r - 2) if al[:, c].any()]
    stand_row = int(np.percentile(top_rows, 60))  # most of the trunk's top columns are at or above this row: a bird's feet land on the majority
    flat = [int(np.where(al[stand_row + 2])[0].min()), int(np.where(al[stand_row + 2])[0].max())]
    stand_col = (flat[0] + flat[1]) // 2
    arg = lambda k, d: int(next((a[len(k) + 3:] for a in sys.argv[3:] if a.startswith("--" + k + "=")), d))  # Run 45 W: tall gates: --top=<rows of the top piece>, --foot=<rows of the root flare>, --lo= / --hi= the repeating band's length range
    t = arg("top", (stub["r1"] + 3) if stub else int(h * 0.4))
    b = h - arg("foot", 26)
    lo, hi = arg("lo", 10), arg("hi", 28)
    # the repeating middle band: rows m0..m1 whose first and last rows match (same opaque columns, close colours), so tiling it leaves no seam; searched between the top piece and the root flare
    best = (1e9, t + 2, min(t + 18, b - 4))
    for m0_ in range(t + 2, b - lo - 2):
        for ln in range(lo, hi + 1):
            m1_ = m0_ + ln
            if m1_ > b - 2:
                break
            a_row, b_row = al[m0_], al[m1_]
            if not np.array_equal(a_row, b_row):
                cost = 1000.0 + float((a_row ^ b_row).sum()) * 50.0
            else:
                cost = float(np.abs(out[m0_, :, :3].astype(np.int32) - out[m1_, :, :3].astype(np.int32)).sum(axis=1)[a_row].sum()) / max(1, int(a_row.sum()))
            cost += 0.15 * abs(ln - (lo + hi) // 2)
            if cost < best[0]:
                best = (cost, m0_, m1_)
    m0, m1 = best[1], best[2]
    # the top piece runs to the band's first row and the root flare starts at the row below the band that looks most like it: the band's joins (top -> band, band -> band, band -> flare) are all the same row
    bm, bc = b, 1e9
    for cand in range(max(m1 + 1, b - 10), min(h - 8, b + 10)):
        c_ = float((al[cand] ^ al[m0]).sum()) * 50.0 + float(np.abs(out[cand, :, :3].astype(np.int32) - out[m0, :, :3].astype(np.int32)).sum(axis=1)[al[m0] & al[cand]].sum()) / max(1, int((al[m0] & al[cand]).sum()))
        if c_ < bc:
            bm, bc = cand, c_
    t, b = m0, bm
    print(json.dumps({"file": str(dst.resolve().relative_to(ROOT)).replace("\\", "/"), "size": [w, h], "stand": [stand_col, stand_row], "flat": flat, "stub": stub,
                      "slices": {"top": [0, t], "mid": [m0, m1], "bot": [b, h]}, "trunk_cols": [base_l, base_r]}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
