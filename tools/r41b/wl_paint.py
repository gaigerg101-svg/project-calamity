"""Run 41 B: the Wasteland's PLAY BAND art, painted from the layout's own polygons (the collision and the picture are one shape: WORLD_RULES R1/R4). One 640 x 520 picture per chunk
(world y 0..520) in art/arenas/wasteland/r41/play_NN.png, painted from one world-wide image so chunks agree at their seams.
The earth: warm ash on top (the lit lip, a dust layer), strata that bend (rust, violet-grey, dust: never one texture), mottled by value noise with Bayer steps, darker with depth, the sun
from the LEFT (left faces lit, right faces in shadow), stones, cracks, a dark outline in the air where an edge meets the sky. Then the timber (planks on posts), the kit props (the PixelLab
pieces of Run 31, recoloured to the scene), the vents' grates with their amber leak. Zero-mixel: whole pixels, alpha 0/255, palette colours only (the gate dust ramp + rust).
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from wl_lib import world_polys, CH  # noqa: E402

BASE = 520


def hx(s: str) -> np.ndarray:
    return np.array([int(s[1:3], 16), int(s[3:5], 16), int(s[5:7], 16)], dtype=np.uint8)


# the earth ramp, dark -> light (palette gate + the leather/umbra rust)
E = [hx(c) for c in ("#13121c", "#1d1b29", "#292636", "#3b221f", "#4b4357", "#5f5465", "#6b4230", "#75646f", "#8d7578", "#9c6a42", "#a58983")]
WARM = np.array([hx(c) for c in ("#1d1b29", "#241f22", "#2a241c", "#3a3026", "#4a3c30", "#5c4d3c")], np.uint8)  # warm umber earth (the lead: warm ash and rust against a COLD sky, not cold ground)
COOL = np.array([hx(c) for c in ("#1d1b29", "#292636", "#383345", "#4b4357", "#4b4357", "#5f5465")], np.uint8)  # a rare dark violet-grey stone
SEAM = hx("#4a2c24")  # rust only in thin seams, two steps darker than the old rust
STAIN = hx("#3a2620")
OUT = hx("#13121c")
OUTLINE = hx("#1d1b29")
LIP = hx("#a58983")
LIP_HI = hx("#bd9d8a")
ASH = hx("#8d7578")
TIM = [hx(c) for c in ("#2a241c", "#4a3c30", "#6b5a44", "#8a7a58")]  # timber (Run 31's kit tones)
RUST = [hx("#3b221f"), hx("#6b4230"), hx("#8a4410"), hx("#bf5700")]
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
# strata sets: each is a (base ramp index) the band sits on; warm bands sit on rust, cool on violet-grey, dust on the ash greys
BANDS = [5, 4, 6, 5, 7, 4, 6, 3]


def hn(a: np.ndarray, b: np.ndarray, seed: int) -> np.ndarray:
    """A deterministic hash noise 0..1 of two integer arrays."""
    v = (a.astype(np.int64) * 374761393 + b.astype(np.int64) * 668265263 + seed * 2246822519) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    v = v ^ (v >> 16)
    return (v & 0xFFFF).astype(np.float32) / 65535.0


def vnoise(xs: np.ndarray, ys: np.ndarray, cx: int, cy: int, seed: int) -> np.ndarray:
    return hn(xs // cx, ys // cy, seed)


def rasterize(polys, w: int, h: int) -> np.ndarray:
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for p in polys:
        d.polygon([(x, y) for x, y in p], fill=255)
    return np.array(im) > 0


def run_lengths(solid: np.ndarray):
    """d_top (rows since air above), d_left / d_right (columns since air to the left / right), all 0 on air."""
    h, w = solid.shape
    dt = np.zeros((h, w), np.int16)
    for y in range(1, h):
        dt[y] = np.where(solid[y], dt[y - 1] + 1, 0)
    dt[0] = solid[0].astype(np.int16)
    dl = np.zeros((h, w), np.int16)
    for x in range(1, w):
        dl[:, x] = np.where(solid[:, x], dl[:, x - 1] + 1, 0)
    dl[:, 0] = solid[:, 0].astype(np.int16)
    dr = np.zeros((h, w), np.int16)
    for x in range(w - 2, -1, -1):
        dr[:, x] = np.where(solid[:, x], dr[:, x + 1] + 1, 0)
    dr[:, w - 1] = solid[:, w - 1].astype(np.int16)
    return dt, dl, dr


def snoise(xs: np.ndarray, ys: np.ndarray, cx: int, cy: int, seed: int) -> np.ndarray:
    """Smooth value noise 0..1 (a smoothstep blend of a hash grid), deterministic by world position."""
    fx = xs.astype(np.float32) / cx
    fy = ys.astype(np.float32) / cy
    ix, iy = np.floor(fx).astype(np.int64), np.floor(fy).astype(np.int64)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    v00, v10, v01, v11 = hn(ix, iy, seed), hn(ix + 1, iy, seed), hn(ix, iy + 1, seed), hn(ix + 1, iy + 1, seed)
    return (v00 * (1 - tx) + v10 * tx) * (1 - ty) + (v01 * (1 - tx) + v11 * tx) * ty


# --------------------------------------------------------------------------------------------------------------------------------------------------------
# Run 41 B, material pass 2 (the lead's 1x note on head 1: "pale lavender icing ... a layer cake"): the earth is DARK (darker than the mid band behind it), a thin broken ash cap on top,
# then umber earth built of chunky, jittered, tilted blocks (masonry-like fractured rock) with rust only in thin seams, darker toward the base; stones, clods and rubble at the feet of the
# walls; shoring (posts and boards) behind the pits.
ROWS_T = [11, 16, 9, 22, 13, 18, 10, 25, 14, 12, 19, 8, 15, 21]  # block row thicknesses, repeated down the strata
ROWS_P = int(sum(ROWS_T))
ROWS_CUM = np.cumsum(ROWS_T)
ROWS_START = np.concatenate(([0], ROWS_CUM[:-1]))
ROW_TONE = [3, 2, 4, 3, 2, 3, 4, 2, 3, 4, 2, 3, 3, 4]  # dark umber / violet-grey / umber ramp indexes


def block_rows(xs: np.ndarray, ys: np.ndarray):
    """Row id, y in the row, row thickness for a tilted, faulted, jittered stack of rows; then block id and x in the block."""
    fault = np.floor(xs / 337.0 + (hn(xs // 337, xs * 0 + 1, 3) - 0.5) * 0.6).astype(np.int64)
    shift = hn(fault, fault * 0 + 5, 9) * 16.0
    yr0 = ys.astype(np.float32) + 0.10 * xs + shift + 3.0 * np.sin(xs / 41.0)
    k0 = np.searchsorted(ROWS_CUM, np.mod(yr0, ROWS_P), side="right")
    rid0 = np.floor(yr0 / ROWS_P).astype(np.int64) * len(ROWS_T) + k0
    jit = (hn(xs // 20, rid0, 11) - 0.5) * 3.6
    yr = yr0 + jit
    ym = np.mod(yr, ROWS_P)
    k = np.searchsorted(ROWS_CUM, ym, side="right")
    k = np.minimum(k, len(ROWS_T) - 1)
    rid = np.floor(yr / ROWS_P).astype(np.int64) * len(ROWS_T) + k
    ry = ym - ROWS_START[k]
    rth = np.array(ROWS_T, np.float32)[k]
    bw = 16.0 + hn(rid, rid * 0 + 7, 5) * 32.0
    off = hn(rid, rid * 0 + 2, 4) * 61.0
    xb = xs.astype(np.float32) + off
    bid = np.floor(xb / bw).astype(np.int64)
    rx = xb - bid * bw
    return rid, k, ry, rth, bid, rx, bw


def voronoi(xs: np.ndarray, ys: np.ndarray, cw: float, ch: float, seed: int, tilt: float = 0.10):
    """Irregular fractured-rock cells: the nearest of a jittered grid's feature points (cells cw x ch, stretched wider than tall, tilted); returns the cell id (unique per scale)."""
    xr = xs.astype(np.float32)
    yr = ys.astype(np.float32) + tilt * xr
    gx = np.floor(xr / cw).astype(np.int64)
    gy = np.floor(yr / ch).astype(np.int64)
    best = np.full(xs.shape, 1e18, np.float32)
    bid = np.zeros(xs.shape, np.int64)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx = gx + dx
            cy = gy + dy
            px = (cx + 0.15 + hn(cx, cy, seed) * 0.7) * cw
            py = (cy + 0.15 + hn(cx, cy, seed + 1) * 0.7) * ch
            d = (xr - px) ** 2 + ((yr - py) * 1.45) ** 2
            m = d < best
            best = np.where(m, d, best)
            bid = np.where(m, cx * 100003 + cy * 7919 + seed, bid)
    return bid


def paint_earth(solid: np.ndarray) -> np.ndarray:
    h, w = solid.shape
    rgba = np.zeros((h, w, 4), np.uint8)
    ys, xs = np.mgrid[0:h, 0:w]
    dt, dl, dr = run_lengths(solid)
    # natural fractured ground (the lead's note on head 2: even rectangles read as a brick wall): cells of two sizes (big slabs and small rubble) mixed by a slow noise, irregular polygons, tilted, no rows;
    # block tone from a strata band by depth + a per-cell step; lit top-left / dark bottom-right where a neighbour cell differs; rounded corners (a corner pixel takes the joint tone); rust in thin joints
    big = voronoi(xs, ys, 44.0, 22.0, 3)
    small = voronoi(xs, ys, 17.0, 10.0, 8)
    mix = snoise(xs, ys, 150, 90, 12) > 0.52
    cid = np.where(mix, big, small)
    band = np.floor((ys.astype(np.float32) + 0.10 * xs + 5.0 * np.sin(xs / 53.0)) / 21.0).astype(np.int64)
    base = np.array(ROW_TONE, np.float32)[np.mod(band, len(ROW_TONE))]
    tone = base + (hn(cid, cid * 0 + 13, 13) - 0.5) * 2.0
    up = np.roll(cid, 1, axis=0) != cid
    dn = np.roll(cid, -1, axis=0) != cid
    lf = np.roll(cid, 1, axis=1) != cid
    rt = np.roll(cid, -1, axis=1) != cid
    up[0] = False
    dn[-1] = False
    lf[:, 0] = False
    rt[:, -1] = False
    edge = up | dn | lf | rt
    corner = (up & lf) | (dn & rt) | (up & rt) | (dn & lf)
    tone = tone + np.where(up, 1.3, 0.0) + np.where(lf & ~up, 0.8, 0.0) - np.where(dn, 1.4, 0.0) - np.where(rt & ~dn, 1.0, 0.0) - np.where(corner, 0.7, 0.0)
    deep = np.clip(dt.astype(np.float32) / 150.0, 0.0, 1.0) * 1.6 + np.clip((ys - 300) / 200.0, 0.0, 1.0) * 1.1
    tone = tone - deep
    tone = tone + np.where(dl <= 3, (4 - dl) * 0.55, 0.0) - np.where(dr <= 3, (4 - dr) * 0.6, 0.0)
    sp = hn(xs, ys, 17)
    tone = tone + np.where(sp > 0.994, 1.4, 0.0) - np.where(sp < 0.006, 1.2, 0.0)
    bay = BAY[ys % 4, xs % 4]
    idx = np.clip(np.floor(tone + bay * 0.999), 0, 5).astype(np.int32)  # the body never goes above violet-grey: rust is only in the seams, ash only in the cap
    # one value ramp of violet-greys (no brown/violet speckle); about 1 cell in 6 is a warm umber stone instead (a flat tone, one step either side, never dithered with the violet)
    cool = hn(cid, cid * 0 + 31, 9) > 0.965
    col = np.where(cool[..., None], COOL[np.minimum(idx, 3)], WARM[idx])
    rusty = (hn(cid, cid * 0 + 21, 6) > 0.86) & up & (dt > 6)
    col[rusty] = SEAM
    stain = (hn(cid, cid * 0 + 22, 7) > 0.86) & ~up & ~dn & (np.roll(rusty, 1, axis=0)) & (dt > 6)
    col[stain] = STAIN
    # the broken ash cap: 3-5 px of grey-brown ash on every top surface, ragged below, a lit first row
    cap_t = 3 + (hn(xs // 4, xs * 0 + 11, 9) * 2.6).astype(np.int32)
    cap = (dt >= 1) & (dt <= cap_t) & solid
    cidx = np.where(dt <= 1, 8, 7) + (hn(xs, ys, 29) > 0.9).astype(np.int32)
    col[cap] = np.array(E, np.uint8)[np.clip(cidx, 0, 10)][cap]
    lip = (dt == 1) & solid
    col[lip & (hn(xs, xs * 0 + 3, 13) > 0.94)] = LIP_HI
    # under the cap: a soil run of dark umber with pebbles
    soil = (dt > cap_t) & (dt <= cap_t + 9) & solid & (dl > 3) & (dr > 3)
    sidx = 2 + (hn(xs // 2, ys // 2, 31) > 0.78).astype(np.int32) * 2 + (hn(xs, ys, 33) > 0.97).astype(np.int32)
    col[soil] = WARM[np.minimum(sidx, 5)][soil]
    # the lit left rim (1 px) and the shadowed right edge
    leftrim = (dl == 1) & solid & (dt > 4)
    col[leftrim] = WARM[5]
    rightedge = (dr == 1) & solid & (dt > 1)
    col[rightedge] = E[0]
    rng = np.random.RandomState(41)
    area = int(solid.sum())
    # stones dug in the face (lit top-left, shadowed bottom-right), a few per 100 px, and short cracks
    for _ in range(area // 1700):
        cx, cy = int(rng.randint(8, w - 8)), int(rng.randint(8, h - 8))
        if not solid[cy, cx] or dt[cy, cx] < 8 or dl[cy, cx] < 5 or dr[cy, cx] < 5:
            continue
        rx_, ry_ = int(rng.randint(2, 6)), int(rng.randint(2, 4))
        for yy in range(cy - ry_, cy + ry_ + 1):
            for xx in range(cx - rx_, cx + rx_ + 1):
                if not (0 <= yy < h and 0 <= xx < w) or not solid[yy, xx]:
                    continue
                e = ((xx - cx) / rx_) ** 2 + ((yy - cy) / ry_) ** 2
                if e > 1.0:
                    continue
                q = (xx - cx) + (yy - cy)
                kk = 5 if q < -rx_ * 0.5 else (1 if q > rx_ * 0.5 else 3)
                if e > 0.8:
                    kk = 0
                col[yy, xx] = WARM[kk]
    for _ in range(area // 4200):
        cx, cy = int(rng.randint(8, w - 8)), int(rng.randint(14, h - 24))
        if not solid[cy, cx] or dt[cy, cx] < 8:
            continue
        x = cx
        for kk in range(int(rng.randint(8, 22))):
            yy = cy + kk
            if yy >= h or not solid[yy, x]:
                break
            col[yy, x] = E[0]
            if rng.rand() > 0.55:
                x = min(max(x + int(rng.randint(-1, 2)), 0), w - 1)
    rgba[..., :3] = col
    rgba[..., 3] = np.where(solid, 255, 0)
    paint_surface(rgba, solid, dt, rng)
    # the outline in the air: one dark pixel above, left and right of an exposed edge (the edge reads against the dusk sky)
    air = rgba[..., 3] == 0
    solid2 = ~air
    up = np.zeros_like(solid2)
    up[:-1] = solid2[1:] & air[:-1]
    lf = np.zeros_like(solid2)
    lf[:, :-1] = solid2[:, 1:] & air[:, :-1]
    rt = np.zeros_like(solid2)
    rt[:, 1:] = solid2[:, :-1] & air[:, 1:]
    ol = up | lf | rt
    rgba[ol, :3] = OUTLINE
    rgba[ol, 3] = 255
    return rgba


def put(img: np.ndarray, x: int, y: int, c) -> None:
    if 0 <= y < img.shape[0] and 0 <= x < img.shape[1]:
        img[y, x, :3] = c
        img[y, x, 3] = 255


def paint_surface(img: np.ndarray, solid: np.ndarray, dt: np.ndarray, rng) -> None:
    """Clods, stones and rubble ON the walk line (they rise 1-4 px above the collider's edge: the broken lip), heavier at the foot of a wall or a pit's edge, a few timber ends and a rusted scrap."""
    h, w = solid.shape
    top = np.full(w, h, np.int32)
    has = solid.any(axis=0)
    top[has] = solid.argmax(axis=0)[has]
    near = np.zeros(w, bool)
    for dx in range(-26, 27):
        sh = np.roll(top, dx)
        near |= (top - sh) >= 22  # a taller column within 26 px: a wall's foot
    x = 2
    while x < w - 6:
        t = int(top[x])
        if t >= h - 2:
            x += 1
            continue
        r = hn(np.array([x]), np.array([7]), 41)[0]
        dens = 0.16 if near[x] else 0.045
        if r < dens:
            sz = 1 + int(hn(np.array([x]), np.array([9]), 43)[0] * (4 if near[x] else 3))
            wd = sz + 1 + int(hn(np.array([x]), np.array([11]), 47)[0] * 3)
            for yy in range(sz):
                for xx in range(wd):
                    cx = x + xx - ((wd - 1) // 2)
                    ry_ = t - 1 - yy
                    # an ellipse-ish stone: trim the corners
                    if (xx == 0 or xx == wd - 1) and (yy == 0 or yy == sz - 1) and sz > 1:
                        continue
                    k = 5 if (yy == sz - 1 and xx < wd - 1) else (4 if xx == 0 else (1 if yy == 0 or xx == wd - 1 else 3))
                    if 0 <= cx < w and 0 <= ry_ < h and not solid[ry_, cx]:
                        put(img, cx, ry_, WARM[k])
            x += wd + 1
            continue
        if r > 0.994 and t > 10:  # a timber end standing out of the ground (a snapped post): 3 px wide, 6-12 px tall, leaning one px
            hh = 6 + int(hn(np.array([x]), np.array([13]), 49)[0] * 7)
            for yy in range(hh):
                for xx in range(3):
                    if not solid[t - 1 - yy, x + xx] if 0 <= t - 1 - yy < h and x + xx < w else False:
                        put(img, x + xx + (1 if yy > hh // 2 else 0), t - 1 - yy, TIM[2] if xx == 0 else (TIM[0] if xx == 2 else TIM[1]))
            x += 6
            continue
        x += 1


SHORE_H = 84


def trench_back(img: np.ndarray, solid: np.ndarray, x0: int, x1: int, y_top: int, floor_of, shore_h: int = 84) -> None:
    """The shoring behind a pit: art only (no collider): dark earth in shadow, timber posts every 64 px with two plank courses, a sandbag course along its lip, where the air is. y_top = the lip's height."""
    h, w = solid.shape
    xa, xb = max(0, x0), min(w, x1)
    ys_g, xs_g = np.mgrid[y_top - 8:h, xa:xb]
    rid, kk_, ry_, rth_, bid, rx_, bw_ = block_rows(xs_g, ys_g)
    tone = np.array(ROW_TONE, np.float32)[kk_] - 2.0 + (hn(bid, rid, 13) - 0.5) * 1.2 + np.where(ry_ < 1.0, 0.8, 0.0) - np.where(ry_ >= rth_ - 1.0, 0.9, 0.0)
    for xx in range(xa, xb):
        fy = floor_of(xx)
        if fy <= y_top + 40:
            continue  # not over a pit floor (the island beside it)
        lipy = max(y_top, fy - shore_h) + int(hn(np.array([xx // 6]), np.array([3]), 51)[0] * 4)  # the shoring is a low dug-out wall at the pit's foot: the backdrop stays open above it
        for yy in range(lipy, fy):
            if solid[yy, xx] or img[yy, xx, 3] != 0:
                continue
            d = yy - lipy
            t = float(tone[yy - (y_top - 8), xx - xa]) - min(1.0, d / 120.0)
            bay = float(BAY[yy % 4, xx % 4])
            put(img, xx, yy, E[int(max(0, min(4, np.floor(t + bay * 0.999))))])
    for post in range(x0 - (x0 % 64) + 64, x1, 64):
        for xx in range(post, post + 5):
            fyp = floor_of(min(max(xx, 0), w - 1))
            if fyp <= y_top + 40:
                continue
            for yy in range(max(y_top, fyp - shore_h) - 4, fyp):
                if 0 <= yy < h and 0 <= xx < w and not solid[yy, xx]:
                    put(img, xx, yy, TIM[2] if xx == post else (TIM[0] if xx == post + 4 else TIM[1]))
    for off in (24, 52):
        for xx in range(max(0, x0), min(w, x1)):
            fy = floor_of(xx)
            yy0 = fy - shore_h + off - 18
            if fy > y_top + 40 and yy0 < fy - 4 and not solid[yy0, xx]:
                for dyy in range(4):
                    if not solid[yy0 + dyy, xx]:
                        put(img, xx, yy0 + dyy, TIM[1] if dyy in (1, 2) else (TIM[3] if dyy == 0 else TIM[0]))
    for xx in range(max(0, x0), min(w, x1)):  # the sandbag course along the shoring's top
        fy = floor_of(xx)
        topy = max(y_top, fy - shore_h)
        for yy in range(topy - 7, topy):
            if 0 <= yy < h and not solid[yy, xx] and fy > topy + 20:
                u = (xx + (yy // 4) * 6) % 12
                put(img, xx, yy, TIM[3] if (yy == topy - 7 or u == 1) else (TIM[0] if u == 0 else TIM[2]))


def paint_picket_wire(img: np.ndarray, solid: np.ndarray, x: int, n: int, spacing: int = 38) -> None:
    """A picket line: n leaning posts (26-34 px, a dark outline, a lit left edge) and two strands of wire sagging between them (solid 1 px, never dotted), a tuft at one foot."""
    posts = []
    for i in range(n):
        px = x + i * spacing
        sy = surface_y(solid, px)
        ph = 26 + int(hn(np.array([px]), np.array([5]), 61)[0] * 8)
        lean = int(hn(np.array([px]), np.array([6]), 63)[0] * 5) - 2
        posts.append((px, sy, ph, lean))
        for k in range(ph):
            cx = px + (lean * k) // ph
            put(img, cx - 1, sy - 1 - k, OUT)
            put(img, cx + 2, sy - 1 - k, OUT)
            put(img, cx, sy - 1 - k, TIM[2])
            put(img, cx + 1, sy - 1 - k, TIM[1])
        put(img, px + lean - 1, sy - 1 - ph, OUT)
        put(img, px + lean, sy - 1 - ph, OUT)
        put(img, px + lean + 1, sy - 1 - ph, OUT)
    for (a, b) in zip(posts, posts[1:]):
        for hh in (0.78, 0.45):
            ax, ay = a[0] + (a[3] * hh), a[1] - a[2] * hh
            bx, by = b[0] + (b[3] * hh), b[1] - b[2] * hh
            span = max(1, int(bx - ax))
            for k in range(span + 1):
                t = k / span
                sag = 4.0 * t * (1 - t) * 4.0
                put(img, int(ax + (bx - ax) * t), int(ay + (by - ay) * t + sag), RUST[0] if k % 7 else E[4])


def paint_pipe(img: np.ndarray, solid: np.ndarray, root: str, cx: int, top: int) -> None:
    """The pipeline on its trestle (the kit's 203 x 97 piece: the pipe's top row is the one-way platform at `top`), the trestle's legs carried down to the ground below with an X brace and a crossbar."""
    im = load_prop(root, "pipe")
    if im is None:
        return
    x0 = cx - im.width // 2
    y0 = top - 5
    la, lb = x0 + 30, x0 + im.width - 40
    leg_top = y0 + im.height - 6
    for lx in (la, lb):
        gy = ground_below(solid, min(lx + 4, solid.shape[1] - 1), leg_top, 360)
        bot = gy if gy is not None else leg_top + 60
        for yy in range(leg_top, bot):
            for xx in range(lx - 1, lx + 9):
                put(img, xx, yy, TIM[0] if xx in (lx - 1, lx + 8) else (TIM[2] if xx < lx + 2 else TIM[1]))
    gy0 = ground_below(solid, min(la + 4, solid.shape[1] - 1), leg_top, 360)
    if gy0 is not None and gy0 - leg_top > 30:
        for (ya, yb) in ((leg_top + 4, gy0 - 4), (gy0 - 4, leg_top + 4)):
            for xx in range(la + 8, lb):
                t = (xx - la - 8) / max(1, lb - la - 8)
                yc = int(round(ya + (yb - ya) * t))
                for k in range(4):
                    put(img, xx, yc + k, TIM[0] if k in (0, 3) else TIM[1])
        for yy in range(leg_top + 26, leg_top + 30):
            for xx in range(la + 8, lb):
                put(img, xx, yy, TIM[0] if yy in (leg_top + 26, leg_top + 29) else TIM[2])
    blit(img, im, x0, y0)


def paint_gantry(img: np.ndarray, xl: int, yl: int, xr: int, yr: int, beam_y: int, rings) -> None:
    """The timber gantry over a chasm that carries a hook ring (WORLD_RULES R3/R10: nothing hangs from nothing): a post at each end (7 px, lit left) from its footing up past the beam, a 7 px beam between them
    with plank seams and a lit top, a diagonal brace at each post, an iron chain (2 px, solid) from the beam to the ring."""
    for (px, py) in ((xl, yl), (xr, yr)):
        for yy in range(beam_y - 6, py):
            for xx in range(px, px + 8):
                put(img, xx, yy, TIM[0] if xx in (px, px + 7) else (TIM[2] if xx < px + 3 else TIM[1]))
        for k in range(3):
            put(img, px - 1, beam_y - 6 + k, OUT)
    for xx in range(xl, xr + 8):
        for yy in range(beam_y - 3, beam_y + 4):
            k = TIM[3] if yy == beam_y - 3 else (TIM[0] if yy == beam_y + 3 else TIM[2] if yy < beam_y else TIM[1])
            put(img, xx, yy, k)
        if (xx - xl) % 26 == 0:
            put(img, xx, beam_y - 2, TIM[0])
            put(img, xx, beam_y - 1, TIM[0])
    for dirn, px in ((1, xl + 8), (-1, xr)):
        for k in range(36):
            put(img, px + dirn * k, beam_y + 4 + k, TIM[1])
            put(img, px + dirn * k + dirn, beam_y + 4 + k, TIM[0])
            put(img, px + dirn * k - dirn, beam_y + 4 + k, TIM[2])
    for (ring_x, ring_y) in rings:
        for yy in range(beam_y + 4, ring_y - 6):
            put(img, ring_x - 1, yy, OUT)
            put(img, ring_x, yy, E[5] if (yy % 4) < 2 else E[3])
            put(img, ring_x + 1, yy, OUT)


def paint_barrel(img: np.ndarray, solid: np.ndarray, x: int) -> None:
    """A rusted drum on the walk line: 13 x 17, two bands, a lit left side, dented lid."""
    sy = surface_y(solid, x)
    for yy in range(17):
        for xx in range(13):
            cx, cy = x - 6 + xx, sy - 17 + yy
            edge = xx in (0, 12) or yy in (0, 16)
            k = 1 if edge else (6 if xx < 3 else (2 if xx > 9 else 3))
            if yy in (4, 12) and not edge:
                k = 5
            if yy == 1 and not edge:
                k = 8
            put(img, cx, cy, E[k])
    put(img, x - 2, sy - 8, RUST[2])
    put(img, x - 1, sy - 8, RUST[1])


def paint_hedgehog(img: np.ndarray, solid: np.ndarray, x: int) -> None:
    """A tank trap: three iron bars crossing (a hedgehog), 26 px, lit left edges."""
    sy = surface_y(solid, x)
    for (dx, dy) in ((1, 1), (-1, 1), (0, 1)):
        for k in range(26):
            cx = x + dx * (k // 2) * (1 if dx else 0)
            cy = sy - 1 - (k if dx == 0 else (k * 1))
            if dx == 0:
                cx = x
            for w_ in range(3):
                put(img, cx + w_ - 1, cy, OUT if w_ != 1 else TIM[0])
            put(img, cx, cy, E[5])
    for k in range(5):
        put(img, x + k - 2, sy - 1, E[1])


def draw_rect(img: np.ndarray, x0: int, y0: int, x1: int, y1: int, c) -> None:
    h, w = img.shape[:2]
    x0, y0, x1, y1 = max(0, x0), max(0, y0), min(w, x1), min(h, y1)
    if x1 > x0 and y1 > y0:
        img[y0:y1, x0:x1, :3] = c
        img[y0:y1, x0:x1, 3] = 255


def ground_below(solid: np.ndarray, x: int, y: int, limit: int = 200) -> int | None:
    for yy in range(max(0, y), min(solid.shape[0], y + limit)):
        if solid[yy, x]:
            return yy
    return None


def paint_planks(img: np.ndarray, solid: np.ndarray, plats) -> None:
    """A plank deck = a 10 px thick timber deck (boards, seams, a lit top row, a dark under-beam), carried on trestle posts (7 px, a lit left side, a dark right side) at both ends and every <= 64 px, down to the
    ground below it (<= 420), with a cross beam every ~60 px and an X brace in each bay when the drop is tall (WORLD_RULES R3/R10: nothing hangs from nothing; the lead: no hairline poles)."""
    for (x, y, wd) in plats:
        x, y, wd = int(x), int(y), int(wd)
        n_bays = max(1, int(round(wd / 62.0)))
        post_xs = [x + 4 + int(round(i * (wd - 15) / n_bays)) for i in range(n_bays + 1)]
        bots = []
        for px in post_xs:
            gy = ground_below(solid, min(px + 3, solid.shape[1] - 1), y + 10, 420)
            bots.append(gy if gy is not None else y + 44)
        for px, bot in zip(post_xs, bots):
            for yy in range(y + 10, bot):
                for xx in range(px, px + 7):
                    put(img, xx, yy, TIM[0] if xx in (px, px + 6) else (TIM[2] if xx < px + 3 else TIM[1]))
            for xx in range(px - 3, px + 10):  # a foot: a flat stone/slab under the post
                put(img, xx, bot - 1, TIM[0])
                put(img, xx, bot - 2, E[4] if xx < px + 5 else E[2])
        # cross beams and X braces in each bay when the posts are long
        for (pa, pb, ba, bb) in zip(post_xs, post_xs[1:], bots, bots[1:]):
            drop = min(ba, bb) - (y + 10)
            if drop >= 34:
                for yy0 in range(y + 28, min(ba, bb) - 14, 58):
                    for xx in range(pa + 7, pb):
                        put(img, xx, yy0, TIM[0])
                        put(img, xx, yy0 + 1, TIM[2])
                        put(img, xx, yy0 + 2, TIM[1])
                        put(img, xx, yy0 + 3, TIM[0])
                top0, bot0 = y + 14, min(ba, bb) - 6
                if bot0 - top0 > 30:
                    for (ya, yb) in ((top0, bot0), (bot0, top0)):
                        for xx in range(pa + 7, pb):
                            t = (xx - pa - 7) / max(1, pb - pa - 7)
                            yc = int(round(ya + (yb - ya) * t))
                            for k in range(3):
                                put(img, xx, yc + k, TIM[1] if k == 1 else TIM[0])
        # the deck
        for yy in range(y, y + 10):
            kk = TIM[3] if yy == y else (TIM[0] if yy in (y + 9, y + 5) else (TIM[2] if yy < y + 5 else TIM[1]))
            draw_rect(img, x, yy, x + wd, yy + 1, kk)
        for sx in range(x + 20, x + wd - 6, 20):  # the board seams on the face
            draw_rect(img, sx, y + 1, sx + 1, y + 5, TIM[0])
        for sx in range(x + 30, x + wd - 6, 26):
            draw_rect(img, sx, y + 6, sx + 1, y + 9, TIM[0])
        draw_rect(img, x - 1, y - 1, x + wd + 1, y, OUTLINE)
        for bx in (x + 3, x + wd - 5):  # a bolt at each end
            draw_rect(img, bx, y + 2, bx + 2, y + 4, E[8])


KIT = os.path.join("art", "arenas", "wasteland", "props")


def load_prop(root: str, kind: str):
    p = os.path.join(root, KIT, kind + ".png")
    if not os.path.exists(p):
        return None
    im = Image.open(p).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                gr = (lum * 1.06, lum * 0.98, lum * 0.94)
                k = 0.8 if kind.startswith(("wire", "soldier")) else (0.6 if kind.startswith(("sandbags", "lantern")) else 0.4)
                px[x, y] = (min(255, int(r + (gr[0] - r) * k)), min(255, int(g + (gr[1] - g) * k)), min(255, int(b + (gr[2] - b) * k)), 255)
    return im


def surface_y(solid: np.ndarray, x: int, y_from: int = 0) -> int:
    col = solid[y_from:, min(max(x, 0), solid.shape[1] - 1)]
    nz = np.nonzero(col)[0]
    return int(y_from + nz[0]) if len(nz) else BASE


def blit(img: np.ndarray, im: Image.Image, x: int, y: int) -> None:
    a = np.array(im)
    h, w = a.shape[:2]
    for yy in range(h):
        gy = y + yy
        if not (0 <= gy < img.shape[0]):
            continue
        for xx in range(w):
            gx = x + xx
            if 0 <= gx < img.shape[1] and a[yy, xx, 3] > 0:
                img[gy, gx] = (a[yy, xx, 0], a[yy, xx, 1], a[yy, xx, 2], 255)


def paint_props(img: np.ndarray, solid: np.ndarray, root: str, props, items) -> None:
    for pr in props:
        kind = pr["kind"]
        x = int(pr["x"])
        sy = surface_y(solid, x, int(pr.get("y0", 0)))
        if sy > 400 and not pr.get("pit") and kind not in ("pipe", "gallows"):
            continue  # a pit's floor: only a prop that says so goes there
        if kind == "picket":
            paint_picket_wire(img, solid, x, int(pr.get("n", 3)))
            continue
        if kind == "pipe":
            paint_pipe(img, solid, root, x, int(pr["top"]))
            continue
        if kind == "gallows":
            rings = pr.get("rings") or [[pr["ring_x"], pr["ring_y"]]]
            paint_gantry(img, int(pr["xl"]), int(pr["yl"]), int(pr["xr"]), int(pr["yr"]), int(pr["beam_y"]), [(int(a), int(b)) for a, b in rings])
            continue
        if kind == "barrel":
            paint_barrel(img, solid, x)
            continue
        if kind == "hedgehog":
            paint_hedgehog(img, solid, x)
            continue
        if kind == "lantern_dead":
            kind = "lantern"
        im = load_prop(root, kind)
        if im is None:
            continue
        blit(img, im, x - im.width // 2, sy - im.height + 1)
    for it in items:
        if it["k"] == "lantern":
            im = load_prop(root, "lantern")
            x = int(it["x"])
            sy = int(it["y"])
            blit(img, im, x - 8, sy - im.height + 1)
        elif it["k"] == "vent":
            im = load_prop(root, "vent")
            if im is None:
                continue
            cx = int(it["x"] + it["w"] // 2)
            foot = int(it["y"] + it["h"])
            blit(img, im, cx - im.width // 2, foot - im.height + 4)


def paint(piece, root: str, first_chunk: int = 0, dress=None, out_dir: str = "art/arenas/wasteland/r41") -> int:
    polys = world_polys(piece)
    w, h = int(piece.w), BASE
    solid = rasterize(polys, w, h)
    img = paint_earth(solid)
    if dress is not None:
        dress(img, solid)  # Run 42 A: a pass over the earth before the props (the approach's ruts, drifts and darker body)
    for pit in piece.pits:  # the shoring behind each pit (only over its floor: not above a pillar); a 5th number = a taller wall (the trench)
        px0, px1, floor, lip = pit[:4]
        if len(pit) > 4 and int(pit[4]) <= 0:
            continue  # an open basin: no shoring
        trench_back(img, solid, int(px0) - 60, int(px1) + 60, int(lip) + 6, lambda xx, lip=int(lip), fl=int(floor): (lambda sy: sy if sy >= fl - 12 else 0)(surface_y(solid, xx, lip + 8)), int(pit[4]) if len(pit) > 4 else SHORE_H)
    paint_planks(img, solid, piece.plats)
    paint_props(img, solid, root, piece.meta.get("props", []), piece.items)
    out = os.path.join(root, out_dir)
    os.makedirs(out, exist_ok=True)
    n = (w + CH - 1) // CH
    for i in range(first_chunk, n):  # Run 42 A: first_chunk > 0 paints only the new chunks (the old pictures stay byte for byte)
        x0, x1 = i * CH, min((i + 1) * CH, w)
        tile = np.zeros((h, CH, 4), np.uint8)
        tile[:, : x1 - x0] = img[:, x0:x1]
        Image.fromarray(tile, "RGBA").save(os.path.join(out, "play_%02d.png" % i))
    # the whole strip at 1x for a quick look
    if first_chunk == 0 and out_dir.endswith("/r41"):
        Image.fromarray(img, "RGBA").save(os.path.join(root, "proofs/r41/b/_world.png"))
    return n


if __name__ == "__main__":
    print("run wl_build.py --paint")
