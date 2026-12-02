"""Run 41 lane A: the polygon check for the Snow's collision (no Godot).  Reads the SHIPPED chunk scenes (the exact polygons, walls, ice walls the hero collides with),
rasterises them 1 px = 1 px in world space, and answers what a body of the hero's size (11 x 45 px: HALF_W 6, BODY_H 46 in game/actors/hero.gd) can do:
  * STANDS: a surface pixel is a stand spot when the body box above it is free of solid (one-way planks do not count: they pass from below).
  * POCKETS: stand spots joined by a walk (x +-1, |dy| <= STEP) form a walk component; a component narrower than MIN_W that is not a plank/ring perch is a pocket: a place
    that can be entered (by a drop or a slide) and cannot be walked out of.
  * a CLOSED POCKET = a walk component narrower than MIN_W whose best headroom is < ESCAPE px (a lip over it stops the jump out): the S5 wedge's shape.
  python tools/r41a/clearance.py <piece> [--png out.png --x0 N --x1 N --y0 N --y1 N]   (piece: trail_r38, ridge_r38, falls_r38, mountain_r38, join_r38)
Exit 1 when a pocket or a blocked strip with a standable neighbour exists (the wedge); prints each as world x / y.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
HALF_W = 6
BODY_H = 46
STEP = 2          # px of rise per px of walk (a 63 degree slope): the hero walks ramps; a tier face is not walked
MIN_W = 44        # a walk component narrower than this is a pocket
LOW = 14          # the legs: the lower rows of the body box that stand on a floor
ESCAPE = 70       # a pocket is closed when the body cannot rise this far above its best spot (a jump needs ~70 px free over the take-off)


def parse_chunk(path: Path):
    txt = path.read_text(encoding="utf-8")
    polys = []
    m = re.search(r"ground = Array\[PackedVector2Array\]\(\[(.*?)\]\)\n", txt, re.S)
    if m:
        for pm in re.finditer(r"PackedVector2Array\(([^)]*)\)", m.group(1)):
            v = [float(t) for t in pm.group(1).split(",") if t.strip()]
            polys.append(list(zip(v[0::2], v[1::2])))

    def rects(name):
        mm = re.search(name + r" = Array\[Rect2\]\(\[(.*?)\]\)\n", txt, re.S)
        out = []
        if mm:
            for r in re.finditer(r"Rect2\(([^)]*)\)", mm.group(1)):
                a = [float(t) for t in r.group(1).split(",")]
                out.append(tuple(a))
        return out

    ice = []
    for r in re.finditer(r'\{"k": "thin_ice", "x": ([\d.\-]+), "y": ([\d.\-]+), "w": ([\d.\-]+)', txt):
        ice.append((float(r.group(1)), float(r.group(2)), float(r.group(3)), 8.0))
    return polys, rects("walls"), rects("ice_walls"), rects("platforms"), ice


class World:
    def __init__(self, piece: str):
        self.piece = piece
        d = json.load(open(ROOT / "data" / "snow" / f"{piece}.json", encoding="utf-8"))
        self.data = d
        self.top = int(d["top"]) - 8
        W = max(int(c["x1"]) for c in d["chunks"]) + 1
        self.W = W
        polys_all, walls_all, plats_all = [], [], []
        ymax = int(d["bottom"]) + 140
        for c in d["chunks"]:
            p, w, iw, pl, ice = parse_chunk(ROOT / c["path"].replace("res://", ""))
            x0 = c["x0"]
            for poly in p:
                polys_all.append([(x + x0, y) for x, y in poly])
            for r in w + iw:
                walls_all.append((r[0] + x0, r[1], r[2], r[3]))
            for r in pl + ice:
                plats_all.append((r[0] + x0, r[1], r[2], r[3]))
        self.H = ymax - self.top
        im = Image.new("L", (W, self.H), 0)
        dr = ImageDraw.Draw(im)
        for poly in polys_all:
            dr.polygon([(x, y - self.top) for x, y in poly], fill=255)
        for x, y, w, h in walls_all:
            dr.rectangle([x, y - self.top, x + w - 1, y - self.top + h - 1], fill=255)
        self.solid = np.array(im) > 0
        im2 = Image.new("L", (W, self.H), 0)
        d2 = ImageDraw.Draw(im2)
        for x, y, w, h in plats_all:
            d2.rectangle([x, y - self.top, x + w - 1, y - self.top + h - 1], fill=255)
        self.plat = (np.array(im2) > 0) & ~self.solid

    def box_free(self, x: int, y: int) -> bool:
        """The body's box with its feet at (x, y) (world), standing ON the pixel row y (the surface pixel's row is y: the feet occupy y-1)."""
        r0 = y - BODY_H - self.top
        r1 = y - 1 - self.top
        c0, c1 = x - HALF_W + 1, x + HALF_W - 1
        if c0 < 0 or c1 >= self.W or r0 < 0 or r1 >= self.H:
            return False
        return not self.solid[r0:r1 + 1, c0:c1 + 1].any()

    def surface_rows(self, x: int):
        """Every row y (world) where the column x has a top surface: a solid pixel with air above, or a one-way plank top."""
        col = self.solid[:, x]
        up = np.zeros_like(col)
        up[1:] = col[:-1]
        s = np.nonzero(col & ~up)[0]
        p = self.plat[:, x]
        pu = np.zeros_like(p)
        pu[1:] = p[:-1]
        s2 = np.nonzero(p & ~pu & ~col)[0]
        return [int(r) + self.top for r in s], [int(r) + self.top for r in s2]


def stand_grid(w: "World"):
    """free[y, x] = the 11 x 45 body box with its feet row at y (world row y - top) is clear of solid; stand = free here and not free one row lower (the body RESTS: its lowest
    corner on the highest pixel under it, so a slope is stood on by its low side: the right physics for a rectangle on a ramp)."""
    H, W = w.solid.shape
    S = np.zeros((H + 1, W + 1), np.int32)
    S[1:, 1:] = w.solid.astype(np.int32).cumsum(0).cumsum(1)
    free = np.zeros((H, W), bool)
    for y in range(BODY_H, H):
        r0, r1 = y - BODY_H, y  # rows r0 .. r1-1
        c0 = np.arange(0, W - 2 * HALF_W + 1)
        c1 = c0 + (2 * HALF_W - 1)  # cols c0 .. c1-1
        cnt = S[r1, c1] - S[r0, c1] - S[r1, c0] + S[r0, c0]
        free[y, c0 + HALF_W - 1] = cnt == 0
    stand = free[:-1] & ~free[1:]
    # LOW box: the lower LOW rows only (the legs): a cell the legs can rest in but the full body cannot = a ceiling over a floor (a lip), not a wall
    low = np.zeros((H, W), bool)
    for y in range(LOW, H):
        r0, r1 = y - LOW, y
        c0 = np.arange(0, W - 2 * HALF_W + 1)
        c1 = c0 + (2 * HALF_W - 1)
        cnt = S[r1, c1] - S[r0, c1] - S[r1, c0] + S[r0, c0]
        low[y, c0 + HALF_W - 1] = cnt == 0
    low_stand = low[:-1] & ~low[1:]
    lipcell = low_stand & ~free[:-1] & ~stand
    return free, stand, lipcell


def analyse(piece: str, out_png: str | None = None, region=None):
    w = World(piece)
    free, stand, lipcell = stand_grid(w)
    H, W = stand.shape
    ys, xs = np.nonzero(stand)
    spots = {(int(x), int(y) + w.top): True for y, x in zip(ys, xs)}
    # headroom of a spot: free rows above its feet (the box already fits; count how far the box could rise)
    def headroom(x: int, y: int) -> int:
        n = 0
        r = y - w.top
        while r - n - 1 >= BODY_H and free[r - n - 1, x]:
            n += 1
            if n > 140:
                break
        return n
    by_x = {}
    for (x, y) in spots:
        by_x.setdefault(x, []).append(y)
    parent = {k: k for k in spots}

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for (x, y) in spots:
        for yy in by_x.get(x + 1, []):
            if abs(yy - y) <= STEP:
                ra, rb = find((x, y)), find((x + 1, yy))
                if ra != rb:
                    parent[ra] = rb
    comps = {}
    for key in spots:
        comps.setdefault(find(key), []).append(key)
    pockets = []
    for k, pts in comps.items():
        xs_ = [p[0] for p in pts]
        span = max(xs_) - min(xs_) + 1
        if span >= MIN_W:
            continue
        hr = max(headroom(x, y) for x, y in pts)
        if hr < ESCAPE:  # the body cannot even rise ESCAPE px: a jump from here is stopped by a lip
            ys_ = [p[1] for p in pts]
            pockets.append((min(xs_), max(xs_), min(ys_), max(ys_), hr))
    pockets.sort()
    # lip ends: a cell the legs rest in but the head cannot clear, within 3 rows and 1 column of a real stand spot (a walk that runs into a ceiling)
    lips = []
    ly, lx = np.nonzero(lipcell)
    lipset = set()
    for y, x in zip(ly, lx):
        wy = int(y) + w.top
        for dx in (-1, 1):
            for dy in range(-3, 4):
                if (int(x) + dx, wy + dy) in spots:
                    lipset.add((int(x), wy))
                    break
            else:
                continue
            break
    seen = set()
    for c in sorted(lipset):
        if c in seen:
            continue
        stack, comp = [c], []
        seen.add(c)
        while stack:
            q = stack.pop()
            comp.append(q)
            for dx in (-2, -1, 0, 1, 2):
                for dy in range(-3, 4):
                    n = (q[0] + dx, q[1] + dy)
                    if n in lipset and n not in seen:
                        seen.add(n)
                        stack.append(n)
        xs_ = [q[0] for q in comp]
        ys_ = [q[1] for q in comp]
        lips.append((min(xs_), max(xs_), min(ys_), max(ys_), len(comp)))
    lips.sort()
    if out_png:
        x0, x1, y0, y1 = region or (0, w.W, w.top, w.top + w.H)
        sub = w.solid[y0 - w.top:y1 - w.top, x0:x1]
        img = np.zeros(sub.shape + (3,), np.uint8)
        img[sub] = (70, 78, 110)
        img[w.plat[y0 - w.top:y1 - w.top, x0:x1]] = (60, 160, 90)
        for (x, y) in spots:
            if x0 <= x < x1 and y0 <= y < y1:
                img[y - y0, x - x0] = (240, 240, 120)
        for (x, y) in lipset:
            if x0 <= x < x1 and y0 <= y < y1:
                img[y - y0, x - x0] = (255, 140, 40)
        for (a, b, c, d, hr) in pockets:
            for x in range(a, b + 1):
                for y in range(c, d + 1):
                    if (x, y) in spots and x0 <= x < x1 and y0 <= y < y1:
                        img[y - y0, x - x0] = (255, 60, 60)
        Image.fromarray(img).resize((img.shape[1] * 4, img.shape[0] * 4), Image.NEAREST).save(out_png)
    return w, spots, pockets, lips


def main() -> int:
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return 2
    piece = a[0]
    opts = {a[i]: a[i + 1] for i in range(1, len(a) - 1, 2)}
    region = None
    if "--png" in opts:
        region = (int(opts.get("--x0", 0)), int(opts.get("--x1", 640)), int(opts.get("--y0", 0)), int(opts.get("--y1", 360)))
    w, spots, pockets, lips = analyse(piece, opts.get("--png"), region)
    print(f"{piece}: {len(spots)} stand spots, {len(pockets)} closed pockets (walk < {MIN_W} px, headroom < {ESCAPE}), {len(lips)} lip ends (a walk that runs into a ceiling)")
    xr = (int(opts["--x0"]), int(opts["--x1"])) if "--x0" in opts else None
    for p in pockets:
        if xr is None or xr[0] <= p[1] and p[0] <= xr[1]:
            print("  POCKET x %d-%d y %d-%d headroom %d" % p)
    for s in lips:
        if xr is None or xr[0] <= s[1] and s[0] <= xr[1]:
            print("  LIP    x %d-%d y %d-%d cells %d" % s)
    return 1 if (pockets or lips) else 0


if __name__ == "__main__":
    sys.exit(main())
