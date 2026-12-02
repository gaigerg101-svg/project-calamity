"""Run 37 lane A (Block B item 0, the lead 02:35): W's towers and walls are tall rectangles in the chunk data; this gives every block a SHAPED silhouette and a real material.
Called by snow_play.paint_ground on the padded picture (3 chunks wide: blocks that cross a chunk edge agree with their neighbour).
  - find_blocks(): plateaus between two vertical faces (>= 40 px) and single faces; S1 blocks 110-300 wide and >= 150 tall are FIR TOWERS (a giant trunk: bark picture, branches, a spruce crown),
    every other block is ROCK / ICE (a cliff picture), with
  - an irregular outward silhouette: ledge lumps of 2-6 px along both faces (art may overhang the collision by a few px, never recede), a snow cap on the top with lumps that droop over the sides,
    icicles hanging under every overhang, cracks that wander in from the edge, strata that follow the shape (iso-lines of the distance to the surface), and the light from the LEFT (the sun notch):
    the left-facing side lit, the right-facing side dark.
Whole pixels, alpha 0/255, palette only (belltower blues, the trunk's bark takes the master leather browns sparingly).
"""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image

from snowkit import PL, Pal, _names, grade, hx, load

BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
import os as _os
R38 = _os.environ.get("SNOW_DATA_NAME", "").endswith("_r38")  # Run 38 W: shaped ground (leaning faces, shoulders, swells): blocks are found by slope windows, faces are read per row
R41_TRUNKS = R38 and _os.environ.get("SNOW_R41_TRUNKS", "1") == "1"  # Run 41 A: the fir towers' trunks read as GROWN, then broken (roots, rot, a snapped top), not as built stumps
S1_END = 5760 if R38 else 5120  # Run 40 A: the shaped S1 is a screen longer (the crown road): its crowns are fir towers too


def _edge(m: np.ndarray, yy: int, edge_x: int, side: int) -> int:
    """The solid's actual face column on row yy near edge_x (R38: faces lean, so a block's edge is not one column): the first solid pixel from the left (side -1) or the last from the right."""
    if not R38:
        return edge_x
    mw = m.shape[1]
    a, b = max(0, edge_x - 56), min(mw, edge_x + 57)
    row = np.nonzero(m[yy, a:b])[0]
    if row.size == 0:
        return edge_x
    return a + int(row[0] if side < 0 else row[-1])
_TEX: dict[str, np.ndarray] = {}


def c(h: str) -> np.ndarray:
    return hx(h).astype(np.uint8)


def tex(name: str) -> np.ndarray:
    if name not in _TEX:
        if name == "bark":
            pal = Pal(_names("belltower", 1, 9) + _names("dream", 3, 5) + ["leather_dark", "leather_mid"])
            g = grade(load("bark_a"), haze=0.32, lscale=0.6, loff=2, chroma=0.8, push_ab=(1.0, -4.0), pal=pal, warm_keep=0.6).crop((14, 30, 112, 170))  # the trunk's mid-section (the picture's own flare and mirror-like centre are left out)
        elif name == "rock":
            pal = Pal(_names("belltower", 1, 9) + _names("dream", 3, 5))
            g = grade(load("rockface_a"), haze=0.12, lscale=0.9, loff=6, chroma=0.7, push_ab=(2.0, -7.0), pal=pal)
        else:  # bough: a layered fan cut from the spruce picture
            pal = Pal(_names("belltower", 1, 8) + _names("dream", 3, 4))
            g = grade(load("fir_t4"), haze=0.0, lscale=0.62, loff=3, chroma=0.7, push_ab=(2.0, -7.0), pal=pal).crop((0, 150, 160, 218))
        _TEX[name] = np.array(g)
    return _TEX[name]


def mirror(a: np.ndarray, h: int, w: int, ox: int, oy: int) -> np.ndarray:
    """A texture tiled with alternating mirrors over an h x w window starting at texture offset (ox, oy) (a mirrored edge always matches: no seams)."""
    th, tw = a.shape[:2]
    ys = np.arange(h) + oy
    xs = np.arange(w) + ox
    yi = ys % (2 * th)
    yi = np.where(yi >= th, 2 * th - 1 - yi, yi)
    xi = xs % tw  # plain tiling across (a mirror made a symmetric mask of the bark)
    return a[yi[:, None], xi[None, :]]


def bark_r40(t: np.ndarray, h: int, w: int, seed: int) -> np.ndarray:
    """Run 40 A (the lead, 1x: "the bark is a mirrored texture: a symmetric X/eye pattern down the middle of the trunk"; audit: "broken bark inside the tiers, not flat
    bands"): the trunk's bark laid in uneven courses (38-92 rows), each from its own spot of the picture, never mirrored; the left and right halves of a course take
    different offsets so two copies never line up; a jagged dark split (with a lit lip above it) between two courses, the bark broken like the tiers of the face."""
    th, tw = t.shape[:2]
    out = np.zeros((h, w, t.shape[2]), dtype=t.dtype)
    rnd = random.Random(seed * 7 + 3)
    dark = np.array(c("131833").tolist() + [255], dtype=t.dtype)[: t.shape[2]]
    lip = np.array(c("5e6a90").tolist() + [255], dtype=t.dtype)[: t.shape[2]]
    y = 0
    half = max(24, w // 2 + rnd.randint(-12, 12))
    while y < h:
        sh = rnd.randint(38, 92)
        oxa, oxb, oy = rnd.randint(0, tw - 1), rnd.randint(0, tw - 1), rnd.randint(0, th - 1)
        yy = np.arange(y, min(h, y + sh))
        sy = (yy - y + oy) % th
        xs = np.arange(w)
        sx = np.where(xs < half, (xs + oxa) % tw, (xs + oxb) % tw)
        out[y:min(h, y + sh)] = t[sy[:, None], sx[None, :]]
        if y > 0:  # the split between two courses: jagged, 1-2 px dark, a lit row on its upper side
            ph = rnd.random() * 6.28
            for xx in range(w):
                yj = y + int(round(2.2 * math.sin(xx / 7.0 + ph) + 1.3 * math.sin(xx / 2.6 + ph * 2.0)))
                if 0 <= yj < h:
                    out[yj, xx] = dark
                    if (xx + y) % 3 and 0 <= yj + 1 < h:
                        out[yj + 1, xx] = dark
                    if 0 <= yj - 1 < h:
                        out[yj - 1, xx] = lip
        y += sh
    return out


def _px(new: np.ndarray, m2: np.ndarray, X: int, Y: int, col: np.ndarray, mw: int, H: int, solid: bool = True) -> None:
    if 0 <= X < mw and 0 <= Y < H:
        new[Y, X, :3] = col
        new[Y, X, 3] = 255
        if solid:
            m2[Y, X] = True


def roots_r41(new, m2, top, xl, xr, mw, H, base, rnd) -> None:
    """Run 41 A (the lead, Run 40: "S1's crown trunks are huge flat-topped stumps ... they read as built, not grown"): the trunk's foot sends roots out across the ground: on each side two
    roots (70-100 and 40-60 px) that leave the trunk 18-26 px above the ground line, arch over it and dive back in; raw-wood brown against the blue snow (a lit upper row, a dark underside,
    snow lumps on the back), 12 px thick at the trunk. Reads as grown: nothing built has roots."""
    lit, mid, dark, snow = c("9c6a42"), c("6b4230"), c("3b221f"), c("8f8aa0")
    for side in (-1, 1):
        edge = xl if side < 0 else xr
        for k, (ln, th, rise) in enumerate(((rnd.randint(100, 140), 15, rnd.randint(28, 38)), (rnd.randint(60, 86), 10, rnd.randint(14, 22)), (rnd.randint(34, 50), 7, rnd.randint(6, 10)))):  # Run 41 A: 1x showed them small: longer, thicker, higher, and a third finger
            x0 = edge - side * 6
            for i in range(ln):
                tt = i / float(ln)
                X = x0 + side * i
                if not (0 <= X < mw):
                    continue
                gy = int(top[X]) if top[X] < H else base
                arch = rise * (1.0 - tt) ** 1.4
                yc = gy - int(round(arch)) + int(round(1.5 * math.sin(i / 6.0 + k * 2.0)))
                thick = max(2, int(round(th * (1.0 - tt) ** 0.6)))
                for j in range(thick):
                    Y = yc - thick // 2 + j
                    col = lit if j == 0 else (mid if j < thick - 2 else dark)
                    _px(new, m2, X, Y, col, mw, H)
                if i % 4 != 3 and tt > 0.05:
                    _px(new, m2, X, yc - thick // 2 - 1, snow, mw, H)
                if i % 9 in (3, 4):
                    _px(new, m2, X, yc - thick // 2 - 2, snow, mw, H)


def rot_r41(new, m2, xl, xr, mw, H, base, bt, rnd) -> None:
    """Rot: a hollow where a limb tore out (a dark irregular hole 13 x 34 px, raw splinters round its lip) in the trunk's upper third, and bracket fungus shelves (pale violet, 12-20 px) up
    the shaded side: the signs of an old tree, visible from the crown road."""
    wd = xr - xl + 1
    hx_ = xl + int(wd * rnd.choice((0.28, 0.70)))
    hy = bt + int((base - bt) * rnd.uniform(0.22, 0.34)) + 18
    for dy in range(-17, 18):
        half = int(round(6.4 * math.sqrt(max(0.0, 1.0 - (dy / 17.5) ** 2)))) + (1 if (dy * 7) % 5 == 0 else 0)
        for dx in range(-half, half + 1):
            X, Y = hx_ + dx + (dy // 6), hy + dy
            if 0 <= X < mw and 0 <= Y < H and m2[Y, X]:
                new[Y, X, :3] = c("131833") if abs(dx) < half - 1 else c("222b54")
        if half:  # the torn rim: pale splinters on the lit left lip, dark on the right
            _px(new, m2, hx_ - half - 1 + (dy // 6), hy + dy, c("c9a272") if dy % 3 else c("9c6a42"), mw, H, False)
            _px(new, m2, hx_ - half - 2 + (dy // 6), hy + dy, c("9c6a42"), mw, H, False)
            _px(new, m2, hx_ + half + 1 + (dy // 6), hy + dy, c("3b221f"), mw, H, False)
    for k in range(3):  # bracket fungus on the right (shaded) face
        fy = bt + int((base - bt) * (0.15 + 0.22 * k)) + rnd.randint(-6, 6) + 30
        fw = rnd.randint(14, 22)
        fx = xr - rnd.randint(4, 14)
        for i in range(fw):
            hh = max(1, int(round(4.4 * math.sqrt(max(0.0, 1.0 - (i / float(fw)) ** 2)))))
            for j in range(hh):
                col = c("8f8aa0") if j == 0 else (c("767f9e") if j == 1 else c("5e6a90"))
                _px(new, m2, fx - fw // 2 + i, fy + j, col, mw, H, False)


def broken_top_r41(new, m2, top, xl, xr, mw, H, bt, R38_, rnd) -> None:
    """The top that broke: the trunk snapped, it was not sawn. (1) A fracture face: along the top, under the snow cap, 5-14 px of RAW pale wood with vertical fibres and a ragged lower edge (the
    bark stops where the break starts). (2) Two broad shards stand on the far edges of the standing surface (never the middle: the hero stands there): one tall (28-46 px, 14-20 wide), one
    short (12-22 px), whose jagged tops are different heights, a lit raw-wood left face, a dark bark right, snow in the notches."""
    wd = xr - xl + 1
    side = rnd.choice((-1, 1))
    teeth = []  # the fibres of a break hang down in teeth 5-12 px wide, 4-26 px long (V shaped), never a level band
    X0 = xl + 1
    while X0 < xr:
        tw_ = rnd.randint(5, 12)
        teeth.append((X0, tw_, rnd.randint(4, 26)))
        X0 += tw_
    tooth = {}
    for (tx0, tw_, td) in teeth:
        for k in range(tw_):
            f = (k + 0.5) / tw_
            tooth[tx0 + k] = 3 + int(round(td * (1.0 - abs(2.0 * f - 1.0) ** 0.8)))
    for X in range(xl + 1, xr):
        if not (0 <= X < mw):
            continue
        y0 = int(top[X]) if top[X] < H else bt
        depth = tooth.get(X, 5)
        for j in range(8, 8 + depth):  # below the snow cap's 8 rows
            Y = y0 + j
            if 0 <= Y < H and m2[Y, X]:
                col = c("c9a272") if (X + (j // 3)) % 4 == 0 else (c("9c6a42") if (X % 3) else c("6b4230"))
                new[Y, X, :3] = col
                new[Y, X, 3] = 255
    # the lead (Run 41 head 1): "the two shards on the top corners read as horns at 1x": one side only, three shards of uneven height stepping DOWN toward the middle, each a saw tooth (a sheer outer
    # face, a long slope inward): the break goes in, it is not a pair of horns
    specs = []
    xcur = xl + 2 if side < 0 else xr - 2
    for hgt, w in ((rnd.randint(30, 40), rnd.randint(9, 12)), (rnd.randint(17, 25), rnd.randint(8, 11)), (rnd.randint(8, 13), rnd.randint(7, 9))):
        specs.append((xcur if side < 0 else xcur - w, w, hgt))
        xcur += w - 1 if side < 0 else -(w - 1)
    for si, (x0, w, hgt) in enumerate(specs):
        for k in range(w):
            X = x0 + k
            if not (0 <= X < mw):
                continue
            f = k / float(max(1, w - 1))
            prof = (1.0 - f) ** 0.8 if side < 0 else f ** 0.8  # tallest at the outer face
            hc = int(round(hgt * max(0.08, prof))) + int(round(1.5 * math.sin(k * 2.3 + hgt))) + (2 if (k * 5 + hgt) % 7 == 0 else 0)
            base_y = int(top[X]) if top[X] < H else bt
            for j in range(max(1, hc)):
                Y = base_y - 1 - j
                if not (0 <= Y < H):
                    continue
                if j >= hc - 2:
                    col = c("8f8aa0")                      # snow on the tip
                elif f < 0.22:
                    col = c("c9a272") if j % 2 else c("9c6a42")  # the pale torn wood, lit
                elif f < 0.6:
                    col = c("9c6a42") if (j + k) % 5 else c("6b4230")
                elif f < 0.85:
                    col = c("6b4230")
                else:
                    col = c("3b221f")
                new[Y, X, :3] = col
                new[Y, X, 3] = 255
                m2[Y, X] = True
        for k in range(w + 2):  # snow heaped at the foot of the shard
            X = x0 + k - 1
            if 0 <= X < mw and k % 2 == 0:
                Y = (int(top[X]) if top[X] < H else bt) - 1
                if 0 <= Y < H:
                    new[Y, X, :3] = c("8f8aa0")
                    new[Y, X, 3] = 255


def bough38(rnd: random.Random, flip: bool) -> np.ndarray:
    """R38: a spruce bough drawn in code (the Run 37 fan was a rectangle cut from a picture: its sky showed as a box). A drooping, tapering limb 70-120 px long, jagged needle fringe along the underside,
    two snow caps on top, dark blue body: RGBA, alpha 0 outside the limb. flip = the limb grows to the left of the trunk."""
    L = rnd.randint(46, 78)
    Hh = 64
    img = np.zeros((Hh, L, 4), dtype=np.uint8)
    body, body2 = c("222b54"), c("2c3764")
    snow1, snow2 = c("8f8aa0"), c("5e6a90")
    droop = rnd.randint(10, 18)
    for x in range(L):
        t = x / float(L - 1)
        yc = 6 + droop * t ** 1.5
        th = 21.0 * (1.0 - t) ** 0.65 + 3.0
        y0, y1 = int(yc - th * 0.35), int(yc + th * 0.65)
        for y in range(max(0, y0), min(Hh - 6, y1)):
            img[y, x, :3] = body if (y - y0) > 3 else body2
            img[y, x, 3] = 255
        # needle fringe: teeth hanging from the underside, 2-6 px, every 3 columns, longer near the trunk
        if x % 3 == 0:
            tl = int(3 + 7 * (1.0 - t) * (0.4 + 0.6 * ((x * 37) % 7) / 6.0))
            for k in range(tl):
                yy = y1 + k
                if 0 <= yy < Hh:
                    img[yy, x, :3] = body
                    img[yy, x, 3] = 255
        # snow on top: a 2 row cap with lumps
        if ((x // 9) % 2 == 0) or t < 0.3:
            for k in range(2 if t > 0.25 else 3):
                yy = y0 - 1 + k
                if 0 <= yy < Hh:
                    img[yy, x, :3] = snow1 if k == 0 else snow2
                    img[yy, x, 3] = 255
    return img[:, ::-1].copy() if flip else img


def _line(img: np.ndarray, x0: int, y0: int, x1: int, y1: int, col: np.ndarray) -> None:
    """A 1 px Bresenham line of an opaque colour (alpha 0/255) clipped to the image."""
    h, w = img.shape[:2]
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    x, y = x0, y0
    for _ in range(400):
        if 0 <= x < w and 0 <= y < h:
            img[y, x, :3] = col
            img[y, x, 3] = 255
        if x == x1 and y == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x += sx
        if e2 <= dx:
            err += dx
            y += sy


def bough39(rnd: random.Random, flip: bool) -> np.ndarray:
    """Run 39 W: a spruce limb as layered NEEDLE FANS (the R38 limb was a flat drooping shelf; a first needle-by-needle cut read as a bead curtain). A tapering stem; along it two rows of
    fronds: each a drooping blade whose lower edge is 2-4 needle tips (a jagged fan, long near the trunk, short at the tip, leaning outward), back row dark, front row body with a lit
    left edge; short up-needles on the stem; snow in clumps on the stem. RGBA with alpha 0 outside the drawn pixels (a real cut-out), 0/255 only. flip = grows to the left of the trunk."""
    from PIL import ImageDraw
    L = rnd.randint(72, 108)
    Hh = 70
    lay = Image.new("RGBA", (L, Hh), (0, 0, 0, 0))
    dr = ImageDraw.Draw(lay)
    dark, body, mid, lit = tuple(int(v) for v in c("131833")) + (255,), tuple(int(v) for v in c("222b54")) + (255,), tuple(int(v) for v in c("2c3764")) + (255,), tuple(int(v) for v in c("3b4a72")) + (255,)
    snow1, snow2, snow3 = c("8f8aa0"), c("767f9e"), c("5e6a90")
    y0 = 11
    droop = rnd.randint(12, 22)

    def ys(x: int) -> int:
        return int(round(y0 + droop * (x / float(L - 1)) ** 1.3))

    def frond(x: int, ya: int, lf: float, wf: float, lean: float, col: tuple, edge: tuple | None) -> None:
        """One drooping tuft: a blade 4-6 px wide at the stem that sweeps outward (lean) and ends in 1-3 needle tips, gaps left between tufts so sky shows through."""
        tips = rnd.randint(1, 3)
        top_l, top_r = x - wf / 2.0, x + wf / 2.0
        pts = [(top_l, ya)]
        for k in range(tips):
            u = (k + 0.5) / tips
            tx = top_l + (top_r - top_l) * u + lean * lf * (0.8 + 0.4 * u)
            ty = ya + lf * (0.62 + 0.38 * rnd.random()) * (1.0 if k == tips // 2 else 0.8)
            if k > 0:  # a notch between two tips
                pts.append((tx - (top_r - top_l) / (2.0 * tips) + lean * lf * 0.4, ya + lf * 0.4))
            pts.append((tx, ty))
        pts.append((top_r + lean * lf * 0.55, ya + lf * 0.4))
        pts.append((top_r, ya))
        dr.polygon([(int(round(px)), int(round(py))) for px, py in pts], fill=col)
        if edge is not None:  # the lit left edge, light from the left
            dr.line([(int(round(top_l)), ya), (int(round(pts[1][0])), max(ya, int(round(pts[1][1])) - 2))], fill=edge)

    # back row: longer, dark, peeking between the front tufts; then the front row (gaps between tufts)
    x = 5
    while x < L - 2:
        t = x / float(L - 1)
        lf = (30.0 - 20.0 * t) * (0.7 + 0.55 * rnd.random())
        frond(x, ys(x) + 1, lf, 5, 0.22, dark, None)
        x += rnd.randint(7, 10)
    x = 3
    while x < L - 2:
        t = x / float(L - 1)
        lf = (24.0 - 16.0 * t) * (0.6 + 0.7 * rnd.random())
        frond(x, ys(x) + 1, lf, 5 if t > 0.3 else 6, 0.2, body, mid)
        if rnd.random() < 0.4:
            frond(x + 2, ys(x + 2) + 1, lf * 0.5, 4, 0.18, mid, lit)  # a short lit tuft in front
        x += rnd.randint(6, 9)
    arr = np.array(lay)
    # short up-needles on top of the stem
    for x in range(3, L - 2, rnd.randint(4, 6)):
        t = x / float(L - 1)
        for k in range(rnd.randint(1, 2)):
            ln = 3 + int(rnd.random() * (6 - 4 * t))
            dx = rnd.randint(-2, 3)
            for j in range(ln):
                yy, xx = ys(x) - 1 - j, x + (dx * j) // max(1, ln)
                if 0 <= yy < Hh and 0 <= xx < L:
                    arr[yy, xx] = (*body[:3], 255)
    # the stem on top: thick at the trunk, 1 px at the tip, a lit top row
    for x in range(L):
        t = x / float(L - 1)
        th = max(1, int(round(4.0 * (1.0 - t) + 1.0)))
        yc = ys(x)
        for j in range(th):
            arr[yc + j, x, :3] = lit[:3] if j == 0 else (mid[:3] if j == 1 else body[:3])
            arr[yc + j, x, 3] = 255
    # snow: clumps on the stem and on the first fronds (2-3 rows with a ragged top)
    x = 2
    while x < L - 3:
        if rnd.random() < 0.62:
            w = rnd.randint(5, 13)
            for k in range(w):
                xx = x + k
                if xx >= L:
                    break
                u = k / float(max(1, w - 1))
                hh = 1 + int(round(2.2 * math.sin(math.pi * u) * (0.6 + 0.4 * rnd.random())))
                yb = ys(xx) - 1
                for j in range(hh):
                    yy = yb - j
                    if 0 <= yy < Hh:
                        arr[yy, xx, :3] = snow1 if j == hh - 1 else (snow2 if j == hh - 2 else snow3)
                        arr[yy, xx, 3] = 255
            x += w + rnd.randint(3, 8)
        else:
            x += rnd.randint(4, 8)
    arr[..., 3] = np.where(arr[..., 3] > 127, 255, 0)
    return arr[:, ::-1].copy() if flip else arr


def find_blocks2(top: np.ndarray, mw: int, h: int) -> list[dict]:
    """R38: plateaus between a rise and a drop of >= 36 px measured over a 32 px window (faces lean and shoulders round off, so no single column steps); xl / xr = the faces' mid-height columns."""
    W = 16
    t = top.astype(np.int32)
    up = [(t[max(0, x - W)] - t[min(mw - 1, x + W)]) >= 36 and t[min(mw - 1, x + W)] < h for x in range(mw)]
    dn = [(t[min(mw - 1, x + W)] - t[max(0, x - W)]) >= 36 and t[max(0, x - W)] < h for x in range(mw)]

    def runs(flags):
        out, x = [], 0
        while x < mw:
            if flags[x]:
                y = x
                while y + 1 < mw and flags[y + 1]:
                    y += 1
                out.append((x + y) // 2)
                x = y + 1
            else:
                x += 1
        return out
    ups, downs = runs(up), runs(dn)
    downs_all = downs + [mw]
    blocks = []
    for xl in ups:
        xr = next((d for d in downs_all if d > xl + 30), None)
        if xr is None:
            continue
        cl, cr = (xl + 28, xr - 28) if xr - xl > 90 else (xl + (xr - xl) // 3, xr - (xr - xl) // 3)  # the crown: past both shoulders
        seg = t[cl:max(cl + 1, min(mw, cr))]
        if seg.size == 0 or int(seg.max()) - int(seg.min()) > 30:
            continue
        bt = int(seg.min())
        base_l = int(t[max(0, xl - 28)])
        base_r = int(t[min(mw - 1, xr + 28)])
        if base_l - bt < 30 and base_r - bt < 30:
            continue
        blocks.append({"xl": xl, "xr": min(xr, mw) - 1, "top": bt, "base_l": base_l, "base_r": base_r})
    return blocks


def find_blocks(top: np.ndarray, mw: int, h: int) -> list[dict]:
    """Plateaus (flat runs) bounded by a rise on the left and a drop on the right of >= 40 px; faces at the window's edge count as bounded by the window."""
    if R38:
        return find_blocks2(top, mw, h)
    blocks = []
    ups = [x for x in range(1, mw) if top[x - 1] - top[x] >= 40 and top[x] < h]
    downs = [x for x in range(1, mw) if top[x] - top[x - 1] >= 40 and top[x - 1] < h]
    if top[0] < h and top[1] < h:
        pass
    downs_all = downs + [mw]
    for xl in ups:
        xr = next((d for d in downs_all if d > xl + 20 and all(abs(int(top[k]) - int(top[xl])) <= 16 for k in range(xl, min(d, mw), 4))), None)
        if xr is None:
            continue
        blocks.append({"xl": xl, "xr": xr - 1, "top": int(min(top[xl:xr])), "base_l": int(top[xl - 1]), "base_r": int(top[min(mw - 1, xr)])})
    return blocks


def decorate(out: np.ndarray, m: np.ndarray, top: np.ndarray, wx0: int, pad: int, scene: str) -> np.ndarray:
    """out: RGBA padded (H x mw x 4), m: solid mask, top: surface row per column. Returns the new RGBA (the silhouette may grow outward)."""
    H, mw = m.shape
    rnd = random.Random(1100 + wx0 // 640)
    blocks = find_blocks(top, mw, H)
    if not blocks:
        return out
    from scipy import ndimage
    new = out.copy()
    m2 = m.copy()
    ys = np.arange(H)[:, None]
    for b in blocks:
        xl, xr, bt = b["xl"], b["xr"], b["top"]
        base = max(b["base_l"], b["base_r"])  # the lower outer ground's top (rows below it are the ground body)
        wd = xr - xl + 1
        rise = base - bt
        wxl = wx0 - pad + xl
        tower = scene == "trail" and wxl < S1_END and 110 <= wd <= 300 and rise >= 150  # fir towers only in the Forest climb-out; the Ridge's blocks are rock / ice cliffs
        # ---- the silhouette: outward lumps along both faces (ledges 2-6 px; a lump every 16-40 rows), only above the outer ground
        for side in (-1, 1):
            edge_x = xl if side < 0 else xr
            ground_y = b["base_l"] if side < 0 else b["base_r"]
            y = bt + rnd.randint(8, 20)
            prof = np.zeros(H, dtype=np.int32)
            while y < ground_y - 6:
                ln = rnd.randint(10, 30)
                amp = rnd.choice((-3, -2, 3, 4, 5, 6))  # a ledge lump out (art may overhang the collision by a few px) or a bite in (<= 3 px)
                for k in range(ln):
                    if y + k >= H:
                        break
                    v = int(round(amp * math.sin(math.pi * (k + 0.5) / ln) ** 0.7))
                    if abs(v) > abs(prof[y + k]):
                        prof[y + k] = v
                y += ln + rnd.randint(4, 18)
            for yy in range(bt + 6, ground_y):
                edge_x = _edge(m, yy, xl if side < 0 else xr, side)
                e = int(prof[yy])
                if tower:
                    e += int(round((24 if R41_TRUNKS else 14) * math.exp(-(ground_y - yy) / (52.0 if R41_TRUNKS else 36.0))))  # the root flare: a trunk widens at its foot
                if e > 0:
                    for k in range(1, e + 1):
                        X = edge_x + side * k
                        if 0 <= X < mw and not m2[yy, X]:
                            m2[yy, X] = True
                elif e < 0:
                    for k in range(0, -e):
                        X = edge_x - side * k
                        if 0 <= X < mw:
                            m2[yy, X] = False
                            new[yy, X, 3] = 0
        # ---- the material: bark (a tower) or rock, over the block's whole above-ground body, light from the LEFT
        x1, x2 = max(0, xl - 8), min(mw, xr + 9)
        reg = m2[:, x1:x2].copy()
        reg[base + 46:, :] = False  # the material runs 46 px below the foot, darkening into the ground body by a Bayer mix (no hard bottom edge)
        reg[:max(0, bt - 12), :] = False
        if tower or not R38:
            t = tex("bark" if tower else "rock")
        else:  # R38: rock by role (tools/r37a/rocks38.py), never the one masonry picture
            import rocks38
            t = rocks38.get(rocks38.kind_for(scene, wxl, rise, wd))
        patch = bark_r40(t, H, x2 - x1, wxl) if (tower and R38) else mirror(t, H, x2 - x1, (wxl * 3) % 400, 0)
        d_edge = ndimage.distance_transform_edt(m2[:, x1:x2])
        # rows below `base` are the ground body: keep the generic painting there
        for yy in range(H):
            for xx in range(x2 - x1):
                if not reg[yy, xx]:
                    continue
                col = patch[yy, xx, :3].astype(np.float32)
                u = (xx + x1 - xl) / float(max(1, wd - 1))  # 0 at the left face .. 1 at the right face
                if tower:
                    shade = 1.0 - 0.55 * max(0.0, min(1.0, u)) ** 1.2  # a cylinder: lit left, dark right
                else:
                    shade = 1.0 - 0.45 * max(0.0, min(1.0, u)) ** 1.5
                de = d_edge[yy, xx]
                if de <= 2.0 and u < 0.5:
                    shade = 1.25  # the lit rim on the left-facing surface
                elif de <= 3.0 and u >= 0.5:
                    shade = 0.55  # the dark rim on the right-facing surface
                # strata that follow the shape: a darker line at every 13th iso-line of the surface distance (broken)
                if tower:
                    pass
                elif int(de) % 13 == 0 and 4 <= de < 60 and BAY[yy % 4, (xx + x1 + wx0) % 4] < 0.55:
                    shade *= 0.72
                if yy >= base:  # below the foot: fade to the ground body
                    f = (yy - base) / 46.0
                    if BAY[yy % 4, (xx + x1) % 4] < f:
                        continue
                    shade *= 1.0 - 0.4 * f
                new[yy, xx + x1, :3] = np.clip(col * shade, 0, 255).astype(np.uint8)
                new[yy, xx + x1, 3] = 255
        # ---- a ragged edge on rock: chips bitten out of the two faces (1-3 px deep, stippled) so the sides are never ruler-straight
        if not tower:
            for side in (-1, 1):
                edge_x = xl if side < 0 else xr
                for yy in range(bt + 12, base - 4):
                    edge_x = _edge(m, yy, xl if side < 0 else xr, side)
                    h_ = ((yy * 2654435761 + (wx0 + edge_x) * 40503) >> 9) & 15
                    depth = 3 if h_ == 0 else (2 if h_ < 3 else (1 if h_ < 6 else 0))
                    for k in range(depth):
                        X = edge_x - side * k
                        if 0 <= X < mw and BAY[yy % 4, X % 4] < 0.8:
                            new[yy, X, 3] = 0
        # ---- the top: a snow cap (6-8 px, lumps that droop 3-5 px over the sides, lit)
        for xx in range(xl - 4, xr + 5):
            if not (0 <= xx < mw):
                continue
            edge = max(0, xl - xx, xx - xr)
            mid = 1.0 - abs((xx - xl) / max(1.0, wd - 1) * 2 - 1)  # 1 at the middle: a dome of snow, 3 px at the edges, 10 px high in the middle
            capd = (3 + int(round(7 * mid ** 0.8)) if edge == 0 else max(0, 4 - edge)) + int(round(1.2 * math.sin((xx + wx0) / 7.0)))
            for k in range(capd):
                y = (int(top[xx]) if R38 and top[xx] < H else bt) + k - (1 if edge else 0)
                if 0 <= y < H and (m2[y, xx] or edge):
                    new[y, xx, :3] = c("8f8aa0") if k == 0 else (c("767f9e") if k < 3 else c("5e6a90"))
                    new[y, xx, 3] = 255
                    m2[y, xx] = True
            # drooping lumps: over the sides every ~30 px a 4-7 px snow droop with icicles under it
        for side in (-1, 1):
            edge_x = xl if side < 0 else xr
            for dx0 in range(rnd.randint(4, 14), wd - 6, rnd.randint(26, 44)):
                if wd < 70 and dx0 > 6:
                    break
        # icicles under the lumps/overhangs: any boundary pixel of m2 with air below and a lump above gets a hanging spike (sparse)
        under = m2 & ~np.roll(m2, -1, axis=0)
        under[:bt - 4, :] = False
        under[base:, :] = False
        cols = np.nonzero(under[:, x1:x2].any(0))[0]
        for xx in cols[::1]:
            if rnd.random() > 0.11:
                continue
            ysx = np.nonzero(under[:, xx + x1])[0]
            y0 = int(ysx[0])
            ln = rnd.randint(5, 17)
            for k in range(1, ln):
                yy = y0 + k
                if yy < H and not m2[yy, xx + x1]:
                    new[yy, xx + x1, :3] = c("8f8aa0" if k < 3 else ("767f9e" if k < ln * 0.6 else "5e6a90"))
                    new[yy, xx + x1, 3] = 255
        # ---- cracks: wandering dark lines from the surface inward
        for _ in range(max(2, wd // 40)):
            side = rnd.choice((-1, 1))
            y = rnd.randint(bt + 20, max(bt + 21, base - 30))
            x = xl + 2 if side < 0 else xr - 2
            for k in range(rnd.randint(14, 44)):
                if not (0 <= x < mw and 0 <= y < H) or not m2[y, x]:
                    break
                new[y, x, :3] = c("131833")
                x += -side if rnd.random() < 0.8 else 0
                y += rnd.choice((-1, 0, 1, 1))
        # ---- a fir tower's boughs and crown
        if tower:
            bough = tex("bough") if not R38 else None
            y = bt + 18
            flip = False
            while y < base - 40:
                bimg = (bough[:, ::-1] if flip else bough) if not R38 else bough39(rnd, flip)
                bh, bw = bimg.shape[:2]
                ox = (xl - bw + 22) if flip else (xr - 22)  # the fan's inner end overlaps the trunk's edge
                for yy in range(bh):
                    for xx in range(bw):
                        X, Y = ox + xx, y + yy
                        if 0 <= X < mw and 0 <= Y < H and bimg[yy, xx, 3] > 0:
                            new[Y, X] = bimg[yy, xx]
                            m2[Y, X] = True if (X < xl or X > xr) and False else m2[Y, X]
                flip = not flip
                y += rnd.randint(46, 64) if not R38 else rnd.randint(110, 170)  # R38: sparse limbs, not a comb
            if R41_TRUNKS:
                broken_top_r41(new, m2, top, xl, xr, mw, H, bt, R38, rnd)
                roots_r41(new, m2, top, xl, xr, mw, H, base, rnd)
                rot_r41(new, m2, xl, xr, mw, H, base, bt, rnd)
            # the top is a SNAPPED STUMP: jagged splinters of raw wood (a lit left side, bark on the right) rise 4-17 px above the platform in shards 3-8 px wide, snow heaped between them
            x = xl if not R41_TRUNKS else xr + 1
            while x <= xr:
                wsh = rnd.randint(3, 8)
                hsh = rnd.randint(8, 27) if not R38 else rnd.randint(3, 9)  # R38: a low broken crown, not a brush
                if R38 and rnd.random() < 0.45:
                    x += wsh + rnd.randint(2, 9)
                    continue
                for k in range(wsh):
                    X = x + k
                    if X > xr or X >= mw:
                        break
                    tip = hsh - abs(2 * k - wsh) * hsh // max(1, wsh * 2) if wsh > 1 else hsh
                    for j in range(max(1, tip)):
                        Y = (int(top[X]) if R38 and top[X] < H else bt) - 1 - j
                        if 0 <= Y < H and not m2[Y, X]:
                            u = (X - xl) / float(max(1, xr - xl))
                            new[Y, X, :3] = c("9c6a42") if (u < 0.45 and j < tip - 1) else (c("6b4230") if u < 0.8 else c("3b221f"))
                            new[Y, X, 3] = 255
                            if j == tip - 1 and rnd.random() < 0.6:
                                new[Y, X, :3] = c("8f8aa0")  # a snow tip on the shard
                x += wsh + rnd.randint(0, 3)
    new[..., 3] = np.where(new[..., 3] > 127, 255, 0)
    # every pixel this pass changed is snapped back onto the palette (the shading multiplies colours: palette only ships)
    chg = (new[..., :3] != out[..., :3]).any(-1) & (new[..., 3] > 0)
    if chg.any():
        snap = Pal(_names("belltower", 1, 10) + _names("dream", 3, 5) + ["leather_dark", "leather_mid"])
        new[chg, :3] = snap.snap(new[chg, :3].astype(np.float32))
    return new
