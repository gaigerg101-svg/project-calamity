#!/usr/bin/env python3
"""Run 18 lane C: the Fall's original art, drawn in code from the kit (no mock-up is read).

  art/arenas/fall/clouds/c<layer>_<variant>.png   1280 x 240, three layers (back to front) x three variants: torn storm cloud from
        periodic value noise (wraps sideways for the drift), each mass fading to clear at the tile's top and bottom so any variant
        stacks on any other (never a repeated scallop); a moonlit top rim, a dithered belly.
  art/arenas/fall/strip/b<N>_filler_<a|b|c>.png   304 x 192: the dead god's spine, one vertebra module per filler; its right edge is
        the cliff's face. Bone first; each band adds its own life on the bone (terraces, stacks, works, slums, bare, foundations).
  art/arenas/fall/strip/b<N>_landmark.png         304 x 384 (band 1: 1392 x 1008, the Cloister's underside)

    python tools/r18/fall.py
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402
from kit import Canvas, c  # noqa: E402

ROOT = kit.ROOT
OUT = ROOT / "art/arenas/fall"
for k, v in {"gate_07": "#75646f", "gate_08": "#8d7578", "yard_06": "#774a78", "dream_06": "#8173a6"}.items():
    kit.P.setdefault(k, v)

# cool blue-steel (the lead, walk m3: "the hero is dim grey on dark purple"): his coat is purple-grey, so the clouds he falls past take
# the other hue, a step lighter at the back, darker in front
CLOUD_RAMPS = [["bt_02", "bt_03", "bt_04", "bt_05"], ["bt_02", "bt_03", "bt_04", "bt_06"], ["yard_01", "bt_02", "bt_03", "bt_04"]]


def pnoise(seed: int, w: int, h: int, cell: int) -> list[list[float]]:
    """Value noise that wraps in x (w must be a multiple of cell)."""
    rng = random.Random(seed)
    gw, gh = w // cell, h // cell + 2
    g = [[rng.random() for _ in range(gw)] for _ in range(gh)]

    def sm(t: float) -> float:
        return t * t * (3 - 2 * t)
    out = []
    for y in range(h):
        gy, fy = int(y / cell), (y / cell) % 1
        row = []
        for x in range(w):
            gx, fx = int(x / cell), (x / cell) % 1
            a = g[gy][gx % gw] + (g[gy][(gx + 1) % gw] - g[gy][gx % gw]) * sm(fx)
            b = g[gy + 1][gx % gw] + (g[gy + 1][(gx + 1) % gw] - g[gy + 1][gx % gw]) * sm(fx)
            row.append(a + (b - a) * sm(fy))
        out.append(row)
    return out


def cloud_tile(layer: int, variant: int) -> Canvas:
    """RICH (the lead: noise clouds read as blobs): each tile is 3-5 PixelLab text-only cloud pieces (bank, tower, puff, storm bank),
    palette-snapped per depth (back: small and dim; front: big and dark), placed with clear sky between them, every piece inside the
    tile's rows (tiles stack in any order) and inside its columns (a tile's ends are clear sky: no piece is ever cut)."""
    import random as _r
    W, H = 1280, 240
    cv = Canvas(W, H)
    rng = _r.Random(500 + layer * 10 + variant)
    names = [["pl_cloud_puff", "pl_cloud_bank"], ["pl_cloud_bank", "pl_cloud_tower", "pl_cloud_puff"], ["pl_cloud_storm", "pl_cloud_tower", "pl_cloud_bank"]][layer]
    gain = [0.55, 0.68, 0.5][layer]
    x = rng.randint(4, 200)
    while x < W:
        name = rng.choice(names)
        im = kit.load_piece(name)
        if name in ("pl_cloud_bank", "pl_cloud_storm", "pl_cloud_tower"):
            im = kit.round_ends(kit.ragged_bottom(im, 14, rng.randint(0, 99)), rng.randint(0, 99))
        if rng.random() < 0.5:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        im = kit.snap(im, gain=gain, gamma=1.05, only=kit.CLOUD_FAMILIES)
        w, h = im.size
        if h > H - 8:
            im = im.crop((0, h - (H - 8), w, h))
            h = H - 8
        y = rng.randint(4, max(4, H - 4 - h))
        if x + w > W - 4:
            break  # Run 18 C (the lead, walk b2: hard vertical cloud edges at dawn): no piece crosses the tile's ends. After the turn a
            # tile is drawn once (its banks tear away west), so a piece wrapped across the seam showed as a straight cut
        cv.paste(im, x, y)
        x += w + rng.randint(80, 260)
    kit.drop_small(cv, 400)
    return cv


def _drop_small(cv: Canvas, min_area: int) -> None:
    """Clear every detached piece under `min_area` px (a lone puff reads as a floating chunk)."""
    import numpy as np
    import cv2
    a = np.asarray(cv.im).copy()
    op = (a[..., 3] > 0).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(op, connectivity=8)
    small = np.zeros(n, bool)
    small[1:] = st[1:, cv2.CC_STAT_AREA] < min_area
    a[small[lab]] = 0
    cv.im = Image.fromarray(a)
    cv.px = cv.im.load()


# ---------------- the spine strip ----------------
BONE = ["gate_03", "gate_04", "gate_05", "gate_06", "gate_07"]  # the god's bone in the fall's dark: two values over the sky at most
ROCK = ["ink", "gate_01", "gate_02", "gate_03"]


def vertebra(cv: Canvas, x0: int, y0: int, w: int, h: int, seed: int, seam: bool = False) -> None:
    """One module of the cliff's face (its right edge is the face, x0 + w): dark rock with an irregular face line, and one vertebra of the
    god's spine bulging out of it: a rounded drum with lit endplates, a spur pointing out and down into the void. The face line wanders
    (rock, bone, spur), so the cliff never reads as a cut column; deeper in (west) the rock darkens and dithers away."""
    rng = random.Random(seed)
    face = x0 + w
    ph = [rng.random() * 6.28 for _ in range(3)]
    # the rock's face line, x as a function of y (whole px), well inside the strip's right edge
    def rock_edge(y: int) -> int:
        return face - 34 + int(10 * math.sin(y / 23.0 + ph[0]) + 6 * math.sin(y / 9.0 + ph[1]) + 3 * math.sin(y / 4.0 + ph[2]))
    for y in range(y0, y0 + h):
        re = rock_edge(y)
        for x in range(x0, re):
            u = (x - x0) / w
            fade = min(1.0, u / 0.4)
            if kit.bayer4(x, y) < fade:
                v = 0.12 + 0.5 * u + 0.1 * math.sin((x * 0.4 + y) / 13.0)
                if re - x < 2:
                    v += 0.25  # the rock's lit face (the open east)
                cv.put(x, y, kit.ramp_at(ROCK, v, x, y))
        cv.put(re, y, c("ink"))
    # the vertebral body: a drum bulging out of the rock face
    top, bot = y0 + 22, y0 + h - 24
    mid = (top + bot) / 2
    for y in range(top, bot + 1):
        t = abs(y - mid) / ((bot - top) / 2)
        bulge = int(26 * math.sqrt(max(0.0, 1 - t ** 4)))  # how far it stands out of the rock
        xl = rock_edge(y) - 40
        xr = rock_edge(y) + bulge - 6
        for x in range(xl, xr + 1):
            uu = (x - xl) / max(1, xr - xl)
            v = 0.25 + 0.55 * uu
            if y - top < 3:
                v = 0.95  # the upper endplate catches the light
            elif bot - y < 3:
                v = 0.4
            if (x * 5 + y * 11) % 31 == 0:
                v -= 0.3
            cv.put(x, y, kit.ramp_at(BONE, v, x, y))
        cv.put(xr + 1, y, c("ink"))
    for x in range(rock_edge(top) - 40, rock_edge(top) + 20):
        cv.put(x, top - 1, c("ink"))
        cv.put(x, bot + 1, c("ink"))
    # the spur: out of the drum's lower half, east and down into the void
    sx, sy = rock_edge(int(mid)) + 14, int(mid + (bot - top) * 0.15)
    ln = rng.randint(18, 30)
    for k in range(ln):
        u = k / ln
        half = max(1, int(6 * (1 - u)))
        cx, cy = sx + k, sy + int(u * u * 14)
        for d in range(-half, half + 1):
            cv.put(cx, cy + d, c(BONE[3]) if d < 0 else c(BONE[1]))
        cv.put(cx, cy - half - 1, c("ink"))
        cv.put(cx, cy + half + 1, c("ink"))
    # cracks
    for _ in range(2):
        x = rock_edge(int(mid)) - 30 + rng.randint(0, 40)
        y = top + 6 + rng.randint(0, max(1, bot - top - 30))
        for k in range(rng.randint(6, 14)):
            cv.put(x, y, c(BONE[0]))
            x += rng.choice((-1, 0, 0, 1))
            y += 1
    if seam:
        sxx = rock_edge(int(mid)) - 14
        for y in range(top + 6, bot - 6):
            cv.put(sxx + int(2 * math.sin(y / 9.0)), y, c("ichor_1"))


def band_life(cv: Canvas, band: int, x0: int, y0: int, w: int, h: int, seed: int) -> None:
    """What clings to the bone in each band: low-contrast silhouettes at most two values from the bone (FINALE_WORLD.md 6.1)."""
    rng = random.Random(seed)
    dark = c("gate_03")
    lit = c("gate_05")
    win = c("ichor_1")
    if band == 2:  # the faculty terraces: a terrace wall with a balustrade, a cypress
        ty = y0 + rng.randint(60, 110)
        cv.rect(x0 + 40, ty, 120, 6, lit)
        cv.rect(x0 + 40, ty + 6, 120, 34, dark)
        for bx in range(x0 + 44, x0 + 160, 6):
            cv.rect(bx, ty - 7, 2, 7, dark)
        cx = x0 + rng.randint(60, 140)
        for k in range(40):
            hw = int(5 * math.sin(k / 40 * math.pi)) + 1
            cv.rect(cx - hw, ty - 7 - k, hw * 2, 1, c("gate_02"))
        for wx in range(x0 + 56, x0 + 150, 22):
            cv.rect(wx, ty + 14, 6, 10, win if rng.random() < 0.4 else c("gate_02"))
    elif band == 3:  # the stacks: little houses stacked on the ledges of the bone
        for k in range(rng.randint(2, 4)):
            hx = x0 + rng.randint(20, 120)
            hy = y0 + rng.randint(30, h - 60)
            hw, hh = rng.randint(30, 52), rng.randint(22, 36)
            cv.rect(hx, hy, hw, hh, dark)
            for i in range(hw // 2 + 2):  # a slate roof
                cv.rect(hx - 2 + i, hy - i // 2 - 1, hw + 4 - 2 * i, 1, c("gate_02"))
            for wx in range(hx + 5, hx + hw - 5, 10):
                cv.rect(wx, hy + 8, 3, 5, win if rng.random() < 0.25 else c("gate_02"))
    elif band == 4:  # the works: brass pipes up the spine, a gantry, steam
        for px in (x0 + 150, x0 + 172):
            cv.rect(px, y0, 4, h, c("ichor_1"))
            cv.rect(px, y0, 1, h, c("gate_05"))
            for jy in range(y0 + 10, y0 + h, 40):
                cv.rect(px - 1, jy, 6, 3, c("gate_03"))
        gy = y0 + rng.randint(50, 130)
        cv.rect(x0 + 60, gy, 120, 3, c("gate_04"))
        for gx in range(x0 + 62, x0 + 180, 12):
            cv.put(gx, gy + 3, c("gate_04"))
            cv.put(gx + 1, gy + 4, c("gate_04"))
    elif band == 5:  # the slag slums: scaffold poles and shanty boards, two values
        for k in range(rng.randint(3, 5)):
            sx = x0 + rng.randint(30, 160)
            cv.rect(sx, y0, 2, h, c("gate_02"))
        for k in range(rng.randint(3, 5)):  # walkways between the poles (touching them: nothing floats)
            by = y0 + rng.randint(20, h - 20)
            cv.rect(x0 + 30, by, 140, 2, c("gate_03"))
    elif band == 7:  # the foundations: a rib arching out from the spine, mist
        for k in range(120):
            u = k / 119
            x = int(x0 + w * 0.55 - u * w * 0.5)
            y = int(y0 + h * 0.2 + math.sin(u * math.pi * 0.9) * -30 + u * h * 0.6)
            cv.rect(x - 4, y - 4, 9, 9, kit.ramp_at(BONE, 0.6, x, y))


def filler(band: int, variant: int) -> Canvas:
    W, H = 304, 192
    cv = Canvas(W, H)
    vertebra(cv, 0, 0, W, H, seed=band * 10 + variant, seam=(band == 6 and variant == 1))
    band_life(cv, band, 0, 0, W, H, seed=band * 31 + variant)
    _drop_small(cv, 400)
    return cv


def landmark(band: int) -> Canvas:
    W, H = 304, 384
    cv = Canvas(W, H)
    vertebra(cv, 0, 0, W, 192, seed=band * 10 + 7, seam=band in (4, 6))
    vertebra(cv, 0, 192, W, 192, seed=band * 10 + 8, seam=band == 6)
    for k in range(3):
        band_life(cv, band, 0, k * 120, W, 140, seed=band * 97 + k)
    _drop_small(cv, 400)
    return cv


def band1() -> Canvas:
    """1392 x 1008: the Cloister's underside, pinned at world y 432..1440 west of the cliff plane (x 1344..2736). The deck's arcade
    footings on the bone, the backs of the statues' plinths, then the spine itself going down: vertebrae along the cliff face (the
    right edge) with the cliff's rock spreading west under the whole Cloister, dark and low-contrast."""
    W, H = 1392, 1008
    cv = Canvas(W, H)
    rng = random.Random(1)
    # the rock under the Cloister: one dark coursed mass, its top line ragged under the arcade's footings
    for x in range(W):
        top = 18 + int(6 * math.sin(x / 41.0) + 4 * math.sin(x / 13.0))
        for y in range(top, H):
            v = 0.2 + 0.25 * (1 - y / H) + 0.1 * math.sin(x / 90.0 + y / 70.0)
            cv.put(x, y, kit.ramp_at(ROCK, v, x, y))
    # footings: a bone pier under every other arch of the deck (the arcade's bays are 64 px)
    for k, x in enumerate(range(32, W - 304, 128)):
        h = rng.randint(70, 140)
        for y in range(0, h):
            hw = 10 + y // 12
            for xx in range(x - hw, x + hw):
                cv.put(xx, y, kit.ramp_at(BONE, 0.45 + 0.35 * ((xx - x + hw) / (2 * hw)) - y / (h * 3), xx, y))
            cv.put(x - hw, y, c("ink"))
    # the spine down the right edge: vertebrae every 192 px
    for k, y in enumerate(range(0, H, 192)):
        if H - y >= 96:
            vertebra(cv, W - 304, y, 304, min(192, H - y), seed=900 + k, seam=k == 3)
    # the snapped rib of the Edge (FINALE_WORLD: the broken rib at the top of band 1)
    for kk in range(140):
        u = kk / 139
        x = int(W - 40 - u * 260)
        y = int(20 + u * 200 + 30 * math.sin(u * 2.5))
        for d in range(-6, 7):
            cv.put(x + d // 3, y + d, kit.ramp_at(BONE, 0.5 + d / 20.0, x, y))
    return cv


def main() -> None:
    (OUT / "clouds").mkdir(parents=True, exist_ok=True)
    (OUT / "strip").mkdir(parents=True, exist_ok=True)
    for layer in range(3):
        for v in range(3):
            p = OUT / ("clouds/c%d_%d.png" % (layer, v))
            cloud_tile(layer, v).save(p)
            kit.record(p, "tools/r18/fall.py", ["code: periodic value-noise cloud"])
    for band in range(2, 8):
        for v in range(3):
            p = OUT / ("strip/b%d_filler_%s.png" % (band, "abc"[v]))
            filler(band, v).save(p)
            kit.record(p, "tools/r18/fall.py", ["code: vertebra module", "code: band life"])
        p = OUT / ("strip/b%d_landmark.png" % band)
        landmark(band).save(p)
        kit.record(p, "tools/r18/fall.py", ["code: vertebra module", "code: band life"])
    for v in range(3):
        p = OUT / ("strip/b1_filler_%s.png" % "abc"[v])
        filler(1, v).save(p)
        kit.record(p, "tools/r18/fall.py", ["code: vertebra module"])
    p = OUT / "strip/b1_landmark.png"
    band1().save(p)
    kit.record(p, "tools/r18/fall.py", ["code: rock, footings, vertebrae, the snapped rib"])
    p = OUT / "ground/bottom.png"
    p.parent.mkdir(parents=True, exist_ok=True)
    bottom().save(p)
    kit.record(p, "tools/r18/fall.py", ["code: hills, the god's ribs, the lake, the shore, the slab"])
    print("wrote the fall's clouds, strip and the Bottom")


def _rib_df(cv: Canvas, p0, p1, p2, t0: float, t1: float, ramp: list[str], joint_every: int = 26) -> None:
    """A bone rib along a quadratic curve, rasterised from a distance field: lit / mid / shadow bands across it, an ink rim."""
    import numpy as np
    H, W = cv.h, cv.w
    xs = [p0[0], p1[0], p2[0]]
    ys = [p0[1], p1[1], p2[1]]
    pad = int(max(t0, t1)) + 2
    bx0, bx1 = max(0, int(min(xs)) - pad), min(W, int(max(xs)) + pad)
    by0, by1 = max(0, int(min(ys)) - pad), min(H, int(max(ys)) + pad)
    if bx1 <= bx0 or by1 <= by0:
        return
    yy, xx = np.mgrid[by0:by1, bx0:bx1].astype(np.float32)
    n = 260
    best = np.full(yy.shape, 1e9, np.float32)
    side = np.zeros(yy.shape, np.float32)
    thick = np.zeros(yy.shape, np.float32)
    along = np.zeros(yy.shape, np.int32)
    for i in range(n + 1):
        u = i / n
        x = (1 - u) ** 2 * p0[0] + 2 * (1 - u) * u * p1[0] + u * u * p2[0]
        y = (1 - u) ** 2 * p0[1] + 2 * (1 - u) * u * p1[1] + u * u * p2[1]
        tx = 2 * (1 - u) * (p1[0] - p0[0]) + 2 * u * (p2[0] - p1[0])
        ty = 2 * (1 - u) * (p1[1] - p0[1]) + 2 * u * (p2[1] - p1[1])
        ln = math.hypot(tx, ty) or 1.0
        nx, ny = -ty / ln, tx / ln
        d2 = (xx - x) ** 2 + (yy - y) ** 2
        m = d2 < best
        best = np.where(m, d2, best)
        side = np.where(m, (xx - x) * nx + (yy - y) * ny, side)
        bulge = 1.0 + 0.07 * math.sin(i * 0.071) + 0.04 * math.sin(i * 0.23)  # a rib's width wanders slowly (no pipe, no bamboo joints)
        thick = np.where(m, (t0 + (t1 - t0) * u) * bulge, thick)
        along = np.where(m, i, along)
    half = thick / 2.0
    dist = np.sqrt(best)
    ys_, xs_ = np.nonzero(dist <= half)
    for a, b in zip(ys_, xs_):
        x, y = bx0 + b, by0 + a
        if dist[a, b] > half[a, b] - 1.0:
            col = c("ink")
        elif along[a, b] % joint_every == 0 and 3 < along[a, b] < n - 3:
            col = c(ramp[0])
        else:
            sv = side[a, b] / max(half[a, b], 1.0) * 0.5 + 0.5
            col = c(ramp[3]) if sv < 0.3 else (c(ramp[2]) if sv < 0.7 else c(ramp[1]))
            pore = (x * 7 + y * 13 + (x * y) % 11) % 23 == 0 or ((x * 5 + y * 3) % 41 == 0 and sv < 0.7)
            if pore and 0.15 < sv < 0.85:
                col = c(ramp[1]) if sv < 0.5 else c(ramp[2])  # the bone's pores and pits: no smooth pipe
        cv.put(x, y, col)


def bottom() -> Canvas:
    """1184 x 662, its ground line at row 561 (world y 1376) and his landing at column 740: the bottom of the shaft at dawn. Transparent
    above (the shared dawn sky shows). Far hills on the horizon, the god's ribs arching over the shore and the lake in four ranks (the
    farther, the smaller and paler), the amber Ichor lake to the east with the dawn on it, the stony shore he lands on, the slab."""
    W, H, G = 1184, 662, 561
    cv = Canvas(W, H)
    for k in ("yard_07", "yard_08", "yard_09", "yard_10", "dream_06", "dream_07", "dream_08", "dream_09"):
        kit.P.setdefault(k, {"yard_07": "#94587a", "yard_08": "#b0687a", "yard_09": "#c97f6e", "yard_10": "#dc9a64", "dream_06": "#8173a6",
                             "dream_07": "#9a8cb8", "dream_08": "#b3a2c4", "dream_09": "#cdb2c0"}[k])
    # far hills: a noise ridge, dusk-violet, its top lit by the dawn
    rng = random.Random(6)
    ph = [rng.random() * 6.28 for _ in range(3)]
    for x in range(W):
        top = int(G - 64 + 14 * math.sin(x / 90.0 + ph[0]) + 7 * math.sin(x / 31.0 + ph[1]) + 3 * math.sin(x / 11.0 + ph[2]))
        for y in range(top, G):
            cv.put(x, y, c("yard_07") if y == top else kit.ramp_at(["dream_06", "yard_06", "dream_05"], (y - top) / 60.0, x, y))
    # the lake: east of the shore, the dawn on it: pale near the far shore, deep amber toward us, glint lines that break up
    shore_x = 790
    for y in range(G - 30, G + 1):
        k = (y - (G - 30)) / 30.0
        for x in range(shore_x - int((G - y) * 0.6), W):
            v = 0.85 - 0.7 * k
            if (y % 4 == 0) and ((x // 9 + y) % 5 != 0) and k < 0.7:
                v += 0.18  # glints
            cv.put(x, y, kit.ramp_at(["ichor_1", "yard_08", "yard_09", "yard_10"], v, x, y))
    # the ribs: they come down out of the dark overhead (the spine is above the frame) and bury their tips in the shore and the lake;
    # three ranks, back to front: the farther, the thinner and paler (aerial perspective in the dawn)
    ranks = [(0.55, ["dream_06", "dream_07", "dream_08", "dream_09"], 18, [150, 470, 820, 1100]),
             (0.75, ["yard_06", "dream_06", "dream_07", "dream_08"], 26, [60, 420, 900]),
             (1.0, ["yard_03", "yard_04", "yard_05", "dream_04"], 30, [250, 1010])]
    for sc, ramp, th, xs in ranks:
        for xg in xs:
            _rib_df(cv, (xg - int(470 * sc), -40), (xg - int(90 * sc), G - int(560 * sc)), (xg, G + 6), th * 0.7, th, ramp, joint_every=10 ** 6)  # Run 18 C: no joint bands (they read as bamboo)
    # the shore: dark stone with a dawn-lit top, pebbles, the slab where he lands
    for x in range(W):
        top = G + (0 if x < shore_x else 2)
        for y in range(top, H):
            v = 0.55 - (y - top) / 160.0 + (0.08 if (x * 3 + y * 7) % 23 == 0 else 0.0)
            cv.put(x, y, c("yard_09") if y == top else kit.ramp_at(["gate_01", "yard_01", "yard_02", "yard_04"], v, x, y))
    for x in range(708, 772):  # the landing slab (the opening lands on it at night too)
        for y in range(G - 8, G + 6):
            cv.put(x, y, c("yard_08") if y == G - 8 else (c("yard_04") if y < G + 2 else c("yard_02")))
        cv.put(x, G - 9, c("ink"))
    for y in range(G - 8, G + 6):
        cv.put(707, y, c("ink"))
        cv.put(772, y, c("ink"))
    return cv

if __name__ == "__main__":
    main()

