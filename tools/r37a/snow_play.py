"""Run 37 lane A: the Snow's PLAY BAND art (the 6th layer: what the hero walks on), painted from W's layout data (data/snow/<scene>.json: `ground` closed polygons whose top edge is the
walk line, `plats` one-way planks, `walls` solid blocks) in the Snow palette: wind-packed snow with a lit lip, sastrugi ridges that follow the surface, cold strata going darker with depth,
cliff faces at every step, ice ledges for the planks, stacked-stone cairns for the blocks. One 640 x 720 picture per chunk (world y -360..360), written to
art/arenas/snow/<scene>/play/<chunk id>.png; SnowLook puts each at its chunk's origin (-360 up) behind the hero and tells the room `play_art` is on (so W's plates stop).
  python tools/r37a/snow_play.py trail [chunk_index ...]
Zero-mixel: whole pixels, alpha 0/255, palette colours only (belltower blues, the hollow ice, dream violet for the hush of shadow, gate_09 for the lit lip's rose).
"""
from __future__ import annotations

import json
import math
import os
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from snowkit import OUT, ROOT, hx  # noqa: E402

SCENE = "trail"
R38 = os.environ.get("SNOW_DATA_NAME", "").endswith("_r38")  # Run 38 W: planks lashed or hung with a drawn anchor, solid chains, rock lumps (WORLD_RULES R3)
TOP = -360
H = 720
CW = 640  # TOP / H are set per scene in main() (the Falls is 2160 tall, world y -1800..360)


def col(name: str) -> np.ndarray:
    return hx(name).astype(np.uint8)


c_ = col


# the snow's ramp, lit lip -> depth (belltower_09 .. 03); the rose lip tone is the sun's side
LIP = col("8f8aa0")
LIP2 = col("767f9e")
SNOW = [col(c) for c in ("5e6a90", "4a577f", "394572", "2c3764", "222b54", "1a2142", "131833")]
RIDGE = col("767f9e")
ICE = col("394572")  # the Snow's ice is dusk-blue glass (never the Forest's teal)
ICE_HI = col("5e6a90")
ROSE = col("a58983")
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0


def rasterize(polys: list[list[list[float]]], x0: int, extra: int = 0) -> np.ndarray:
    """Mask (H x CW) of the union of the polygons, chunk-local columns, world y shifted by TOP."""
    im = Image.new("L", (CW + 2 * extra, H), 0)
    d = ImageDraw.Draw(im)
    for p in polys:
        pts = [(x - x0 + extra, y - TOP) for x, y in p]
        d.polygon(pts, fill=255)
    return np.array(im) > 0


def vnoise(h: int, w: int, cell: int, seed: int, wrap_x0: int = 0) -> np.ndarray:
    """Blocky value noise (0..1), `cell` px squares, deterministic by WORLD x so chunks agree at their seams."""
    cols = (w + cell - 1) // cell + 2
    rows = (h + cell - 1) // cell + 2
    out = np.zeros((h, w), dtype=np.float32)
    xs = (np.arange(w) + wrap_x0) // cell
    ys = np.arange(h) // cell
    # a hash of (cell x, cell y, seed) -> 0..1
    gx, gy = np.meshgrid(xs, ys)
    hsh = (gx * 73856093 ^ gy * 19349663 ^ (seed * 83492791)) & 0xFFFF
    out = (hsh % 1000) / 1000.0
    return out.astype(np.float32)


def apply_scene_palette() -> None:
    """Interior scenes (the mountain) walk on stone, not snow: the ramp goes to dark stone with a pale-lavender lip; the join thins to ash by x (paint_ash)."""
    global LIP, LIP2, SNOW
    if SCENE == "falls" and R38:  # R38: the Falls' foot floor was a pale lavender strip against the dark wall: it takes the cave's darker ramp (dusk blue, luma well under 150)
        LIP, LIP2 = col("5e6a90"), col("4a577f")
        SNOW = [col(c_) for c_ in ("394572", "2c3764", "222b54", "1a2142", "131833", "0d1024", "0d1024")]
    if SCENE == "mountain":
        LIP, LIP2 = col("5e6a90"), col("4a577f")
        SNOW = [col(c_) for c_ in ("394572", "2c3764", "222b54", "1a2142", "131833", "0d1024", "0d1024")]


def paint_ash(out: np.ndarray, x0: int) -> None:
    """The Rib Gate's ground: the snow thins to ash stubble: by world x the blue ramp is pulled toward the gate dust ramp (warm grey-brown), snapped to the palette."""
    from snowkit import Pal, _names
    ash = Pal(_names("gate", 3, 10))
    a = out[..., :3].astype(np.float32)
    m = out[..., 3] > 0
    xs = (np.arange(out.shape[1]) + x0).astype(np.float32)
    k = np.clip((xs - 300.0) / 800.0, 0.0, 1.0)[None, :, None]
    target = np.array([150.0, 128.0, 118.0], dtype=np.float32)
    lum = (0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2])[..., None] / 140.0
    mixed = a * (1 - k) + (target * lum) * k
    out[..., :3][m] = ash.snap(np.clip(mixed, 0, 255))[m] if k.max() > 0.01 else out[..., :3][m]


def ridge_rock(out: np.ndarray, m: np.ndarray, d: np.ndarray, d_edt: np.ndarray, wx0: int, pad: int) -> np.ndarray:
    """The Ridge's steps and towers are night CLIFFS: below a 9 px snow lip the body is the rock-face picture (strata, fractures, ice veins) laid by world position, darker with depth and with distance from
    the faces (flat steps, Bayer seams), a broken lit left edge, the night ramp (belltower 02-08 + dream)."""
    import snow_blocks as SB
    from snowkit import Pal, _names
    hh, ww = out.shape[:2]
    t = SB.tex("rock")
    wxs = np.arange(ww) + wx0 - pad
    patch = SB.mirror(t, hh, ww, int(wxs[0]) % 400 if False else 0, 0)
    # tile by world x so chunks agree: column index from the world x
    th, tw = t.shape[:2]
    cols = (wxs * 1) % tw
    yi = (np.arange(hh) + 0) % (2 * th)
    yi = np.where(yi >= th, 2 * th - 1 - yi, yi)
    patch = t[yi[:, None], cols[None, :]][..., :3]
    if SB.R38:  # rock by role: three procedural rocks by 640 px world section (tools/r37a/rocks38.py); a mirrored seam between sections
        import rocks38
        ks = ("slab", "slate", "glaze")
        sec = (wxs // 640) * 7 % 3
        outp = patch.copy()
        for k, kn in enumerate(ks):
            tk = rocks38.get(kn)
            thk, twk = tk.shape[:2]
            yk = (np.arange(hh) + 0) % (2 * thk)
            yk = np.where(yk >= thk, 2 * thk - 1 - yk, yk)
            pk = tk[yk[:, None], (wxs % twk)[None, :]][..., :3]
            outp = np.where((sec == k)[None, :, None], pk, outp)
        patch = outp
    ys2, xs2 = np.mgrid[0:hh, 0:ww]
    lev = np.clip(0.78 - np.clip(d - 12.0, 0, 160.0) / 160.0 * 0.38 - np.clip(d_edt - 30.0, 0, 120.0) / 120.0 * 0.12, 0.34, 0.78)
    q = lev * 5.0
    lo = np.floor(q)
    lv = (lo + (q - lo > BAY[ys2 % 4, xs2 % 4])) / 5.0
    px = patch.astype(np.float32) * lv[..., None]
    sn = Pal(_names("belltower", 1, 8) + _names("dream", 3, 4)).snap(np.clip(px, 0, 255))
    res = out.copy()
    body = m & (d > 9)
    res[..., :3][body] = sn[body]
    res[..., 3] = np.where(m, 255, 0)
    left = m & ~np.pad(m, ((0, 0), (1, 0)))[:, :-1]
    lit = np.zeros_like(m)
    for k in range(3):
        sh = np.zeros_like(left)
        sh[:, k:] = left[:, :left.shape[1] - k] if k else left
        lit |= sh & m
    nzz = vnoise(hh, 11, 7, 0)[:, :1] > 0.35
    res[..., :3][lit & nzz & (d > 9)] = c_("5e6a90")
    return res


def mountain_rock(out: np.ndarray, m: np.ndarray, d: np.ndarray, d_edt: np.ndarray, wx0: int, pad: int) -> np.ndarray:
    """The mountain's masses are carved rock: the same two PixelLab cliff pictures as Rimefang's shaft (pillars, shelves, overhangs with icicles, thin Ichor cracks), laid by WORLD position so chunks agree:
    sections 330 rows tall alternate the two pictures and mirror, each with a 28-row Bayer seam; columns by world x (640 px pictures, mirrored). The rock darkens with distance from its faces (never above 0.84
    of the picture), the lip rows keep the painted frost, a broken lit left edge keeps the mass apart from the dim cave."""
    import boss_art as BA
    ca, cb = BA.cliff_pieces()
    hh, ww = out.shape[:2]
    wxs = np.arange(ww) + wx0 - pad
    u = np.floor_divide(wxs, 640)
    col = np.where(u % 2 == 0, wxs % 640, 639 - (wxs % 640))
    tex = np.zeros((hh, ww, 3), dtype=np.uint8)
    ys = np.arange(hh)
    if R38:  # R38: carved rock by role (slate strata / slab facets by 640 px world section), not the cobble cliff pictures
        import rocks38
        sec = (wxs // 640) % 2
        for k, kn in enumerate(("slab", "slate")):
            tk = rocks38.get(kn)
            thk, twk = tk.shape[:2]
            wyv = (ys + TOP) % (2 * thk)
            yk = np.where(wyv >= thk, 2 * thk - 1 - wyv, wyv)
            pk = tk[yk[:, None], (wxs % twk)[None, :]][..., :3]
            tex = np.where((sec == k)[None, :, None], pk, tex).astype(np.uint8)
    for yy in (ys if not R38 else []):
        wy = int(yy + TOP)
        j = wy // 330
        r = wy % 330
        pics = (ca, cb)
        pa = pics[(j + 0) % 2]
        flip_v = (j // 2) % 2 == 1
        rr = r if not flip_v else 329 - r
        row = pa[rr % 360][col][..., :3]
        if r < 28 and j > -999:  # the seam into the section above: a Bayer dissolve from the previous section's last rows
            pb = pics[(j - 1) % 2]
            flip_b = ((j - 1) // 2) % 2 == 1
            rb = 329 - 0 if not flip_b else 0
            rowb = pb[(rb - (27 - r) if not flip_b else rb + (27 - r)) % 360][col][..., :3]
            k = (r + 1) / 28.0
            keep = BAY[yy % 4, wxs % 4] < k
            row = np.where(keep[:, None], row, rowb)
        tex[yy] = row
    ys2, xs2 = np.mgrid[0:hh, 0:ww]
    lev = np.clip(0.84 - np.clip(d_edt - 8.0, 0, 120.0) / 120.0 * 0.34, 0.42, 0.84)
    q = lev * 5.0
    lo = np.floor(q)
    lv = (lo + (q - lo > BAY[ys2 % 4, xs2 % 4])) / 5.0
    px = tex.astype(np.float32) * lv[..., None]
    sn = BA.CLIFF_PAL.snap(np.clip(px, 0, 255))
    res = out.copy()
    body = m & (d > 3)
    res[..., :3][body] = sn[body]
    res[..., 3] = np.where(m, 255, 0)
    left = m & ~np.pad(m, ((0, 0), (1, 0)))[:, :-1]
    lit = np.zeros_like(m)
    for k in range(3):
        sh = np.zeros_like(left)
        sh[:, k:] = left[:, :left.shape[1] - k] if k else left
        lit |= sh & m
    nzz = BA.vnoise1(hh + 8, 13, 5)[:hh, None] > 0.4
    res[..., :3][lit & nzz & (d > 3)] = c_("5e6a90")
    return res


def cave_grade(out: np.ndarray, m: np.ndarray) -> np.ndarray:
    """The mountain's stone is lit by braziers only: the snow-rock texture is scaled to ~0.62 of its light and snapped to the dark blue-violet ramp (belltower 02-08), a 2 px lit left edge keeps the
    mass distinct from the dim cave behind it (the play plane is the clearest layer)."""
    from snowkit import Pal, _names
    pal = Pal(_names("belltower", 2, 8))
    a = out[..., :3].astype(np.float32)
    g = np.clip(a * 0.62 + 4.0, 0, 255)
    sn = pal.snap(g)
    al = m  # the polygon mask (window incl. padding)
    left = al & ~np.pad(al, ((0, 0), (1, 0)))[:, :-1]  # the first solid pixel of every row run
    lit = left.copy()
    for k in (1, 2):
        sh = np.zeros_like(left)
        sh[:, k:] = left[:, :-k]
        lit |= sh & al
    sn[lit] = c_("4a577f")
    keep = out[..., 3] > 0
    res = out.copy()
    res[..., :3][keep] = sn[keep]
    return res


def paint_ground(polys, x0: int, rnd: random.Random, wx0: int = 0) -> tuple[np.ndarray, np.ndarray]:
    """Returns (rgba picture, surface row per column (H if none)). Vectorised: depth below the surface per pixel (wobbled by blocky noise) -> palette steps."""
    pad = 320  # a window 3 chunks wide: blocks that cross a chunk edge are seen whole (snow_blocks.find_blocks)
    m = rasterize(polys, x0, pad)
    mw = m.shape[1]
    top = np.where(m.any(0), m.argmax(0), H)
    yy = np.arange(H)[:, None]
    xx = np.arange(mw)[None, :]
    d = yy - top[None, :]
    from scipy import ndimage as _ndi
    mp = np.concatenate([m, np.ones((120, mw), dtype=bool)], axis=0)  # solid below the picture: the underside is not an edge
    d_edt = _ndi.distance_transform_edt(mp)[:H]
    import snow_blocks as _sb
    top_eff = top.copy()
    for _b in (_sb.find_blocks(top, mw, H) if SCENE != "mountain" else []):  # a block stands ON the ground: below its foot the depth is counted from the ground's own surface, not from the block's top
        top_eff[_b["xl"]:_b["xr"] + 1] = max(_b["base_l"], _b["base_r"])
    d = yy - top_eff[None, :]
    d = np.where((d > 4) & (d_edt < 30), np.minimum(d, (d_edt * 1.4).astype(np.int64)), d)  # near a cliff face the strata follow it; elsewhere they lie flat
    idx = np.broadcast_to(np.arange(mw), m.shape)
    lastf = np.maximum.accumulate(np.where(~m, idx, -1), axis=1)
    left = idx - lastf
    nextf = np.minimum.accumulate(np.where(~m, idx, mw + 99)[:, ::-1], axis=1)[:, ::-1]
    right = nextf - idx
    side = np.minimum(left, right)
    wx = xx + wx0 - pad
    bay = BAY[yy % 4, (wx % 4)]
    n1 = vnoise(H, mw, 40, 11, wx0 - pad) * 0.5 + 0.5 * (0.5 + 0.5 * np.sin(wx / 61.0 + yy / 23.0))  # slow patches (smooth + a coarse hash)
    n2 = vnoise(H, mw, 3, 23, wx0 - pad)  # grain
    wave = (2.4 * np.sin(wx / 17.0 + d / 5.0) + 1.6 * np.sin(wx / 41.0)).astype(int)
    dd = d + wave
    dn = d + (5.0 * np.sin(wx / 37.0 + 1.3) + 4.0 * np.sin(wx / 13.0 + d / 17.0) + (n1 * 6.0 - 3.0)).astype(int)  # the wobbled depth: strata boundaries undulate
    pal = [LIP, LIP2] + SNOW + [ICE, SNOW[4], SNOW[3], SNOW[2], ICE_HI]  # 0 1 | 2..8 | 9 ICE | 10 cliff dark | 11 cliff mid | 12 cliff edge | 13 ICE_HI
    sel = np.full((H, mw), 2, dtype=np.int32)
    steps = [(7, 3), (24, 4), (54, 5), (86, 6), (124, 7), (170, 8)]
    for lim, k in steps:
        sel = np.where(dn >= lim, k, sel)
        near = (dn >= lim - 2) & (dn < lim + 2) & (bay < 0.5) & (dn < steps[-1][0] + 40)
        sel = np.where(near, k - 1, sel)  # a 4 px Bayer seam between two steps
    ridge = (d >= 5) & (d < 30) & (dd % 7 == 0) & (((wx + d) % 5) != 0) & (n2 > 0.12)
    sel = np.where(ridge, 2, sel)
    sel = np.where(d <= 4, 2, sel)
    sel = np.where(d <= 2, 1, sel)
    lipj = ((wx + (wx // 3) + (n2 * 3).astype(int)) % 4) != 0
    sel = np.where(d == 0, np.where(lipj, 0, 1), sel)
    # embedded stones: 10-44 px boulders, a lit rim, a dark body, a shadowed underside, a snow cap on the biggest; deterministic by world position
    rr = random.Random(7)
    stones = [(rr.randint(0, 6400), rr.randint(30, 170), rr.randint(6, 22)) for _ in range(34)]
    for sx, sd, sw in (stones if SCENE != "ridge" else []):  # the Ridge's steps are cliffs (ridge_rock), not snowpack with boulders
        for base in range(-1, 3):
            lx = sx + base * 6400 - wx0 + pad
            if lx < -40 or lx > mw + 40:
                continue
            for xcol in range(max(0, lx - sw), min(mw, lx + sw + 1)):
                t0 = int(top[xcol])
                if t0 >= H:
                    continue
                dx = (xcol - lx) / float(sw)
                jag = 0.85 + 0.3 * ((sx * 97 + sd) % 7) / 7.0  # one flatness per stone (no per-column jaggies)
                hh = int(sw * 0.66 * jag * math.sqrt(max(0.0, 1 - dx * dx)))
                yc = t0 + sd
                for y in range(yc - hh, yc + hh + 1):
                    if 0 <= y < H and m[y, xcol]:
                        rel = (y - (yc - hh)) / max(1.0, 2.0 * hh)
                        sel[y, xcol] = 3 if rel < 0.18 else (6 if rel < 0.55 else (7 if rel < 0.85 else 8))
                        if sw >= 14 and y <= yc - hh + 1:
                            sel[y, xcol] = 1  # a thin snow cap on the big ones
    # snow-pack strata: broad tilted layers (12-20 px) alternating two close tones, edges wobbled by the patch noise (no hard lines)
    tilt = (wx * 0.035).astype(np.float32)
    lay = ((d + (n1 * 9.0) + 6.0 * np.sin(wx / 53.0) + tilt) // 15).astype(int)
    band = (d > 12) & (d < 140) & (lay % 2 == 0) & (n2 > 0.35)
    sel = np.where(band & (sel == 4), 3, sel)
    sel = np.where(band & (sel == 5), 4, sel)
    # wind-polished hardpack: short pale streaks (1-2 px) in the top 40 px, broken, never full width
    streak = (d > 7) & (d < 40) & ((d + (wx // 23) * 5) % 11 == 0) & (n1 > 0.55) & (n2 > 0.3)
    sel = np.where(streak, 2, sel)
    # vertical fractures
    frac = (d > 12) & (((wx * 7 + (n1 * 40).astype(int)) % 61) == 0) & (n2 > 0.35) & (((d // 3) % 5) != 0) & (d < 90)
    sel = np.where(frac, 7, sel)
    cliff = (side <= 6) & (d > 0)
    sel = np.where(cliff, np.where(wx % 5 != 0, 10, 11), sel)
    sel = np.where(cliff & (side <= 1), 12, sel)
    rgb = np.array(pal, dtype=np.uint8)[sel]
    out = np.zeros((H, mw, 4), dtype=np.uint8)
    out[..., :3] = rgb
    out[..., 3] = np.where(m, 255, 0)
    out[~m, :3] = 0
    # drifts on the lip: low mounds (up to 6 px) above the walk line where the surface is flat and far from a cliff; decoration only (the collision stays the polygon's edge)
    for x in range(mw):
        t0 = int(top[x])
        if not (0 < t0 < H) or side[min(H - 1, t0 + 3), x] < 10:
            continue
        w = wx[0, x]
        cell = (w // 70)
        h0 = ((cell * 2654435761) >> 9) % 5  # 0..4: most cells have a mound
        if h0 == 0:
            continue
        cx = cell * 70 + 20 + (((cell * 40503) >> 3) % 30)
        half = 12 + h0 * 6
        dxm = abs(w - cx)
        if dxm >= half:
            continue
        mh = int(round((1 + h0) * math.cos(dxm / half * math.pi / 2) ** 1.3))
        for k in range(1, mh + 1):
            y = t0 - k
            if y >= 0 and not m[y, x]:
                out[y, x, :3] = LIP if k == mh else (LIP2 if k >= mh - 1 else SNOW[0])
                out[y, x, 3] = 255
    if SCENE in ("trail", "ridge"):  # W's towers and walls get shaped silhouettes, bark / rock, caps, icicles, boughs (tools/r37a/snow_blocks.py)
        import snow_blocks
        out = snow_blocks.decorate(out, m, top, wx0, pad, SCENE)
    if SCENE == "mountain":
        out = mountain_rock(out, m, d, d_edt, wx0, pad)
    if SCENE == "ridge":
        out = ridge_rock(out, m, d, d_edt, wx0, pad)
    surf = np.minimum(H, top[pad:pad + CW])
    return out[:, pad:pad + CW], surf


def _rock_at_row(al: np.ndarray, row: int, X: int, sgn: int) -> bool:
    """Run 39: solid at column X and the 3 columns behind it (sgn -1: the rock is to the left of X, +1: to the right) on one row: a bolt plate fits in it."""
    lo, hi = (X - 3, X + 1) if sgn < 0 else (X, X + 4)
    return bool(0 <= lo and hi <= al.shape[1] and al[row, lo:hi].all())


_rock_row = _rock_at_row


def _first_solid(al: np.ndarray, X: int, y_from: int, y_to: int) -> int | None:
    """Run 39 XW: the row of the first solid pixel in column X walking from y_from to y_to (either direction), else None."""
    if not (0 <= X < al.shape[1]):
        return None
    step = 1 if y_to >= y_from else -1
    for Y in range(max(0, y_from) if step > 0 else min(al.shape[0] - 1, y_from), y_to, step):
        if 0 <= Y < al.shape[0] and al[Y, X]:
            return Y
    return None


R43_VARY = os.environ.get("SNOW_R43_VARY", "1") == "1"  # Run 43 A N5: the supports vary (leaning, snow-buried, dead tree), the paired cairn gate stands only in every other screen; scatter ruins (PixelLab)
_CHUNK_X0 = 0
R41_NATURAL = os.environ.get("SNOW_R41_NATURAL", "1") == "1"  # Run 41 A: a plank's support in the Trail and the Ridge is a stone pillar (a short drop) or a trunk (a tall one), not a 5 px pole with X-braces


def _pvar(ex: int) -> str:
    """Run 43 A N5: which support a plank's end gets. The paired cairn gate (two stacked-stone pillars under a board) stands only in even screens (once per 2 screens); in the odd ones each end
    is a dead tree, a leaning pillar, a snow-buried pillar or a plain cairn by position."""
    wx = _CHUNK_X0 + ex
    if (wx // 640) % 2 == 0 and (wx % 640) < 300:  # one paired gate per 2 screens: the first 300 px of every even screen
        return "cairn"
    k = int((_h1(wx // 3, 17) * 0.5 + 0.5) * 4.0) % 4
    return ("trunk", "lean", "buried", "cairn")[k]


def _sky_cairn(out: np.ndarray, cx: int, ytop: int, yb: int, lean: float = 0.0, buried: bool = False) -> None:
    """A stacked-stone pillar from the ground (yb) up to the board's underside (ytop): 5-9 stones, each 6-11 px tall, a little narrower than the one below (24 -> 11 px), each leaning a pixel or
    two, a lit left edge, a shadow on the right, a dark seam under it, a lump of snow on the shoulders; a heap of snow at the foot."""
    h = max(8, yb - ytop)
    y = yb
    i = 0
    cols = {"lit": c_("5e6a90"), "top": c_("767f9e"), "face": c_("394572"), "dark": c_("222b54"), "seam": c_("1a2142"), "snow": c_("8f8aa0")}
    while y > ytop:
        sh = 6 + int(5 * (_h1(cx * 13 + i, 3) * 0.5 + 0.5))
        sh = min(sh, y - ytop)
        tt = (yb - y) / float(h)
        wd = int(round(24 - 13 * tt ** 0.9 + 2.0 * _h1(cx * 7 + i, 4)))
        wd = max(9, wd)
        off = int(round(2.0 * _h1(cx * 5 + i, 5))) + int(round(lean * (yb - y)))  # Run 43 A N5: a leaning pillar shifts every stone a little more than the one below
        x0_, x1_ = cx - wd // 2 + off, cx + wd // 2 + off
        for yy in range(y - sh, y):
            for X in range(x0_, x1_ + 1):
                if not (0 <= X < CW and 0 <= yy < H):
                    continue
                corner = (yy == y - sh or yy == y - 1) and (X in (x0_, x1_))
                if corner:
                    continue
                col = cols["face"]
                if X <= x0_ + 1:
                    col = cols["lit"]
                elif X >= x1_ - 1:
                    col = cols["dark"]
                if yy == y - sh:
                    col = cols["top"] if X < cx else cols["lit"]
                elif yy == y - 1:
                    col = cols["seam"]
                out[yy, X, :3] = col
                out[yy, X, 3] = 255
        if i % 2 == 0 and y - sh > ytop + 2:  # snow on the shoulder
            for X in range(x0_ - 1, x0_ + 6):
                if 0 <= X < CW and 0 <= y - sh - 1 < H:
                    out[y - sh - 1, X, :3] = cols["snow"]
                    out[y - sh - 1, X, 3] = 255
        y -= sh
        i += 1
    for X in range(cx - 15, cx + 16):  # the heap at the foot
        for k in range(0, 4 - abs(X - cx) // 5):
            if 0 <= X < CW and 0 <= yb - k < H:
                out[yb - k, X, :3] = LIP if k == 3 - abs(X - cx) // 5 else LIP2
                out[yb - k, X, 3] = 255
    if buried:  # Run 43 A N5: a snow-buried pillar: a drift over its lower stones and three fallen stones on it
        mh = max(8, min(20, int(h * 0.24)))  # a low, uneven drift (a high smooth one read as a hut's dome)
        for X in range(cx - 30, cx + 31):
            u_ = abs(X - cx) / 30.0
            hh = int(mh * (1.0 - u_ * u_) ** 0.7 + 2.2 * _h1(X * 5 + cx, 41))
            hh = max(0, hh)
            for k in range(hh):
                Y = yb - 1 - k
                if 0 <= X < CW and 0 <= Y < H:
                    out[Y, X, :3] = LIP if k == hh - 1 else (LIP2 if k >= hh - 3 else SNOW[1])
                    out[Y, X, 3] = 255
        for dx_, dy_ in ((-15, 4), (13, 6), (21, 3)):
            for yy in range(3):
                for X in range(cx + dx_, cx + dx_ + 5):
                    if 0 <= X < CW and 0 <= yb - dy_ - yy < H:
                        out[yb - dy_ - yy, X, :3] = cols["lit"] if yy == 0 else (cols["face"] if X < cx + dx_ + 3 else cols["dark"])
                        out[yb - dy_ - yy, X, 3] = 255


def _sky_trunk(out: np.ndarray, ex: int, ytop: int, yb: int) -> None:
    """A dead tree as the post: 6 px under the board, 9 px at the ground with a 3 px root flare, bark streaks (a lit left column, a dark right), two splits, a knot, two broken branch stubs with a
    lump of snow on each, snow on the board's join and a heap at the foot. Grown, not built: nothing is braced."""
    bark = _BARK_NIGHT if SCENE == "ridge" else _BARK_DUSK
    h = max(10, yb - ytop)
    for Y in range(ytop, min(H, yb)):
        tt = (Y - ytop) / float(h)
        wd = 6 + int(round(3 * tt)) + (3 if Y > yb - 12 else 0) + (1 if Y > yb - 5 else 0)
        for k in range(wd):
            X = ex - wd // 2 + k
            if not (0 <= X < CW):
                continue
            u = k / float(max(1, wd - 1))
            ci = 0 if k == 0 else (1 if u < 0.35 else (2 if u < 0.6 else (3 if u < 0.85 else 4)))
            if _h1(X * 3 + Y // 9, 11) > 0.55 and 0 < k < wd - 1:  # a vertical streak of dark bark
                ci = 3
            out[Y, X, :3] = bark[ci]
            out[Y, X, 3] = 255
    for ry in (int(ytop + 0.3 * h), int(ytop + 0.62 * h)):  # broken branch stubs
        side = 1 if _h1(ex + ry, 6) > 0 else -1
        for i in range(6):
            X = ex + side * (4 + i)
            Y = ry - i // 2
            if 0 <= X < CW and 0 <= Y < H:
                out[Y, X, :3] = bark[3] if i < 5 else c_("8f8aa0")
                out[Y, X, 3] = 255
                if i < 4 and 0 <= Y + 1 < H:
                    out[Y + 1, X, :3] = bark[3]
                    out[Y + 1, X, 3] = 255
    ky = int(ytop + 0.45 * h)  # a knot
    for dy in range(3):
        for dx in range(2):
            if 0 <= ex + dx < CW and 0 <= ky + dy < H:
                out[ky + dy, ex + dx, :3] = c_("1a2142")
                out[ky + dy, ex + dx, 3] = 255
    for X in range(ex - 6, ex + 7):  # the heap at the foot
        for k in range(0, 3 - abs(X - ex) // 3):
            if 0 <= X < CW and 0 <= yb - k < H:
                out[yb - k, X, :3] = LIP if k == 2 - abs(X - ex) // 3 else LIP2
                out[yb - k, X, 3] = 255
    for Y in (ytop + 2, ytop + 3):  # snow on the join under the board
        out[Y, max(0, ex - 4):ex + 5, :3] = c_("8f8aa0")
        out[Y, max(0, ex - 4):ex + 5, 3] = 255


_BARK_DUSK = (c_("9c6a42"), c_("6b4230"), c_("6b4230"), c_("3b221f"), c_("3b221f"))
_BARK_NIGHT = (c_("6b4230"), c_("3b221f"), c_("3b221f"), c_("222b54"), c_("222b54"))  # the ridge is night: the dead trees' bark is dusk-dark, never a neon line


def _sky_icepillar(out: np.ndarray, cx: int, ytop: int, yb: int) -> None:
    """The Falls (Run 41 A): a plank's support in a frozen waterfall is ICE, not a builder's scaffold: a column of frozen water from the ground up to the board, 14 px under it and 24 at the foot (a flare),
    vertical streaks in the dusk-blue ramp with a teal vein, a lit left edge, a dark right, ragged chips along both sides, a few frost lumps, icicles hanging from the board's join."""
    h = max(10, yb - ytop)
    ramp = (c_("767f9e"), c_("5e6a90"), c_("4a577f"), c_("394572"), c_("2c3764"), c_("222b54"))
    for Y in range(ytop, min(H, yb)):
        tt = (Y - ytop) / float(h)
        wd = 14 + int(round(5 * tt)) + (4 if Y > yb - 12 else 0) + (2 if Y > yb - 5 else 0) + int(round(1.5 * _h1(Y // 5 + cx, 21)))
        x0_ = cx - wd // 2
        for k in range(wd):
            X = x0_ + k
            if not (0 <= X < CW):
                continue
            u = k / float(max(1, wd - 1))
            idx = 0 if k == 0 else (1 if u < 0.2 else (2 if u < 0.45 else (3 if u < 0.7 else (4 if u < 0.9 else 5))))
            s = _h1(X * 5 + Y // 13, 22)
            if s > 0.62 and 1 < k < wd - 2:
                idx = max(0, idx - 1)  # a lighter streak
            elif s < -0.62 and 1 < k < wd - 2:
                idx = min(5, idx + 1)
            col = ramp[idx]
            if abs(_h1(X * 3 + Y // 17, 23)) > 0.93:
                col = c_("3b666a")  # a teal vein
            out[Y, X, :3] = col
            out[Y, X, 3] = 255
    for Y in (ytop + 1, ytop + 2, ytop + 3):  # snow where the column meets the board
        out[Y, max(0, cx - 9):cx + 10, :3] = c_("8f8aa0")
        out[Y, max(0, cx - 9):cx + 10, 3] = 255
    for X in range(cx - 14, cx + 15):  # the heap at the foot
        for k in range(0, 3 - abs(X - cx) // 5):
            if 0 <= X < CW and 0 <= yb - k < H:
                out[yb - k, X, :3] = LIP if k == 2 - abs(X - cx) // 5 else LIP2
                out[yb - k, X, 3] = 255


def _limb(out: np.ndarray, xa: int, ya: int, xb: int, yb: int, th: int) -> None:
    """A bark limb from (xa, ya) to (xb, yb), `th` px thick, a lit upper-left edge and a dark lower-right one."""
    n = max(abs(xb - xa), abs(yb - ya), 1)
    for k in range(n + 1):
        X = int(round(xa + (xb - xa) * k / n))
        Y = int(round(ya + (yb - ya) * k / n))
        for j in range(th):
            for dx, nm in ((j - th // 2, "9c6a42" if j == 0 else ("6b4230" if j < th - 1 else "3b221f")),):
                if 0 <= X + dx < CW and 0 <= Y < H:
                    out[Y, X + dx, :3] = c_(nm) if SCENE != "ridge" else {"9c6a42": c_("6b4230"), "6b4230": c_("3b221f"), "3b221f": c_("222b54")}[nm]
                    out[Y, X + dx, 3] = 255


def _sky_fork(out: np.ndarray, xa: int, xb: int, ytop: int, yb: int) -> None:
    """A tall drop under a plank: ONE dead tree that forks, the plank on its two limbs (xa, xb are the board's two ends): a trunk 9-12 px from the ground up to a fork 28 percent of the way below
    the board, two limbs 4 px thick to the ends, two broken stubs, a root flare and a heap of snow at the foot. Nothing built: no beam, no X-brace."""
    mid = (xa + xb) // 2
    h = max(30, yb - ytop)
    fy = ytop + max(26, int(0.30 * h))
    bark = _BARK_NIGHT if SCENE == "ridge" else _BARK_DUSK
    for Y in range(fy, min(H, yb)):
        tt = (Y - fy) / float(max(1, yb - fy))
        wd = 8 + int(round(3 * tt)) + (4 if Y > yb - 14 else 0) + (2 if Y > yb - 6 else 0)
        for k in range(wd):
            X = mid - wd // 2 + k
            if not (0 <= X < CW):
                continue
            u = k / float(max(1, wd - 1))
            ci = 0 if k == 0 else (1 if u < 0.35 else (2 if u < 0.6 else (3 if u < 0.85 else 4)))
            if _h1(X * 3 + Y // 9, 13) > 0.55 and 0 < k < wd - 1:
                ci = 3
            out[Y, X, :3] = bark[ci]
            out[Y, X, 3] = 255
    _limb(out, mid - 1, fy + 3, xa, ytop + 1, 4)
    _limb(out, mid + 1, fy + 3, xb, ytop + 1, 4)
    for ry in (int(fy + 0.35 * (yb - fy)), int(fy + 0.7 * (yb - fy))):  # broken stubs
        side = 1 if _h1(mid + ry, 8) > 0 else -1
        for i in range(7):
            X = mid + side * (5 + i)
            Y = ry - i // 2
            if 0 <= X < CW and 0 <= Y < H:
                out[Y, X, :3] = bark[3] if i < 6 else c_("8f8aa0")
                out[Y, X, 3] = 255
                if i < 5 and 0 <= Y + 1 < H:
                    out[Y + 1, X, :3] = bark[3]
                    out[Y + 1, X, 3] = 255
    for X in range(mid - 10, mid + 11):
        for k in range(0, 4 - abs(X - mid) // 3):
            if 0 <= X < CW and 0 <= yb - k < H:
                out[yb - k, X, :3] = LIP if k == 3 - abs(X - mid) // 3 else LIP2
                out[yb - k, X, 3] = 255
    for Y in (ytop + 1, ytop + 2, ytop + 3):  # snow where the limbs meet the board
        for e in (xa, xb):
            out[Y, max(0, e - 4):e + 5, :3] = c_("8f8aa0")
            out[Y, max(0, e - 4):e + 5, 3] = 255


def _sky_post(out: np.ndarray, ex: int, ytop: int, yb: int) -> None:
    """One 5 px post (lit left, dark right) from the board down to the ground at yb, a lashing at the board, a snow mound at its foot. (Run 41 A, Trail and Ridge: a stone pillar under 150 px, a
    dead tree over it.)"""
    if R41_NATURAL and R38 and SCENE in ("trail", "ridge"):
        if yb - ytop <= 150:
            v_ = _pvar(ex) if R43_VARY else "cairn"
            SUPPORT_LOG.append((_CHUNK_X0 + ex, v_))
            if v_ == "trunk":
                _sky_trunk(out, ex, ytop, yb)
            elif v_ == "lean":
                _sky_cairn(out, ex, ytop, yb, lean=(0.07 if _h1(_CHUNK_X0 + ex, 23) > 0 else -0.07))
            elif v_ == "buried":
                _sky_cairn(out, ex, ytop, yb, buried=True)
            else:
                _sky_cairn(out, ex, ytop, yb)
        else:
            _sky_trunk(out, ex, ytop, yb)
        return
    if R41_NATURAL and R38 and SCENE == "falls":
        _sky_icepillar(out, ex, ytop, yb)
        return
    wood_a, wood_b, wood_c = c_("6b4230"), c_("3b221f"), c_("6b4230")
    for Y in range(ytop, min(H, yb)):
        out[Y, ex - 2:ex + 3, :3] = np.array([wood_a, wood_a, wood_c, wood_b, wood_b], dtype=np.uint8)
        out[Y, ex - 2:ex + 3, 3] = 255
    for X in range(ex - 6, ex + 7):
        for k in range(0, 3 - abs(X - ex) // 3):
            if 0 <= X < CW and 0 <= yb - k < H:
                out[yb - k, X, :3] = LIP if k == 2 - abs(X - ex) // 3 else LIP2
                out[yb - k, X, 3] = 255
    for Y in (ytop + 2, ytop + 3, ytop + 4):
        out[Y, ex - 3:ex + 4, :3] = c_("8f8aa0")
        out[Y, ex - 3:ex + 4, 3] = 255


def _solid_chain(out: np.ndarray, ex: int, y_top: int, y_bot: int) -> None:
    """A 2 px chain that reads solid at 1x (the lit link colour, its right column one step darker, a dark seam every 7 rows): never a dotted line (WORLD_RULES R3)."""
    for Y in range(y_top, y_bot):
        seam_ = ((Y - y_top) % 7) == 6
        for dx in (0, 1):
            if 0 <= ex + dx < CW and 0 <= Y < H:
                out[Y, ex + dx, :3] = c_("363e66") if seam_ else (c_("8f8aa0") if dx == 0 else c_("5e6a90"))
                out[Y, ex + dx, 3] = 255


def paint_single_rings(out: np.ndarray, data: dict, wx0: int) -> None:
    """Run 40 A: a ring that is no part of a chain hangs on a solid chain from the first rock or shelf above it (within 260 px), with a bolted bracket there; a ring with
    nothing above it is left as it was (the S2 shrine's ring sits on its own)."""
    chained = set()
    for st in data.get("route", []):
        if st.get("op") == "hook" and len(st.get("more", [])) >= 1:
            chained.add((round(float(st["rx"])), round(float(st["ry"]))))
            for r in st["more"]:
                chained.add((round(float(r[0])), round(float(r[1]))))
    for it in data.get("items", []):
        if it.get("k") != "ring" or (round(float(it["x"])), round(float(it["y"]))) in chained:
            continue
        ex = int(round(float(it["x"]))) - wx0
        if not (0 <= ex < CW - 1):
            continue
        ry = int(round(float(it["y"]) - TOP))
        top = None
        for Y in range(ry - 10, max(-1, ry - 260), -1):
            if 0 <= Y < H and out[Y, ex, 3] > 0:
                top = Y
                break
        if top is None:
            continue
        _solid_chain(out, ex, top + 1, ry - 6)
        for X in range(ex - 3, ex + 5):
            for Y in (top + 1, top + 2, top + 3):
                if 0 <= X < CW and 0 <= Y < H:
                    out[Y, X, :3] = c_("767f9e") if Y == top + 1 else c_("4a577f")
                    out[Y, X, 3] = 255


def paint_ring_lines(out: np.ndarray, data: dict, wx0: int) -> None:
    """Run 40 A (the lead, 1x: "the gorge rings are small: a drawn bracket or a hanging chain above each so they read"): every hook CHAIN of the shaped trail (a route hook
    step with more rings) hangs from a rope line: a post on the take-off lip and one on the landing, a solid 2 px rope between them with a little sag, kept >= 22 px above every
    ring, and a 2 px chain from the rope down to each ring with a bracket where it ties. Nothing hangs from nothing (WORLD_RULES R10): the posts stand on the ground."""
    ground = data.get("ground", [])

    def gy(x: float) -> float:
        best = 1e9
        for pl in ground:
            for a, b in zip(pl, pl[1:]):
                if b[0] > a[0] and a[0] <= x <= b[0]:
                    best = min(best, a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]))
        return best

    rope_a, rope_b = c_("8f8aa0"), c_("5e6a90")
    for st in data.get("route", []):
        if st.get("op") != "hook" or len(st.get("more", [])) < 1:
            continue
        rings = [(float(st["rx"]), float(st["ry"]))] + [(float(r[0]), float(r[1])) for r in st["more"]]
        xa = float(st["x"]) + 4.0  # the take-off lip
        xb = float(st["tx"]) - 10.0 if float(st["tx"]) > xa else float(st["tx"]) + 10.0
        ga, gb = gy(xa), gy(xb)
        if ga > 1e8 or gb > 1e8:
            continue
        ya, yb = min(rings, key=lambda r: abs(r[0] - xa))[1] - 46.0, min(rings, key=lambda r: abs(r[0] - xb))[1] - 46.0
        ya, yb = min(ya, ga - 40.0), min(yb, gb - 40.0)
        sag = 14.0

        def ry_at(x: float) -> float:
            t = (x - xa) / (xb - xa)
            return ya + (yb - ya) * t + sag * math.sin(math.pi * max(0.0, min(1.0, t)))
        lift = max(0.0, max(ry_at(rx) - (ryy - 22.0) for rx, ryy in rings))
        ya, yb = ya - lift, yb - lift
        for px_, top_, base_ in ((xa, ya, ga), (xb, yb, gb)):  # the posts
            ex = int(round(px_)) - wx0
            if -8 <= ex < CW + 8:
                yt, yg = int(top_ - TOP) - 4, int(base_ - TOP)
                for Y in range(max(0, yt), min(H, yg)):
                    for dx, colr in zip(range(-2, 3), (c_("6b4230"), c_("6b4230"), c_("6b4230"), c_("3b221f"), c_("3b221f"))):
                        if 0 <= ex + dx < CW:
                            out[Y, ex + dx, :3] = colr
                            out[Y, ex + dx, 3] = 255
                for X in range(ex - 3, ex + 4):  # the cap and the tie
                    for Y in (yt - 1, yt, yt + 6, yt + 7):
                        if 0 <= X < CW and 0 <= Y < H:
                            out[Y, X, :3] = c_("8f8aa0") if Y < yt + 1 else c_("767f9e")
                            out[Y, X, 3] = 255
        lo, hi = int(min(xa, xb)), int(max(xa, xb))
        for X in range(max(lo, wx0), min(hi, wx0 + CW)):  # the rope: 2 px, solid, a darker lower row
            Y = int(round(ry_at(X) - TOP))
            for k, colr in ((0, rope_a), (1, rope_b)):
                if 0 <= Y + k < H:
                    out[Y + k, X - wx0, :3] = colr
                    out[Y + k, X - wx0, 3] = 255
        for rx, ryy in rings:  # a chain from the rope to each ring, a bracket at the rope
            ex = int(round(rx)) - wx0
            if not (-6 <= ex < CW + 6):
                continue
            y_top, y_bot = int(round(ry_at(rx) - TOP)) + 2, int(round(ryy - TOP)) - 6
            _solid_chain(out, ex, y_top, y_bot)
            for X in range(ex - 3, ex + 5):
                for Y in (y_top - 3, y_top - 2):
                    if 0 <= X < CW and 0 <= Y < H:
                        out[Y, X, :3] = c_("767f9e")
                        out[Y, X, 3] = 255


def _sky_brace(out: np.ndarray, xa: int, ya: int, xb: int, yb: int) -> None:
    """A 3 px diagonal wooden brace from (xa, ya) to (xb, yb) (lit upper row, dark lower row)."""
    n = max(abs(xb - xa), abs(yb - ya), 1)
    for k in range(n + 1):
        X = int(round(xa + (xb - xa) * k / n))
        Y = int(round(ya + (yb - ya) * k / n))
        for dy, nm in ((0, "6b4230"), (1, "6b4230"), (2, "3b221f")):
            if 0 <= X < CW and 0 <= Y + dy < H:
                out[Y + dy, X, :3] = c_(nm)
                out[Y + dy, X, 3] = 255


def sky_support(out: np.ndarray, al: np.ndarray, lx: int, pw: int, y0: int, x0: int) -> str:
    """Run 39 XW (audit T12): an open-air plank never hangs from nothing. In order: a beam on two posts to the ground (up to 560 px, with an X-brace every 58 px below the first 90), a chain to rock above
    with a bolted bracket (up to 260 px), a rock buttress from the nearest rock within 130 px at the bolt row. Returns 'posts' | 'chain' | 'buttress' | '' (nothing found: the caller's rock lump stays)."""
    ends = (lx + 5, lx + pw - 6)
    if not all(3 <= e < CW - 3 for e in ends):
        return ""
    reach = 330 if SCENE == "falls" else 560  # a tall drop takes a tall scaffold (a watch-tower frame), never an unsupported lump
    gys = [_first_solid(al, e, y0 + 12, min(H, y0 + reach)) for e in ends]
    if all(g is not None for g in gys):
        if R41_NATURAL and R38 and SCENE in ("trail", "ridge") and min(int(g) for g in gys) - (y0 + 8) > 150:
            _sky_fork(out, ends[0], ends[1], y0 + 8, min(int(g) for g in gys))  # Run 41 A: one dead tree that forks under a tall plank
            return "posts"
        for e, g in zip(ends, gys):
            _sky_post(out, e, y0 + 8, int(g))
        yb = min(int(g) for g in gys)
        k = y0 + 8 + 90
        while k + 40 < yb and not (R41_NATURAL and R38 and SCENE in ("trail", "ridge", "falls")):  # X-braces between the two posts: a diagonal pair every 58 px (Run 41 A: not on the natural supports)
            _sky_brace(out, ends[0] + 3, k, ends[1] - 3, k + 40)
            _sky_brace(out, ends[0] + 3, k + 40, ends[1] - 3, k)
            k += 58
        return "posts"
    cys = [_first_solid(al, e, y0 - 2, max(-1, y0 - 260)) for e in ends]
    mid = (ends[0] + ends[1]) // 2
    cols = [(e, c) for e, c in zip(ends, cys) if c is not None]
    if not cols:
        cm = _first_solid(al, mid, y0 - 2, max(-1, y0 - 260))
        if cm is not None:
            cols = [(mid, cm)]
    if cols:
        for ex, cy in cols:
            for Y in range(cy + 1, y0 + 1):  # a solid chain: two links wide, one dark seam every 6 rows
                if 0 <= Y < H and 1 <= ex < CW - 2:
                    seam_ = ((y0 - Y) % 6) == 0
                    out[Y, ex - 1:ex + 1, :3] = c_("222b54") if seam_ else c_(("8f8aa0", "5e6a90")[((y0 - Y) // 6) % 2])
                    out[Y, ex - 1:ex + 1, 3] = 255
            for by in range(cy - 1, cy + 5):  # the bracket: a plate bolted into the rock, lit rim, dark rivet
                for bx in range(ex - 4, ex + 4):
                    if 0 <= bx < CW and 0 <= by < H:
                        out[by, bx, :3] = c_("767f9e") if (by == cy - 1 or bx in (ex - 4, ex + 3)) else c_("4a577f")
                        out[by, bx, 3] = 255
            if 0 <= cy + 2 < H:
                out[cy + 2, ex - 1:ex + 1, :3] = c_("0a0e24")
            for by in range(y0 - 3, y0 + 2):  # the ring at the board
                for bx in range(ex - 2, ex + 2):
                    if 0 <= bx < CW and 0 <= by < H and not (by in (y0 - 2, y0 - 1, y0) and bx in (ex - 1, ex)):
                        out[by, bx, :3] = c_("8f8aa0")
                        out[by, bx, 3] = 255
        return "chain"
    import rocks38
    rk = rocks38.get("slate")
    for side in (-1, 1):
        row = min(H - 1, y0 + 34)
        edge = lx if side < 0 else lx + pw - 1
        wallx = None
        for d in range(1, 131):
            X = edge + side * d
            if 0 <= X < CW and _rock_at_row(al, row, X, side):
                wallx = X
                break
        if wallx is None:
            continue
        n = abs(wallx - edge)
        for i in range(n + 1):  # a wedge of rock grown out of the wall: 44 px thick at the wall, 8 px at the board's end, a jagged underside
            X = edge + side * i
            t = 1.0 - i / max(1, n)
            depth = int(8 + 36 * t ** 1.3 + 3 * math.sin((X + x0) / 4.0) + 2 * math.sin((X + x0) / 9.0))
            for dy in range(8, 8 + max(3, depth)):
                if 0 <= X < CW and 0 <= y0 + dy < H:
                    col_ = rk[(dy * 3 + (x0 + X) // 7) % rk.shape[0], (X + x0) % rk.shape[1], :3]
                    shade_ = 1.12 if dy < 11 else 0.9 - 0.2 * (dy / 50.0)
                    out[y0 + dy, X, :3] = np.clip(col_.astype(np.float32) * shade_, 0, 255).astype(np.uint8)
                    out[y0 + dy, X, 3] = 255
        return "buttress"
    return ""


_STAGE_YS: set = set()  # Run 40 A: the Falls' stage floor rows (data "stages"): a shelf cut by a chunk edge to under 300 px is still a shelf, not a board that wants a support
_EXTRA_SOLID: list = []  # Run 40 A: the chunk's walls, ice walls and planks (chunk-local rects), set by main() before paint_plats: in the Falls a plank's support may stand on them


def _h1(i: int, seed: int) -> float:
    return ((i * 73856093) ^ (seed * 19349663) ^ 0x5bd1e995) % 10007 / 5003.5 - 1.0


def _vn1(x: float, cell: float, seed: int) -> float:
    """1D value noise in -1..1 (smoothstep between hashed lattice values): an irregular profile, never a sine's even period."""
    i = math.floor(x / cell)
    t = x / cell - i
    t = t * t * (3.0 - 2.0 * t)
    a, b = _h1(i, seed), _h1(i + 1, seed)
    return a + (b - a) * t


def paint_plats(out: np.ndarray, plats, x0: int) -> None:
    """One-way planks as planks: a snow-topped board 8 px thick (a lit lip, a brown plank body, frost), and a SUPPORT so it never floats: a strut braced to the nearest wall within 70 px, else a
    lashed pole down to the ground below, else a jutting rock wedge from the plank's ends; icicles hang under the board. (The lead 02:35: planks read as 1-2 px lines floating in the sky.)"""
    wood_a, wood_b, wood_c = c_("6b4230"), c_("3b221f"), c_("6b4230")  # leather_mid / leather_dark (master palette)
    rope = c_("8f8aa0")
    al = out[..., 3] > 0
    if R38 and SCENE == "falls":  # Run 39's note, done: the Falls' planks over the open shaft found no rock (the shelves, pillars and walls were not in the mask): they are now
        for rx_, ry_, rw_, rh_ in _EXTRA_SOLID:
            a_, b_ = max(0, int(rx_)), min(CW, int(rx_ + rw_))
            r0_, r1_ = max(0, int(ry_ - TOP)), min(H, int(ry_ - TOP + rh_))
            if b_ > a_ and r1_ > r0_:
                al[r0_:r1_, a_:b_] = True
    for px_, py_, pw in plats:
        lx = int(px_ - x0)
        if lx + pw < 0 or lx > CW:
            continue
        y0 = int(py_ - TOP)
        if pw >= 300 or (R38 and SCENE == "falls" and int(round(py_)) in _STAGE_YS):  # a full-width shelf (the Falls' stages): a thick rock-and-ice slab, not a board
            if R38:
                import rocks38
                rk_ = rocks38.get("slate")
            for x in range(max(0, lx), min(CW, lx + int(pw))):
                wob = int(2 * math.sin((x + x0) / 23.0) + 1.5 * math.sin((x + x0) / 7.0))
                if R38:  # R38: a shelf is a ledge of rock: it tapers to a blunt point at both ends and its underside is jagged (up to 12 px), its body is strata
                    tap_ = min(1.0, min(x - lx, lx + int(pw) - 1 - x) / 46.0)
                    if SCENE == "falls":  # Run 40 A (audit: the Falls' regular shelf scallops): an irregular underside from value noise, deep bites and shallow runs
                        wob = int((24 + 11 * _vn1(x + x0, 17.0, 1) + 8 * _vn1(x + x0, 43.0, 2) + 3 * _vn1(x + x0, 5.0, 3)) * (0.3 + 0.7 * tap_)) - 24
                    else:
                        wob = int((24 + 12 * math.sin((x + x0) / 9.0) + 6 * math.sin((x + x0) / 31.0)) * (0.3 + 0.7 * tap_)) - 24
                for k in range(-3, 24 + wob):
                    yy = y0 + k
                    if not (0 <= yy < H):
                        continue
                    colr = LIP if k == -3 else (LIP2 if k < 0 else (c_("5e6a90") if k < 3 else (c_("4a577f") if k < 8 else (c_("394572") if k < 16 else c_("2c3764")))))
                    if R38 and k >= 3:
                        colr = rk_[(k * 2 + 11) % rk_.shape[0], (x + x0) % rk_.shape[1], :3]
                    out[yy, x, :3] = colr
                    out[yy, x, 3] = 255
                if ((_h1(x + x0, 7) > 0.62) if (R38 and SCENE == "falls") else ((x * 11 + x0) % 9 == 0)):
                    for k in range(24 + wob, 24 + wob + 4 + (x * 5) % 12):
                        if y0 + k < H:
                            out[y0 + k, x, :3] = c_("8f8aa0") if k < 28 + wob else c_("5e6a90")
                            out[y0 + k, x, 3] = 255
            continue
        # the support first (behind the board)
        sup = None
        for side in (-1, 1):
            reach = 34 if R38 else 70  # Run 39: a strut longer than ~34 px read as a thin cable across the air (the zigzag pit walls): beyond it the board takes a pole, a chain or the rock spur
            xs = (lx - 1, lx - reach, -1) if side < 0 else (lx + int(pw), lx + int(pw) + reach, 1)
            for X in range(xs[0], xs[1], xs[2]):
                if 0 <= X < CW and (_rock_row(al, min(H - 1, y0 + 34), X, xs[2]) if R38 else al[min(H - 1, y0 + 10):min(H, y0 + 40), X].any()):  # R38: the rock must be there on the bolt's own row (the zigzag wall's edge is not one column)
                    sup = (side, X)
                    break
            if sup:
                break
        if sup:
            side, wx = sup
            ex = lx if side < 0 else lx + int(pw) - 1  # the board's end nearest the wall
            for k in range(0, abs(wx - ex) + 1):  # a diagonal strut from the wall (28 px below the board) up to the board's underside
                t = k / max(1, abs(wx - ex))
                X = int(round(ex + (wx - ex) * t))
                Y = int(round(y0 + 8 + 26 * t))
                for dy in ((0, 1, 2) if R38 else (0, 1)):
                    if 0 <= X < CW and 0 <= Y + dy < H:
                        out[Y + dy, X, :3] = wood_a if dy == 0 else wood_b
                        out[Y + dy, X, 3] = 255
            if R38:  # a bolt plate where the strut meets the rock: 5 x 5 embedded in the rock with a lit rim on the air side and the top, a dark rivet, and a 2 px dark shadow under it
                by0 = int(y0 + 8 + 26) - 3
                bxs = range(wx - 4, wx + 1) if side < 0 else range(wx, wx + 5)  # side < 0: the rock is to the left of wx (solid up to wx)
                for by in range(by0, by0 + 5):
                    for bx in bxs:
                        if 0 <= bx < CW and 0 <= by < H:
                            air_side = (bx == bxs[-1]) if side < 0 else (bx == bxs[0])
                            out[by, bx, :3] = c_("767f9e") if (by == by0 or air_side) else c_("1a2142")
                            out[by, bx, 3] = 255
                rx = wx - 2 if side < 0 else wx + 2
                if 0 <= rx < CW and 0 <= by0 + 2 < H:
                    out[by0 + 2, rx, :3] = c_("0a0e24")
                for bx in bxs:
                    for by in (by0 + 5, by0 + 6):
                        if 0 <= bx < CW and 0 <= by < H and not al[by, bx]:
                            pass  # the shadow lies on the rock only (never outside the wall)
                        elif 0 <= bx < CW and 0 <= by < H:
                            out[by, bx, :3] = c_("0f1430")
            for X in (ex - 1, ex, ex + 1):  # the lashing where the strut meets the board
                for Y in (y0 + 8, y0 + 9):
                    if 0 <= X < CW:
                        out[Y, X, :3] = rope
                        out[Y, X, 3] = 255
        elif not any(al[min(H - 1, y0 + 12):min(H, y0 + 150), max(0, min(CW - 1, e_)) ].any() for e_ in (lx + 5, lx + int(pw) - 6)):
            if SCENE == "mountain":  # a hanging walkway: two iron chains rise from the board's ends into the dark, links 3 on / 2 off, fading out by a Bayer mask
                for ex in (lx + 4, lx + int(pw) - 5):
                    if R38:  # R38: a solid chain: two links wide, one dark seam every 6 rows (never a dotted line), darkening up into the cave, an iron bracket at the top and a ring at the board
                        top_k = 150
                        for k in range(1, top_k):
                            Y = y0 - k
                            if not (0 <= Y < H and 1 <= ex < CW - 2):
                                continue
                            seam_ = (k % 6) == 0
                            shade_ = 0 if k < 70 else (1 if k < 110 else 2)
                            ramp_ = (("8f8aa0", "5e6a90"), ("767f9e", "4a577f"), ("5e6a90", "394572"))[shade_]
                            out[Y, ex - 1:ex + 1, :3] = c_("222b54") if seam_ else c_(ramp_[(k // 6) % 2])
                            out[Y, ex - 1:ex + 1, 3] = 255
                        for by in range(y0 - top_k - 3, y0 - top_k + 3):
                            for bx in range(ex - 4, ex + 4):
                                if 0 <= bx < CW and 0 <= by < H:
                                    out[by, bx, :3] = c_("4a577f") if by < y0 - top_k else c_("222b54")
                                    out[by, bx, 3] = 255
                        for by in range(y0 - 3, y0 + 2):
                            for bx in range(ex - 2, ex + 2):
                                if 0 <= bx < CW and 0 <= by < H and not (by in (y0 - 2, y0 - 1, y0) and bx in (ex - 1, ex)):
                                    out[by, bx, :3] = c_("8f8aa0")
                                    out[by, bx, 3] = 255
                        continue
                    for k in range(1, 190):
                        Y = y0 - k
                        if not (0 <= Y < H and 0 <= ex < CW) or ((k % 5) >= 3):
                            continue
                        if k > 90 and BAY[Y % 4, (ex + x0) % 4] * 100.0 < (k - 90):
                            continue
                        out[Y, ex:ex + 2, :3] = c_("767f9e") if (k // 5) % 2 else c_("5e6a90")
                        out[Y, ex:ex + 2, 3] = 255
            # nothing below and no wall near: the board sits on a rock spur driven into the back wall: a tapering wedge 26 px deep under its middle, with two stalactites
            mid_ = lx + int(pw) // 2
            sky_ = sky_support(out, al, lx, int(pw), y0, x0) if (R38 and SCENE != "mountain") else ""  # Run 39 XW: posts / chain / buttress; the lump only when none fits
            if R38 and SCENE != "mountain" and not sky_:  # R38: an irregular rock lump under the board (jagged bottom, a lit left, a dark right, strata), not a three-colour triangle
                import rocks38
                rk = rocks38.get("slate")
                for X in range(max(0, lx + 2), min(CW, lx + int(pw) - 2)):
                    u_ = (X - lx) / float(max(1, int(pw) - 1))
                    depth_ = int(7 + 20 * math.sin(math.pi * min(1.0, max(0.0, u_))) ** 0.8 + 4 * math.sin((X + x0) / 5.0) + 3 * math.sin((X + x0) / 11.0))
                    for dy in range(8, 8 + max(3, depth_)):
                        if 0 <= y0 + dy < H:
                            col_ = rk[(dy * 3 + (x0 + X) // 7) % rk.shape[0], (X + x0) % rk.shape[1], :3]
                            shade_ = 1.15 if u_ < 0.18 else (0.72 if u_ > 0.8 else 0.95 - 0.25 * (dy / 30.0))
                            out[y0 + dy, X, :3] = np.clip(col_.astype(np.float32) * shade_, 0, 255).astype(np.uint8)
                            out[y0 + dy, X, 3] = 255
            for dy in range(8, (30 if SCENE != "mountain" else 8) if not R38 else 8):
                half = max(2, int((int(pw) * 0.32) * (1.0 - (dy - 8) / 24.0)))
                for X in range(mid_ - half, mid_ + half):
                    if 0 <= X < CW and 0 <= y0 + dy < H:
                        t = (X - (mid_ - half)) / max(1.0, 2.0 * half)
                        out[y0 + dy, X, :3] = c_("4a577f") if t < 0.25 else (c_("394572") if t < 0.7 else c_("222b54"))
                        out[y0 + dy, X, 3] = 255
        else:
            posts_: list = []
            for ex in (lx + 5, lx + int(pw) - 6):  # stilts down to the first ground below (up to 150 px; R38 Run 39: 330): two beams 4 px apart with rungs, lashed at the top
                if not (3 <= ex < CW - 3):
                    continue
                col = al[min(H - 1, y0 + 12):, ex]
                gy = int(np.argmax(col)) + y0 + 12 if col.any() else None
                if not gy or gy - y0 > (330 if R38 else 150):
                    continue  # no ground within reach: stilts to nowhere would float; the jutting rock below takes the board
                yb = gy
                posts_.append((ex, yb))
                if R38 and R41_NATURAL and SCENE in ("trail", "ridge", "falls"):
                    _sky_post(out, ex, y0 + 8, yb)  # Run 41 A: a stone pillar or a dead tree (the Falls: an ice pillar)
                    continue
                if R38:  # R38: one post 5 px wide (lit left, dark right), a lashing at the board and a snow mound at its foot
                    for Y in range(y0 + 8, yb):
                        out[Y, ex - 2:ex + 3, :3] = np.array([wood_a, wood_a, wood_c, wood_b, wood_b], dtype=np.uint8)
                        out[Y, ex - 2:ex + 3, 3] = 255
                    for X in range(ex - 6, ex + 7):
                        for k in range(0, 3 - abs(X - ex) // 3):
                            if 0 <= X < CW and 0 <= yb - k < H:
                                out[yb - k, X, :3] = LIP if k == 2 - abs(X - ex) // 3 else LIP2
                                out[yb - k, X, 3] = 255
                    for Y in (y0 + 10, y0 + 11, y0 + 12):
                        out[Y, ex - 3:ex + 4, :3] = rope
                        out[Y, ex - 3:ex + 4, 3] = 255
                    continue
                for Y in range(y0 + 8, yb):
                    out[Y, ex - 2, :3] = wood_a
                    out[Y, ex + 1, :3] = wood_b
                    out[Y, ex - 2, 3] = out[Y, ex + 1, 3] = 255
                    if (Y - y0) % 22 == 10:
                        out[Y, ex - 2:ex + 2, :3] = wood_c
                        out[Y, ex - 2:ex + 2, 3] = 255
                for Y in (y0 + 10, y0 + 11):
                    out[Y, ex - 3:ex + 3, :3] = rope
                    out[Y, ex - 3:ex + 3, 3] = 255
            if R38 and len(posts_) == 1:  # Run 39 XW: one post only (the other end has no ground below): a brace from the post up to the free end, so the board is held at both ends
                pex = posts_[0][0]
                free = lx + 1 if pex > lx + int(pw) // 2 else lx + int(pw) - 2
                fy0 = min(posts_[0][1] - 4, y0 + 8 + 46)
                _sky_brace(out, pex, fy0, free, y0 + 8)
        for x in range(max(0, lx), min(CW, lx + int(pw))):
            e = min(x - lx, lx + int(pw) - 1 - x)
            ty = y0 + (1 if e < 1 else 0)
            out[ty, x, :3] = LIP
            out[ty + 1, x, :3] = LIP2
            out[ty + 2, x, :3] = SNOW[0] if (x + ty) % 5 else LIP2
            for k in range(3, 8):
                out[ty + k, x, :3] = wood_a if k < 5 else (wood_c if (x // 5) % 3 else wood_b)
            out[ty + 7, x, :3] = wood_b
            out[ty:ty + 8, x, 3] = 255
            if (x - lx) % 12 == 5 and e > 3:  # icicles under the board
                for k in range(8, 8 + 3 + (x * 7) % 8):
                    out[ty + k, x, :3] = rope if k < 11 else SNOW[0]
                    out[ty + k, x, 3] = 255


_CAIRNS: list | None = None


def cairn_pieces() -> list:
    """The PixelLab cairns (art/wip/r37a/pl/cairn_b, cairn_c), graded to the play band's values (the play layer is the brightest plane)."""
    global _CAIRNS
    if R43_VARY and (ROOT / "art" / "wip" / "r43a" / "props" / "wallcairn_0.png").exists():  # Run 43 A N4: a hand-piled stacked-stone cairn (PixelLab) replaces the dome
        if _CAIRNS is None or len(_CAIRNS) != 1 or _CAIRNS[0].shape[0] != 60:
            _CAIRNS = [np.array(Image.open(ROOT / "art" / "wip" / "r43a" / "props" / "wallcairn_0.png").convert("RGBA"))]
        return _CAIRNS
    if _CAIRNS is None:
        from snowkit import grade, load, Pal, _names
        pal = Pal(_names("belltower", 1, 10) + _names("dream", 3, 5))
        _CAIRNS = [np.array(grade(load(n), haze=0.0, lscale=0.7, loff=-6, chroma=0.6, push_ab=(2.0, -7.0), pal=pal)) for n in ("cairn_c",)]
    return _CAIRNS


def paint_walls(out: np.ndarray, walls, x0: int, rnd: random.Random) -> None:
    """Solid blocks (36 x 48 cairns / lee shelters): a PixelLab cairn, bottom on the block's bottom, centred; a block that is not cairn-sized (the S4 cart, the Ichor pocket's walls)
    is drawn as a rock face."""
    pcs = cairn_pieces()
    for wx, wy, ww, wh in walls:
        lx0, y1 = int(wx - x0), int(wy - TOP + wh)
        if 24 <= ww <= 60 and 32 <= wh <= 70:
            a = pcs[int(wx * 7 + wy) % len(pcs)]
            ph, pw = a.shape[:2]
            ox = lx0 + int(ww) // 2 - pw // 2
            oy = y1 - ph + 2
            for yy in range(ph):
                for xx in range(pw):
                    X, Y = ox + xx, oy + yy
                    if 0 <= X < CW and 0 <= Y < H and a[yy, xx, 3] > 0:
                        out[Y, X] = a[yy, xx]
        else:  # not a cairn (the S4 cart, a rock wall): a snow-draped mound with a rounded top
            for xx in range(int(lx0), int(lx0 + ww)):
                u = (xx - lx0 + 0.5) / max(1.0, ww)
                cap = int(wh * (0.5 + 0.5 * math.sqrt(max(0.0, 1.0 - (2 * u - 1) ** 2))) ** 0.8)
                for yy in range(int(y1 - cap), int(y1)):
                    if 0 <= xx < CW and 0 <= yy < H:
                        k = yy - int(y1 - cap)
                        out[yy, xx, :3] = LIP if k == 0 else (LIP2 if k < 3 else (SNOW[1] if k < 10 else SNOW[2]))
                        out[yy, xx, 3] = 255


HUTS = {"ridge": [("hut_a", 900, 250)]}  # scene -> [(piece, world x, world y of the piece's lit window cluster)]


def hut_piece(name: str) -> np.ndarray:
    from snowkit import grade, load, Pal, _names
    import ridge_bands as R
    g = grade(load(name), haze=0.0, lscale=0.9, loff=-4, chroma=1.0, push_ab=(0.0, -2.0), pal=Pal(_names("belltower", 1, 9) + ["gate_08", "gate_09", "gate_10", "ichor_1", "ichor_2", "belltower_12", "belltower_13", "dream_03", "dream_04"]), warm_keep=1.0).crop((24, 6, 152, 110))
    return np.array(R.vignette(g, 10))


def paint_huts(out: np.ndarray, scene: str, x0: int) -> None:
    """The waystation's hut (S4): the PixelLab hut cut by an ellipse, set so the centroid of its warm (lit window) pixels lands on the data's `window` light (world x, y)."""
    for name, wx, wy in HUTS.get(scene, []):
        a = hut_piece(name)
        warm = (a[..., 3] > 0) & (a[..., 0].astype(int) - a[..., 2].astype(int) > 30)
        if not warm.any():
            continue
        ys, xs = np.nonzero(warm)
        ox = int(wx - x0 - xs.mean())
        bottom = int(np.nonzero(a[..., 3] > 0)[0].max())
        oy = int(321 - TOP - bottom)  # the hut stands on the walk line (y 320); its lit windows then sit ~25 px above it (config r37a_light.kinds.window.dy puts the pool there)
        for yy in range(a.shape[0]):
            for xx in range(a.shape[1]):
                X, Y = ox + xx, oy + yy
                if 0 <= X < CW and 0 <= Y < H and a[yy, xx, 3] > 0:
                    out[Y, X] = a[yy, xx]


def read_export(scene_path: Path, key: str, kind: str) -> list:
    """An exported array of a chunk scene (W's snow_chunk.gd): kind 'poly' = Array[PackedVector2Array], 'rect' = Array[Rect2]; chunk-local coordinates."""
    import re
    txt = scene_path.read_text(encoding="utf-8")
    m = re.search(key + r" = Array\[(?:PackedVector2Array|Rect2)\]\(\[(.*)\]\)", txt)
    if not m or not m.group(1).strip():
        return []
    body = m.group(1)
    if kind == "poly":
        out = []
        for g in re.findall(r"PackedVector2Array\(([^)]*)\)", body):
            v = [float(t) for t in g.split(",")]
            out.append([[v[i], v[i + 1]] for i in range(0, len(v) - 1, 2)])
        return out
    return [[float(t) for t in g.split(",")] for g in re.findall(r"Rect2\(([^)]*)\)", body)]


_ALL: list = []


def snap_stray(out: np.ndarray) -> np.ndarray:
    """Any opaque pixel whose colour is not in the master / extended palette (a shading multiply that slipped through) snaps to the nearest palette colour: the play pictures are palette-true by construction."""
    import json as _j
    from snowkit import Pal
    if not _ALL:
        pj = _j.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
        names = [e["name"] for e in pj["extended"]]
        _ALL.append((Pal(names), {tuple(int(h_.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for h_ in [e["hex"] for e in pj["extended"]]}))
    pal, have = _ALL[0]
    m = out[..., 3] > 0
    flat = out[..., :3].reshape(-1, 3)
    key = (flat[:, 0].astype(np.int64) << 16) | (flat[:, 1].astype(np.int64) << 8) | flat[:, 2].astype(np.int64)
    hk = np.array(sorted({(r << 16) | (g << 8) | b for r, g, b in have}), dtype=np.int64)
    bad = m.reshape(-1) & ~np.isin(key, hk)
    if bad.any():
        o = out.copy()
        fl = o[..., :3].reshape(-1, 3)
        fl[bad] = pal.snap(fl[bad].astype(np.float32))
        return o
    return out


_RUINS: dict = {}
RUIN_LOG: list = []
SUPPORT_LOG: list = []
RUIN_STEP = 400  # px between ruin spots
RUIN_KINDS = ("cairn", "fall", "tall", "bury", "colon", "cairn", "gate", "fall", "lean", "cairn", "tall", "colon", "bury", "fall")  # the cycle along the trail (a gate: once in 14 stops = once per 5600 px; the tall ones are 100+ px)


def ruin_pieces() -> dict:
    """Run 43 A N5/N4: the kept PixelLab ruins (art/wip/r43a/props/<kind>_<n>.png: create_image_pro, our dusk-snow palette): fallen columns, snow-buried column tops, leaning pillars, a half gateway, cairns."""
    if not _RUINS:
        d = ROOT / "art" / "wip" / "r43a" / "props"
        for kind in ("fall", "bury", "lean", "gate", "cairn", "tall", "colon"):
            _RUINS[kind] = [np.array(Image.open(f).convert("RGBA")) for f in sorted(d.glob(kind + "_*.png"))]
    return _RUINS


def paint_ruins(out: np.ndarray, ground_al: np.ndarray, plats, walls, data: dict, scene: str, x0: int) -> None:
    """Run 43 A N5: the trail is not a clean road: every ~560 px a ruin stands on the first flat stretch (spots are a deterministic grid with jitter): a fallen column in three drums, the top of a column
    in a drift, a leaning pillar, a half gateway with its lintel slumped, a hand-piled cairn. Drawn only into EMPTY pixels (the foot sinks into the snow), never near a plank, an item, a light or a pit's lip."""
    pcs = ruin_pieces()
    if not pcs.get("cairn"):
        return
    avoid = []
    for px_, py_, pw_ in [(p[0], p[1], p[2]) for p in plats]:
        avoid.append((px_ - 46, px_ + pw_ + 46))
    for wx_, wy_, ww_, wh_ in walls:
        avoid.append((wx_ - 40, wx_ + ww_ + 40))
    for it in data.get("items", []):
        if "x" in it:
            avoid.append((it["x"] - x0 - 90, it["x"] - x0 + 90))
    for lg in data.get("lights", []):
        if isinstance(lg, dict) and "x" in lg:
            avoid.append((lg["x"] - x0 - 80, lg["x"] - x0 + 80))
    for cp in data.get("checkpoints", []):
        if isinstance(cp, dict) and "x" in cp:
            avoid.append((cp["x"] - x0 - 100, cp["x"] - x0 + 100))
    lo_world = 2700 if scene == "ridge" else 400  # the Waystation (S4) is the breather: no ruins there
    k0 = (x0 - 120) // RUIN_STEP
    for k in range(max(0, k0), (x0 + CW + 120) // RUIN_STEP + 2):
        kind = RUIN_KINDS[k % len(RUIN_KINDS)]
        lst = pcs.get(kind) or pcs["cairn"]
        a = lst[int((_h1(k, 31) * 0.5 + 0.5) * 1000) % len(lst)]
        ph, pw = a.shape[:2]
        wx = int(k * RUIN_STEP + 120 + (_h1(k, 29) * 0.5 + 0.5) * 160)
        if not (x0 <= wx < x0 + CW):
            continue  # the chunk that holds the spot owns it (no second copy in the next chunk)
        placed = False
        for dx in (0, 40, -40, 80, -80, 120, -120, 160, -160, 200, -200, 260, -260):
            cx = wx + dx - x0
            lx = cx - pw // 2
            if wx + dx < lo_world or lx < 6 or lx + pw > CW - 6:
                continue
            if any(a_ - 8 < cx < b_ + 8 or (lx < b_ and lx + pw > a_) for a_, b_ in avoid):
                continue
            cols = ground_al[:, max(0, lx):lx + pw]
            if cols.shape[1] < pw or not cols.any(axis=0).all():
                continue
            tops = np.argmax(cols, axis=0)
            if int(tops.max()) - int(tops.min()) > 10:
                continue
            top = int(tops.max())
            if top < ph + 4 or ground_al[max(0, int(tops.min()) - ph - 4):int(tops.min()), max(0, lx):lx + pw].any():
                continue  # a ceiling or a higher ledge right over it
            oy = top + 3 - ph
            for yy in range(ph):
                for xx in range(pw):
                    X, Y = lx + xx, oy + yy
                    if a[yy, xx, 3] > 0 and 0 <= X < CW and 0 <= Y < H and out[Y, X, 3] == 0:
                        out[Y, X] = a[yy, xx]
            placed = True
            RUIN_LOG.append((kind, wx + dx))
            break
        if not placed:
            RUIN_LOG.append((kind + "-skipped", wx))


def main() -> None:
    global TOP, H, SCENE
    scene = sys.argv[1]
    SCENE = scene
    apply_scene_palette()
    only = [int(a) for a in sys.argv[2:]]
    droot = Path(os.environ.get("SNOW_DATA_ROOT", str(ROOT)))  # W's worktree when his scene is not merged yet (read-only)
    dname = os.environ.get("SNOW_DATA_NAME", scene)  # Run 38 W: "trail_r38" paints the shaped layout (chunk ids trail_r38_N) into the same scene folder
    data = json.loads((droot / "data" / "snow" / f"{dname}.json").read_text(encoding="utf-8"))
    TOP = int(data.get("top", -360))
    H = int(data.get("bottom", 360)) - TOP
    outdir = OUT / scene / "play"
    outdir.mkdir(parents=True, exist_ok=True)
    n = 0
    for i, c in enumerate(data["chunks"]):
        if only and i not in only:
            continue
        x0 = int(c["x0"])
        y0 = int(c.get("y0", 0))
        sp = droot / c["path"].replace("res://", "")
        rnd = random.Random(3700 + i)
        ground = []
        for j in (i - 1, i, i + 1):
            if 0 <= j < len(data["chunks"]):
                gj = read_export(droot / data["chunks"][j]["path"].replace("res://", ""), "ground", "poly")
                off = int(data["chunks"][j]["x0"]) - x0
                ground += [[[px + off, py] for px, py in poly] for poly in gj]
        walls = read_export(sp, "walls", "rect")
        plats = read_export(sp, "platforms", "rect")
        ice = read_export(sp, "ice_walls", "rect")
        out, _ = paint_ground(ground, x0 * 0, rnd, x0)
        _STAGE_YS.clear()
        _STAGE_YS.update(int(v) for v in data.get("stages", []))
        _EXTRA_SOLID[:] = [list(r) for r in walls] + [list(r) for r in ice] + [[p[0], p[1], p[2], 8] for p in plats]
        global _CHUNK_X0
        _CHUNK_X0 = x0
        ground_al = out[..., 3] > 0
        paint_plats(out, [[p[0], p[1], p[2]] for p in plats], 0)
        paint_walls(out, walls, 0, rnd)
        if R43_VARY and R38 and scene in ("trail", "ridge"):
            paint_ruins(out, ground_al, plats, walls, data, scene, x0)
        if R38 and scene == "trail":
            paint_ring_lines(out, data, x0)
        if R38 and scene == "falls":
            paint_single_rings(out, data, x0)
        paint_ice(out, ice)
        paint_huts(out, scene, x0)
        if scene == "join":
            paint_ash(out, x0)
        out = snap_stray(out)
        Image.fromarray(out).save(outdir / (str(c["id"]) + ".png"), optimize=True)
        # the rim picture: the lip (the first 3 opaque rows under every top edge): the aurora's light lands on the snow's TOP planes
        al = out[..., 3] > 0
        up = np.zeros_like(al)
        up[1:] = al[:-1]
        edge = al & ~up
        rim = edge.copy()
        for k in (1, 2):
            sh = np.zeros_like(edge)
            sh[k:] = edge[:-k]
            rim |= sh & al
        # aurora light cannot reach a surface that has a roof over it (the lower path under the ribbon): a top edge with any solid within 170 px above it in its column is dark
        cs = np.cumsum(al.astype(np.int32), axis=0)
        prev = np.zeros_like(cs)
        prev[1:] = cs[:-1]
        far_ = np.zeros_like(cs)
        far_[171:] = cs[:-171]
        roof_edge = edge & ((prev - far_) > 0)
        roofed = roof_edge.copy()
        for k in (1, 2):
            sh = np.zeros_like(roof_edge)
            sh[k:] = roof_edge[:-k]
            roofed |= sh
        r = np.zeros(out.shape, dtype=np.uint8)
        r[rim & ~roofed] = (255, 255, 255, 255)
        (OUT / scene / "play_rim").mkdir(parents=True, exist_ok=True)
        Image.fromarray(r).save(OUT / scene / "play_rim" / (str(c["id"]) + ".png"), optimize=True)
        n += 1
    print("play art:", n, "chunks ->", outdir)
    if RUIN_LOG:
        print("ruins:", RUIN_LOG)
        if not only:  # Run 43 A: the placed ruins as data (tests; lane L can sit a lantern or smoke on one)
            (droot / "data" / "snow" / f"ruins_r43_{scene}.json").write_text(json.dumps({"_about": "Run 43 A N5: written by tools/r37a/snow_play.py (paint_ruins): world x of every ruin placed on the play band, kind = fall | bury | lean | gate | cairn", "placed": [[k, int(x)] for k, x in RUIN_LOG if not k.endswith("-skipped")], "supports": [[int(x), k] for x, k in SUPPORT_LOG]}, indent=1), encoding="utf-8")


_ICE: list = []


def _ice_curtain():
    """The Falls' frozen waterfall curtain as palette-true pixels (rows 0..360 of wall_b's left curtain), graded for the play plane (clearer than the back wall)."""
    if not _ICE:
        try:
            from snowkit import Pal, _names, grade, load
            g = grade(load("wall_b"), fog="3b666a", haze=0.05, lscale=0.95, loff=8, chroma=1.0, push_ab=(0.0, -4.0), pal=Pal(_names("belltower", 3, 9) + _names("hollow", 3, 7) + _names("dream", 3, 4)), warm_keep=0.5)
            _ICE.append(np.array(g.convert("RGBA")))
        except Exception:
            _ICE.append(None)
    return _ICE[0]


def paint_ice(out: np.ndarray, rects) -> None:
    """The Falls' ice_walls: a FROZEN WATERFALL: a curtain of ice of vertical flutes (3-5 px), blue-green deep inside, paler toward the middle (a cylinder), frozen ripples (curved pale bands every
    18-30 px), a few gleams (short 1 px diagonals), dark rock edges with snow lumps, an ice mound where it landed and icicle tips under its lip; a snow cap and a stippled cold glow along its lit edge."""
    deep, mid, lit, sheen = c_("21434d"), c_("2c545b"), c_("3b666a"), c_("507a76")
    for rx, ry, rw, rh in rects:
        x0, x1 = int(rx), int(rx + rw)
        y0, y1 = int(ry - TOP), int(ry - TOP + rh)
        rnd = random.Random(int(rx) * 13 + int(ry))
        pic = _ice_curtain()
        if pic is not None:  # the frozen waterfall picture (PixelLab wall_b, graded): a 60 px strip of one curtain, stacked down the wall with mirrored repeats and a Bayer seam
            base_x = 40 + (int(rx) * 7) % 70
            for xx in range(x0, x1):
                cx = base_x + (xx - x0) % (pic.shape[1] - base_x - 1)
                for yy in range(y0, min(y1, H)):
                    r = yy - y0
                    sec, rr = divmod(r, 300)
                    src = rr if sec % 2 == 0 else 299 - rr
                    out[yy, xx, :3] = pic[src + 20, cx, :3]
                    out[yy, xx, 3] = 255
            flutes = []
            x = x1
        else:
            flutes = []
            x = x0
        while x < x1:
            wd = rnd.randint(3, 5)
            flutes.append((x, wd, rnd.randint(0, 2)))
            x += wd
        for (fx, fw, tone) in flutes:
            u = ((fx + fw / 2.0) - x0) / float(max(1, x1 - x0))
            cyl = 1.0 - abs(2 * u - 1)  # 1 in the middle of the curtain
            for xx in range(fx, min(fx + fw, x1)):
                for yy in range(y0, min(y1, H)):
                    t = (yy - y0) / float(max(1, y1 - y0))
                    k = min(3, int(cyl * 2.4 + tone * 0.35 + (1.0 - t) * 0.9 - 0.3))  # paler in the middle and toward the top
                    col = (deep, mid, lit, sheen)[max(0, k)]
                    if xx == fx and fw >= 4:
                        col = (deep, mid, lit, sheen)[max(0, k - 1)]  # the groove between two flutes
                    # frozen ripples: a curved pale band every ~24 rows
                    rip = (yy + int(3 * math.sin(xx / 3.0 + tone))) % (18 + 6 * (tone + 1)) in (0, 1)
                    if rip and cyl > 0.15:
                        col = sheen if k >= 2 else lit
                    out[yy, xx, :3] = col
                    out[yy, xx, 3] = 255
        for _ in range(max(3, int(rh / 70))):  # gleams: short 1 px diagonals in the pale ice
            gx = rnd.randint(x0 + 6, x1 - 10)
            gy = rnd.randint(y0 + 10, y1 - 30)
            for j in range(rnd.randint(5, 11)):
                if 0 <= gy + j < H and x0 <= gx + j // 2 < x1:
                    out[gy + j, gx + j // 2, :3] = c_("8f8aa0")
        for yy in range(y0, min(y1, H)):  # the rock edges (dark, 2-3 px) with snow lumps
            for k in range(3):
                for xx in (x0 + k, x1 - 1 - k):
                    out[yy, xx, :3] = c_("131833") if k < 2 else c_("222b54")
                    out[yy, xx, 3] = 255
        for xx in range(x0 - 3, x1 + 3):  # the snow cap and the ice shelf at its top
            for k in range(5):
                if 0 <= y0 - 1 + k < H and 0 <= xx < CW:
                    out[y0 - 1 + k, xx, :3] = c_("8f8aa0") if k < 2 else c_("767f9e")
                    out[y0 - 1 + k, xx, 3] = 255
        for xx in range(x0, x1):  # icicle tips under the cap
            if (xx * 7) % 5 == 0:
                for k in range(5, 5 + 4 + (xx * 3) % 9):
                    if y0 - 1 + k < H:
                        out[y0 - 1 + k, xx, :3] = c_("8f8aa0") if k < 9 else c_("5e6a90")
                        out[y0 - 1 + k, xx, 3] = 255
        foot = y1
        if R38 and SCENE == "falls":  # Run 40 A (the lead, 1x: "the short frozen-fall walls end in mid-air on a teal basin, floating"): the fall runs on as icicle strands to the
            # ledge or shelf below (paint only: he walks in under it as before) and the mound sits on that surface, not 50 px over it
            cxm = (x0 + x1) // 2
            g = None
            for yy in range(y1, min(H, y1 + 96)):
                if 0 <= cxm < CW and out[yy, cxm, 3] > 0:
                    g = yy
                    break
            if g is not None and g > y1 + 4:
                srnd = random.Random(int(rx) * 31 + int(ry) * 7)
                xx = x0 + 2
                while xx < x1 - 2:
                    reach = g - y1
                    ln = reach if srnd.random() < 0.45 else int(reach * srnd.uniform(0.35, 0.85))
                    wd = 2 if srnd.random() < 0.5 else 1
                    for k in range(ln):
                        yy = y1 + k
                        t = k / float(max(1, ln))
                        for dx in range(wd):
                            X = xx + dx
                            if 0 <= yy < H and 0 <= X < CW:
                                out[yy, X, :3] = c_("507a76") if (dx == 0 and t < 0.6) else (c_("3b666a") if t < 0.85 else c_("2c545b"))
                                out[yy, X, 3] = 255
                    xx += wd + srnd.randint(2, 5)
                foot = g
        for xx in range(x0 - 9, x1 + 9):  # the ice mound where it landed: a rounded heap 9 px each side, 14 px high
            u = (xx - (x0 + x1) / 2.0) / ((x1 - x0) / 2.0 + 9.0)
            hh = int(14 * max(0.0, 1.0 - u * u) ** 0.7)
            for k in range(hh):
                yy = foot - 1 - k
                if 0 <= yy < H and 0 <= xx < CW:
                    out[yy, xx, :3] = c_("8f8aa0") if k == hh - 1 else (c_("5e6a90") if k > hh - 4 else c_("3b666a"))
                    out[yy, xx, 3] = 255


if __name__ == "__main__":
    main()
