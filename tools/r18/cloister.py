#!/usr/bin/env python3
"""Run 18 lane C: the Cloister (`ledge`) layers, composed from the kit (no mock-up is read). The far sky is the shared one (tools/r18/sky.py).

  mid_far   1024 x 432  (30%)  the academy's far towers on their spine-pillars, rising out of the sea of cloud: low-contrast silhouettes
                               (PixelLab bell tower, tower, buttress and the far castle, recoloured to the far ramp), mist at their feet
  mid_near  1280 x 496  (51%)  the Cloister's own bell tower two thirds along (the landmark), a flying buttress at the west end, the
                               spine-ribs under the walkway's line going down into the cloud; transparent where the sky shows
Value plan: mid_far stays inside the sky's own band (two steps above the sea at most); mid_near is darker than the sky with a moonlit
rim; nothing behind the fighters' heights is lighter than dream_04.

    python tools/r18/cloister.py
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402
from kit import Canvas, c  # noqa: E402

ROOT = kit.ROOT
OUT = ROOT / "art/arenas/ledge"
FAR_RAMP = ["yard_01", "yard_01", "yard_02", "yard_02", "dream_02", "yard_03"]
NEAR_RAMP = ["night", "yard_01", "gate_02", "yard_02", "yard_03", "dream_03", "dream_04"]
GLASS_WARM = ["yard_03", "ichor_1", "ichor_1"]  # lit windows: dim amber at most (gold stays the parry tell)
SEA = ["gate_01", "yard_01", "yard_02", "dream_02"]
for k, v in {"dream_06": "#8173a6", "dream_07": "#9a8cb8"}.items():
    kit.P.setdefault(k, v)


def _mist(cv: Canvas, y0: int, y1: int, ramp: list[str], seed: int) -> None:
    """Cloud mist rising over the feet of everything: a lumpy top line, ordered dither thickening downward."""
    rng = random.Random(seed)
    import math
    tops = []
    ph = [rng.random() * 6.28 for _ in range(3)]
    for x in range(cv.w):
        tops.append(int(y0 + 8 * math.sin(x / 37.0 + ph[0]) + 5 * math.sin(x / 13.0 + ph[1]) + 3 * math.sin(x / 7.0 + ph[2])))
    for x in range(cv.w):
        for y in range(max(0, tops[x]), y1):
            k = (y - tops[x]) / max(1, (y1 - tops[x]))
            if y == tops[x]:
                cv.put(x, y, c(ramp[2]))
            elif k > 0.12 or kit.bayer4(x, y) < k * 8:
                cv.put(x, y, kit.ramp_at(ramp[:3], 0.8 - 0.6 * k, x, y))


def mid_far() -> Canvas:
    W, H = 1024, 432
    cv = Canvas(W, H)
    tower = kit.snap(kit.load_piece("pl_towerface"), gain=0.6, gamma=1.05)  # RICH: the pieces keep their own hues, a step dim far off
    bell = kit.snap(kit.load_piece("pl_belltower"), gain=0.6, gamma=1.05)
    butt = kit.snap(kit.load_piece("pl_buttress"), gain=0.6, gamma=1.05)
    cath = kit.snap(kit.load_piece("pl_towers2"), gain=0.55, gamma=1.05)
    spire = kit.load_piece("pl_spires").crop((50, 4, 136, 86))
    px = spire.load()
    for y in range(spire.height):
        for x in range(spire.width):
            if px[x, y][3] and kit._lum(px[x, y]) > 0.30:
                px[x, y] = (0, 0, 0, 0)
    spire = kit.snap(kit.load_piece_img(spire, keep_largest=True), gain=0.7)
    # pillars of the spine under each cluster (bone, two steps, dark), then the buildings on them
    base = 330
    # (the bell tower is the Cloister's own landmark on mid_near: it is not repeated far off)
    for x, piece, dy in ((20, spire, 50), (150, cath, 110), (470, butt, 60), (640, tower, 70), (800, spire, 40), (880, tower, 80)):
        w, h = piece.size
        top = base - h + dy
        cv.paste(piece, x, top)
    _mist(cv, 330, H, SEA, 7)
    return cv


def mid_near(stage: int = 0) -> Canvas:
    W, H = 1280, 496
    cv = Canvas(W, H)
    bell = kit.snap(kit.load_piece("pl_belltower"), gain=0.95)  # RICH: own hues (lit windows, the bronze bell, violet stone)
    tower = kit.snap(kit.load_piece("pl_towerface"), gain=0.9)
    butt = kit.snap(kit.load_piece("pl_buttress"), gain=0.9)
    cath = kit.snap(kit.load_piece("pl_towers2"), gain=0.8)
    # the bell tower two thirds along: on a square shaft that goes down into the cloud
    bw, bh = bell.size
    bx, by = 820, 40
    shaft_w = 120
    body = tower.crop((14, 70, tower.size[0] - 14, 200))  # the tower piece's own coursed body (buttress, string courses) as the shaft
    yy = by + bh - 14
    while yy < H:
        cv.paste(body, bx + bw // 2 - body.size[0] // 2, yy)
        yy += body.size[1]
    bell = _damage(bell, stage)
    cv.paste(bell, bx, by)
    # a second, broken tower west, and a flying buttress between them
    tw, th = tower.size
    tx, ty = 250, 150
    yy = ty + th - 14
    while yy < H:
        cv.paste(body, tx + tw // 2 - body.size[0] // 2, yy)
        yy += body.size[1]
    cv.paste(tower, tx, ty)
    cv.paste(butt, 560, 230)
    cw, ch = cath.size
    cv.paste(cath, 380, H - ch - 50)  # the academy's chapel between the broken tower and the bell tower, its feet in the mist
    _mist(cv, 410, H, SEA, 9)
    kit.calm_band(cv, H - 60 - 130, H - 60, dark=0.6, desat=0.7)  # the fighters' band on the deck: calm (rich above)
    kit.drop_small(cv)
    return cv


def main() -> None:
    d = OUT / "s0"
    for st in (1, 2):
        p = OUT / ("s%d/mid_near.png" % st)
        mid_near(st).save(p)
        kit.record(p, "tools/r18/cloister.py", ["pl_belltower (cracked / the bell fallen)", "pl_towerface", "pl_buttress"])
    for n, fn, used in (("mid_far", mid_far, ["pl_towerface", "pl_belltower", "pl_buttress", "pl_spires"]),
                        ("mid_near", mid_near, ["pl_belltower", "pl_towerface", "pl_buttress", "kit.ashlar"])):
        cv = fn()
        cv.save(d / (n + ".png"))
        kit.record(d / (n + ".png"), "tools/r18/cloister.py", used)
    eu = edge_under()
    eu.save(OUT / "pieces/edge_under.png")
    tower_wall_tile().save(OUT / "pieces/wall.png")
    balustrade_tile().save(OUT / "pieces/balustrade.png")
    deck_tile().save(OUT / "pieces/deck.png")
    # proof: sky crop + layers at the middle camera
    sky = Image.open(ROOT / "art/arenas/shared/s0/far.png").convert("RGBA").crop((232 + 96, 496 - 360, 232 + 96 + 640, 496))
    for n, cx in (("mid_far", 192), ("mid_near", 320)):
        im = Image.open(d / (n + ".png"))
        sky.alpha_composite(im.crop((cx, im.height - 360, cx + 640, im.height)))
    pr = ROOT / "proofs/r18/c"
    sky.save(pr / "cloister_stack_1x.png")
    print("wrote cloister layers")




def _damage(bell: Image.Image, stage: int) -> Image.Image:
    """The bell tower as the Cloister's health falls: s1 cracks run down its face; s2 the bell has fallen (the belfry dark) and the left
    pinnacle is broken off."""
    if stage == 0:
        return bell
    im = bell.copy()
    px = im.load()
    W, H = im.size
    rng = random.Random(41)
    for k in range(3 if stage == 1 else 5):  # cracks: ink zigzags down from the belfry
        x, y = rng.randint(30, W - 30), rng.randint(70, 110)
        for i in range(rng.randint(40, 90)):
            if 0 <= x < W and 0 <= y < H and px[x, y][3]:
                px[x, y] = c("ink")
            x += rng.choice((-1, 0, 0, 1))
            y += 1
    if stage >= 2:
        # the bell is gone: the belfry's arch (piece px x 66..94, y 150..190) shows the sky through it, inside its amber frame
        sky_col = px[70, 156]
        for y in range(150, 191):
            for x in range(66, 95):
                p = px[x, y]
                if p[3] and not (kit._hue_family(p) in ("warm", "red") and (x < 69 or x > 91 or y > 186)):
                    px[x, y] = sky_col
        for y in range(0, 40):  # the left pinnacle snapped
            for x in range(0, W // 3):
                if px[x, y][3]:
                    px[x, y] = (0, 0, 0, 0)
    return im


def edge_under() -> Canvas:
    """208 x 280: what holds the Edge (the deck's last 208 px over the void): one great rib of the dead god's spine curving out of the
    cliff plane (the piece's left edge, x 0) up under the tongue's tip, a second, thinner rib under it, stone corbels where bone meets
    deck. Pinned under the Edge's deck (the walkway never ends in empty sky)."""
    import math
    W, H = 208, 280
    cv = Canvas(W, H)
    bone = ["gate_03", "gate_05", "gate_06", "gate_07", "bone_tan"]
    kit.P.setdefault("gate_07", "#75646f")

    import numpy as np
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

    def rib(p0, p1, p2, t0, t1, seed):
        """Rasterised from a distance field: each pixel takes the nearest curve point; its signed offset picks lit / mid / shadow."""
        n = 200
        best = np.full((H, W), 1e9, np.float32)
        side = np.zeros((H, W), np.float32)
        thick = np.zeros((H, W), np.float32)
        along = np.zeros((H, W), np.int32)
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
            thick = np.where(m, t0 + (t1 - t0) * u, thick)
            along = np.where(m, i, along)
        half = thick / 2.0
        inside = np.sqrt(best) <= half
        v = (side / np.maximum(half, 1)) * 0.5 + 0.5  # 0 .. 1 across
        for y in range(H):
            for x in range(W):
                if not inside[y, x]:
                    continue
                if np.sqrt(best[y, x]) > half[y, x] - 1.0:
                    col = c("ink")
                elif along[y, x] % 26 == 0 and 4 < along[y, x] < n - 4:
                    col = c(bone[1])
                else:
                    sv = v[y, x]
                    col = c(bone[1]) if sv > 0.7 else (c(bone[2]) if sv > 0.3 else c(bone[3]))
                cv.put(x, y, col)
    rib((0, 278), (30, 110), (200, 4), 46, 22, 1)
    rib((0, 214), (60, 150), (146, 24), 24, 12, 2)
    # stone corbels under the deck where the ribs bear on it
    for x0 in (150, 186):
        for y in range(0, 16):
            w = 22 - (y // 4) * 4  # a stepped corbel: wide under the deck, narrowing in 4 px steps
            cv.rect(x0 - w // 2, y, w, 1, c("gate_05") if y % 4 == 0 else c("gate_03"))
            cv.put(x0 - w // 2, y, c("ink"))
            cv.put(x0 + w - w // 2 - 1, y, c("ink"))
    return cv


def tower_wall_tile() -> Canvas:
    """128 x 64, tiles both ways: the tower's outer face (the Hall's east wall seen from the Lip) in the walkway's own stone. Courses of
    16 px, blocks 24-48 px whose joints wrap at the tile's edge, each block's top row a step lighter (moonlight from above), a worn joint
    here and there. Desire crawls this face: the joints stay quiet so its silhouette reads."""
    W, H = 128, 64
    cv = Canvas(W, H)
    ramp = ["ink", "night", "dusk", "cloth_mid"]
    rng = random.Random(64)
    for row in range(H // 16):
        y0 = row * 16
        x = rng.randint(0, 40)
        joints = []
        while len(joints) == 0 or x < joints[0] + W:
            joints.append(x)
            x += rng.choice((24, 32, 40, 48))
        jset = {j % W for j in joints[:-1]}
        for y in range(y0, y0 + 16):
            for xx in range(W):
                if y == y0 + 15:
                    col = ramp[1]
                elif xx in jset:
                    col = ramp[1] if (y + xx) % 7 else ramp[2]
                elif y == y0:
                    col = ramp[3] if (xx * 7 + row) % 11 else ramp[2]
                else:
                    col = ramp[2]
                cv.put(xx, y, c(col))
    # a string course every tile height (64 px): a lit moulding over a shadow, so the tall face reads as a built tower, not a brick sheet
    for xx in range(W):
        cv.put(xx, 0, c("cloth_mid"))
        cv.put(xx, 1, c("dusk"))
        cv.put(xx, 2, c("ink"))
    return cv


def balustrade_tile() -> Canvas:
    """36 x 22 (tiles along the deck): the walkway's balustrade behind the fighters, a step DARKER than his coat so he reads against it
    (the coverage contrast check): a lit rail edge on top, a dark rail, six turned balusters with a lit left side, a plinth."""
    W, H = 36, 22
    cv = Canvas(W, H)
    cv.rect(0, 0, W, 1, c("dream_03"))
    cv.rect(0, 1, W, 3, c("yard_01"))
    cv.rect(0, 4, W, 1, c("ink"))
    for bx in range(3, W, 6):
        for y in range(5, H - 3):
            t = (y - 5) / (H - 8)
            w = 1 if 0.2 < t < 0.4 else (3 if 0.55 < t < 0.85 else 2)
            for dx in range(w):
                cv.put(bx + dx - w // 2, y, c("dream_02") if dx == 0 else c("gate_02"))
    cv.rect(0, H - 3, W, 1, c("dream_02"))
    cv.rect(0, H - 2, W, 2, c("yard_01"))
    return cv

def deck_tile() -> Canvas:
    """58 x 72 (4 to a 232 px stretch, so no arch is cut at a section's edge): the walkway, richer (GG 05: "flat generic walkway bricks"):
    a worn slab with a moonlit lip and moss in the joints, a carved frieze of quatrefoils, one arch of the arcade with moulded voussoirs and
    a keystone, half a pier with a capital at each side, the dark of the void under the arch."""
    import math
    W, H = 58, 72
    cv = Canvas(W, H)
    st = ["ink", "gate_02", "gate_03", "gate_04", "gate_05", "gate_06", "gate_07"]
    for x in range(W):  # the slab
        cv.put(x, 0, c("dream_05"))
        cv.put(x, 1, c("gate_06"))
        for y in range(2, 8):
            cv.put(x, y, c("gate_05") if (x * 3 + y) % 7 else c("gate_04"))
        cv.put(x, 8, c("gate_02"))
    for jx in (0, 29):  # joints, mossed
        for y in range(1, 8):
            cv.put(jx, y, c("gate_02"))
        cv.put(jx + 1, 2, c("#21434d"))
        cv.put(jx + 1, 3, c("#193340"))
    for x in range(W):  # the frieze
        for y in range(9, 19):
            cv.put(x, y, c("gate_04"))
        cv.put(x, 9, c("gate_06"))
        cv.put(x, 18, c("gate_02"))
    for qx in (14, 43):  # quatrefoils
        for y in range(10, 18):
            for x in range(qx - 5, qx + 6):
                d = [math.hypot(x - (qx + ox), y - (14 + oy)) for ox, oy in ((-2, 0), (2, 0), (0, -2), (0, 2))]
                if min(d) < 2.2:
                    cv.put(x, y, c("gate_02") if y > 13 else c("gate_03"))
    # the arch: a pointed opening between two half piers
    for y in range(19, H):
        for x in range(W):
            cv.put(x, y, c("gate_04"))
    cx = W / 2
    for y in range(24, H):
        t = (y - 24) / (H - 24)
        half = 18 * min(1.0, math.sqrt(max(0.0, t * 2.2)))
        for x in range(W):
            dx = abs(x + 0.5 - cx)
            if dx < half - 3:
                cv.put(x, y, c("ink"))
            elif dx < half - 1:
                cv.put(x, y, c("gate_06") if x < cx else c("gate_03"))  # the moulded reveal: lit west, shadowed east
            elif dx < half:
                cv.put(x, y, c("gate_02"))
    for y in range(20, 26):  # the keystone
        for x in range(int(cx) - 3, int(cx) + 3):
            cv.put(x, y, c("gate_06") if y == 20 else c("gate_05"))
    for px in (0, W - 1):  # half piers with a capital
        for y in range(30, H):
            cv.put(px, y, c("gate_02"))
    for x in list(range(0, 5)) + list(range(W - 5, W)):
        cv.put(x, 38, c("gate_06"))
        cv.put(x, 39, c("gate_03"))
    return cv

if __name__ == "__main__":
    main()



