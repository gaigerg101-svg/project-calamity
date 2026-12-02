"""Run 28 lane W: the measurable part of R-WORLD's rules (docs/goal28/research/world_layers.md) on a frames set, as numbers to read
(starting thresholds; the judge reads the frames).

  python tools/r28/w_world_rules.py <frames dir> [--floor=320]

Per frame (640x360 PNG):
  W7  p98 luma of the whole frame (<= 125), the fight band's luma std / the top's (rows floor-72..floor vs 40..136, <= 0.70; HUD rows
      skipped), the brightest non-HUD pixel
  W15 danger-mask pixels (hue 345-12, s >= .6, v >= .7) and gold-mask pixels (hue 30-60, s >= .35, v >= .6) outside the HUD (0 in a
      background; the hero and enemies may carry some), Ichor-looking pixels brighter than V .58 (hue 6-34, s >= .5)
Prints one line per frame and a summary line "W RULES <dir>: ...".
"""
from __future__ import annotations

import colorsys
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HUD = (0, 0, 250, 60)  # x0, y0, x1, y1: the hero's HUD, not the world


def hsv(a: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    f = a.astype(np.float32) / 255.0
    mx = f.max(axis=2)
    mn = f.min(axis=2)
    d = mx - mn
    s = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    h = np.zeros_like(mx)
    m = d > 1e-6
    rm = m & (mx == r)
    h[rm] = ((g[rm] - b[rm]) / d[rm]) % 6 * 60
    gm = m & (mx == g) & ~rm
    h[gm] = ((b[gm] - r[gm]) / d[gm] + 2) * 60
    bm = m & ~rm & ~gm
    h[bm] = ((r[bm] - g[bm]) / d[bm] + 4) * 60
    return h, s, mx


def main() -> int:
    d = Path(sys.argv[1])
    floor = 320
    for a in sys.argv[2:]:
        if a.startswith("--floor="):
            floor = int(a.split("=")[1])
    rows = []
    for f in sorted(d.glob("*.png")):
        a = np.asarray(Image.open(f).convert("RGB"))
        if a.shape[:2] != (360, 640):
            continue
        l = 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]
        world = np.ones(l.shape, dtype=bool)
        world[HUD[1]:HUD[3], HUD[0]:HUD[2]] = False
        p98 = float(np.percentile(l[world], 98))
        band = l[max(0, floor - 72):floor]
        top = l[40:136, 260:]  # the top rows right of the HUD
        ratio = float(band.std() / max(1e-3, top.std()))
        h, s, v = hsv(a)
        danger = ((h >= 345) | (h <= 12)) & (s >= 0.6) & (v >= 0.7) & world
        gold = (h >= 30) & (h <= 60) & (s >= 0.35) & (v >= 0.6) & world
        ichor_hot = (h >= 6) & (h <= 34) & (s >= 0.5) & (v > 0.58) & world
        rows.append((f.name, p98, ratio, int(danger.sum()), int(gold.sum()), int(ichor_hot.sum())))
        print(f"{f.name}: p98 {p98:.0f}  band/top {ratio:.2f}  danger {int(danger.sum())}  gold {int(gold.sum())}  ichor>V.58 {int(ichor_hot.sum())}")
    if not rows:
        print("W RULES: no 640x360 frames in", d)
        return 1
    p98s = [r[1] for r in rows]
    ratios = [r[2] for r in rows]
    print(f"W RULES {d}: {len(rows)} frames, p98 max {max(p98s):.0f} (<= 125), band/top median {float(np.median(ratios)):.2f} (<= 0.70), "
          f"danger {sum(r[3] for r in rows)}, gold {sum(r[4] for r in rows)}, ichor>V.58 {sum(r[5] for r in rows)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
