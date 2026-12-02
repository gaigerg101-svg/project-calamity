"""Run 37 lane A (Block B item 5): RIMEFANG'S SHAFT painted (E's arena rooms/snow/boss/rimefang_arena.gd loads art/arenas/snow/boss/arena_{back,mid,emit,play,fg}.png, 960 x 900, world-fixed, from
data/bosses/rimefang_arena.json): the inside of the dead god's mountain.
  back  the cave wall: dark stone blocks (one PixelLab picture, mirror-tiled, hazed to nearly black) with dim Ichor seeping from the seams, and THE RIB: the dead god's rib embedded in the rock, arching over
        the whole arena (drawn in code, tools/r37a/rib.py, dark bone, dim amber veins)
  mid   hanging chains (the grapple chains: from their tops to their rings) and a few drips
  play  the two rock masses (stone blocks, brighter than the back wall: the play plane is the clearest), the ICE FACES on the shaft's two sides (glassy dusk-blue, lit edge), the hall floor with a snow lip,
        the hall roof's underside with icicles at E's `icicle_cols`, the ledges as ice shelves, the braziers' iron bowls, the chain rings
  emit  the braziers' flames and ember pixels (drawn unlit by E's loader), the amber seeping lines
  fg    dark rubble and stalactite tips at the corners of the view (never over the fight)
  python tools/r37a/boss_art.py
"""
from __future__ import annotations

import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rib as RIB  # noqa: E402
from snowkit import OUT, ROOT, Pal, _names, grade, hx, load  # noqa: E402

DIR = OUT / "boss"
W, H = 960, 900
AR = json.loads((ROOT / "data" / "bosses" / "rimefang_arena.json").read_text(encoding="utf-8"))
BL = (1.5, -6.0)
STONE_PAL = Pal(_names("belltower", 1, 8) + _names("dream", 2, 4) + ["ichor_1", "leather_dark", "leather_mid"])
BACK_PAL = Pal(_names("belltower", 2, 5) + ["dream_02", "dream_03", "ichor_1", "leather_dark", "leather_mid"])  # the back wall never rises above belltower_05: the play plane is the clearest
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
LOG: list[dict] = []


def note(layer: str, pieces: list[str], what: str) -> None:
    LOG.append({"asset": "boss/" + layer, "pieces": pieces, "tool": "create_image_pixen (PixelLab, 1 generation each) + code, snapped by tools/r37a/snowkit.py", "note": what})


def lift_blacks(a: np.ndarray, floor_hex: str = "1a2142", alt_hex: str = "222b54") -> np.ndarray:
    """No pitch black: a pixel darker than luma 26 becomes belltower_03 / 04 (a Bayer mix), so a mirrored picture's dark vignettes never meet in a black diamond."""
    lum = 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]
    ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    dark = (lum < 26) & (a[..., 3] > 0)
    pick = BAY[ys % 4, xs % 4] < 0.5
    a[dark & pick, :3] = hx(floor_hex).astype(np.uint8)
    a[dark & ~pick, :3] = hx(alt_hex).astype(np.uint8)
    return a


def mirror_tile(pic: Image.Image, w: int, h: int) -> np.ndarray:
    a = np.array(pic.convert("RGBA"))
    out = np.zeros((h, w, 4), dtype=np.uint8)
    th, tw = a.shape[:2]
    for j, y in enumerate(range(0, h, th)):
        for i, x in enumerate(range(0, w, tw)):
            t = a
            if i % 2:
                t = t[:, ::-1]
            if j % 2:
                t = t[::-1]
            hh, ww = min(th, h - y), min(tw, w - x)
            out[y:y + hh, x:x + ww] = t[:hh, :ww]
    return out


def solids_mask() -> np.ndarray:
    m = np.zeros((H, W), dtype=bool)
    for x, y, w, h in AR["solids"]:
        x0, y0, x1, y1 = max(0, int(x)), max(0, int(y)), min(W, int(x + w)), min(H, int(y + h))
        if x1 > x0 and y1 > y0:
            m[y0:y1, x0:x1] = True
    return m


LADDER = ["0d1024", "131833", "1a2142", "222b54", "2c3764", "394572", "4a577f", "5e6a90", "767f9e", "8f8aa0"]
SHAFT_PAL = Pal(_names("belltower", 1, 8) + ["ichor_1", "leather_dark"])
HALL_PAL = Pal(_names("belltower", 1, 6) + ["leather_dark", "leather_mid"])
CLIFF_PAL = Pal(_names("belltower", 1, 9) + _names("dream", 2, 4) + ["ichor_1", "leather_dark"])
BONE = [hx(c).astype(np.uint8) for c in ("383345", "4b4357", "75646f", "8d7578", "a58983")]  # gate_04 / 05 / 07 / 08 / 09: a warm mauve-grey bone, never above luma 146 (the back stays under the play plane)


def vnoise1(n: int, cell: int, seed: int) -> np.ndarray:
    r = np.random.RandomState(seed)
    k = r.rand(n // cell + 3)
    x = np.arange(n) / float(cell)
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return k[i] * (1 - f) + k[i + 1] * f


def fade_down(a: np.ndarray, f: np.ndarray, pal: Pal) -> np.ndarray:
    """Multiply the picture's light by f (0..1, per pixel) in 6 Bayer-dithered steps and snap to the band palette: the shaft fades up into blackness without a gradient."""
    h, w = a.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    q = np.clip(f, 0, 1) * 5.0
    lo = np.floor(q)
    up = (q - lo) > BAY[ys % 4, xs % 4]
    lev = (lo + up) / 5.0
    px = a[..., :3].astype(np.float32) * lev[..., None]
    return pal.snap(np.clip(px, 0, 255))


def bone_arc(out: np.ndarray, ctrl, r0: float, r1: float, seed: int, broken: bool = True) -> None:
    """THE RIB: a swept bone: a thick base with a knuckle bulb, tapering to a BROKEN end; 5 flat steps lit from the upper left (violet-grey shade, warm bone light), growth rings across the bone, porous pits
    near the end, a broken (spongy) end with an amber marrow core, an ice glaze along the lit crest (stippled, never a line) and ice drips under the arch. Drawn into `out` (RGBA) where it covers."""
    rnd = np.random.RandomState(seed)
    P0, P1, P2, P3 = ctrl
    n = 1200
    ts = np.linspace(0, 1, n)
    pts = np.array([RIB.bez(P0, P1, P2, P3, t) for t in ts], dtype=np.float32)
    tg = np.gradient(pts, axis=0)
    tg /= np.linalg.norm(tg, axis=1, keepdims=True) + 1e-6
    rad = r0 + (r1 - r0) * ts ** 0.8
    rad = rad * (1.0 + 0.55 * np.exp(-((ts - 0.04) / 0.035) ** 2) + 0.25 * np.exp(-((ts - 0.16) / 0.02) ** 2))  # the knuckle and a smaller swelling
    h, w = out.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    best = np.full((h, w), 1e9, dtype=np.float32)
    idx = np.zeros((h, w), dtype=np.int32)
    for i in range(0, n, 2):
        d = np.hypot(xs - pts[i, 0], ys - pts[i, 1])
        m = d < best
        best = np.where(m, d, best)
        idx = np.where(m, i, idx)
    r = rad[idx]
    cover = (best <= r) & (ts[idx] < (0.995 if broken else 1.0))
    nrm = np.stack([-tg[idx, 1], tg[idx, 0]], -1)
    side = ((xs - pts[idx, 0]) * nrm[..., 0] + (ys - pts[idx, 1]) * nrm[..., 1]) / np.maximum(r, 1)  # -1..1 across the bone
    light = np.array([-0.62, -0.78], dtype=np.float32)
    ndl = nrm[..., 0] * light[0] + nrm[..., 1] * light[1]
    v = 0.5 + 0.5 * side * np.sign(ndl) * np.minimum(1.0, np.abs(ndl) * 1.6)  # 0 = shaded edge .. 1 = lit crest
    v = np.clip(v + 0.12 * (np.sin(ts[idx] * 120.0) > 0.92), 0, 1)
    groove = cover & ((np.floor(side * 3.2 + 8.0).astype(int) % 4) == 0) & (ts[idx] > 0.12) & (rnd.rand(h, w) < 0.8)
    v = np.where(groove, v * 0.55, v)
    step = np.clip((v * 4.4).astype(int), 0, 3)
    step = np.where(cover & (v > 0.93) & (rnd.rand(h, w) < 0.12), 4, step)
    col = np.array(BONE)[step]
    out[cover, :3] = col[cover]
    out[cover, 3] = 255
    # growth rings: dark bands across the bone every ~46 px along it, broken
    ring = cover & (np.abs(((idx * 1.0) % 66) - 33) < 1.2) & ((xs + ys) % 3 != 0)
    out[ring, :3] = BONE[0]
    # pores: dark pits clustered near the broken end (t > 0.8) and the knuckle
    pores = cover & (rnd.rand(h, w) < np.where((ts[idx] > 0.78) | (ts[idx] < 0.08), 0.07, 0.008)) & (side > -0.8)
    out[pores, :3] = BONE[0]
    # the ice glaze: stippled along the lit crest, gaps by Bayer
    crest = cover & (v > 0.86) & (BAY[ys % 4, xs % 4] < 0.55)
    out[crest, :3] = hx("8f8aa0").astype(np.uint8)
    # the broken end: a JAGGED cut (a zigzag line across the bone, 3-6 px teeth, a few splinters standing out), the cross-section spongy (cells of bone struts round dark pits) round an irregular amber marrow pocket
    ie = int(0.985 * (n - 1))
    e = pts[ie]
    ex, ey = float(e[0]), float(e[1])
    tx_, ty_ = float(tg[ie][0]), float(tg[ie][1])
    nx_, ny_ = -ty_, tx_
    rr = float(rad[ie])
    for yy in range(int(ey - rr - 14), int(ey + rr + 15)):
        for xx in range(int(ex - rr - 14), int(ex + rr + 15)):
            if not (0 <= yy < h and 0 <= xx < w):
                continue
            along = (xx - ex) * tx_ + (yy - ey) * ty_
            across = (xx - ex) * nx_ + (yy - ey) * ny_
            if abs(across) > rr:
                continue
            tooth = 5.0 * ((int(across + 99) // 4) % 3) - 5.0 + 2.5 * math.sin(across * 0.9 + seed)  # the cut line wanders 10 px
            if along > tooth:
                # beyond the cut: only splinters (thin slivers) remain
                sl = (int(across + 99) % 9 == 0) and along < tooth + 6 + 7 * ((int(across + 99) // 9) % 3)
                if sl and abs(across) < rr * 0.9:
                    out[yy, xx, :3] = BONE[2]
                    out[yy, xx, 3] = 255
                else:
                    out[yy, xx, 3] = 0
                continue
            if along > tooth - 9:  # the broken face: spongy cells and the marrow pocket
                k = abs(across) / rr
                cell = ((xx // 3) + (yy // 3)) % 2
                if k < 0.42 and (math.sin(across * 0.7 + along * 0.4) + 0.4 * math.sin(along * 1.3)) > -0.3:
                    out[yy, xx, :3] = hx("e08a14") if rnd.rand() < 0.3 else hx("8a4410")
                elif cell == 0:
                    out[yy, xx, :3] = BONE[0]
                else:
                    out[yy, xx, :3] = BONE[2] if rnd.rand() < 0.7 else BONE[3]
                out[yy, xx, 3] = 255
    # ice drips hanging under the arch (a few threads)
    for i in range(40, n - 60, 70):
        if rnd.rand() < 0.65:
            x0, y0 = int(pts[i, 0]), int(pts[i, 1] + rad[i])
            for j in range(int(rnd.randint(8, 26))):
                if 0 <= y0 + j < h and 0 <= x0 < w:
                    out[y0 + j, x0, :3] = hx("767f9e") if j < 14 else hx("5e6a90")
                    out[y0 + j, x0, 3] = 255


def back() -> np.ndarray:
    out = np.zeros((H, W, 4), dtype=np.uint8)
    out[..., :3] = hx("131833").astype(np.uint8)
    out[..., 3] = 255
    # THE SHAFT: one tall PixelLab picture (a rock shaft with a far pale slit of light, strata, a few amber cracks) centred on the column x 340-620, graded into the band and faded up into blackness
    sh = np.array(grade(load("shaft_a"), fog="131833", haze=0.2, lscale=0.8, loff=2, chroma=0.7, push_ab=BL, pal=SHAFT_PAL, warm_keep=1.0))
    x0, y0 = 280, -80
    sy = np.arange(sh.shape[0]) + y0
    fac = np.clip((sy - 30) / 400.0, 0, 1) ** 0.85 * 0.92 + 0.08  # y 30 almost black .. y 430 full
    shf = np.zeros_like(sh)
    shf[..., :3] = fade_down(sh, np.broadcast_to(fac[:, None], sh.shape[:2]), SHAFT_PAL)
    shf[..., 3] = 255
    for yy in range(sh.shape[0]):
        Y = yy + y0
        if 0 <= Y < H:
            out[Y, x0:x0 + sh.shape[1]] = shf[yy]
    # side fall-off of the shaft picture into the black: its 40 outer columns dissolve (the column is only x 340-620; the rest sits behind the masses)
    # THE RIB across the column: from the left rock, over, to a broken end hanging near the right face
    bone_arc(out, ((300.0, 530.0), (320.0, 280.0), (505.0, 215.0), (528.0, 420.0)), 21.0, 12.0, 5)
    # THE HALL: a prison wall: arched cells with rusted bars and hanging chains (one PixelLab picture, mirrored once across the width, hazed dark), dissolving into the shaft at y 540-590
    pr = np.array(grade(load("prison_a"), fog="131833", haze=0.45, lscale=0.7, loff=1, chroma=0.7, push_ab=BL, pal=HALL_PAL, warm_keep=1.0))
    pa = pr[30:330]
    hall = np.zeros((300, 936 - 24, 4), dtype=np.uint8)
    hall[:, :640] = pa
    right = pa[:, ::-1][:, :272 + 40]
    hall[:, 640 - 40:640 - 40 + right.shape[1]] = np.where((np.arange(right.shape[1])[None, :, None] < 40) & (BAY[np.arange(300)[:, None] % 4, (np.arange(right.shape[1])[None, :] + 600) % 4][..., None] > np.arange(right.shape[1])[None, :, None] / 40.0), hall[:, 640 - 40:640 - 40 + right.shape[1]], right)
    for yy in range(300):
        Y = 560 + yy
        k = 1.0 if yy >= 50 else (yy + 1) / 50.0
        keep = BAY[Y % 4, (np.arange(hall.shape[1]) + 24) % 4] < k
        row = out[Y, 24:936]
        row[keep] = hall[yy][keep]
    out[..., 3] = 255
    note("arena_back", ["shaft_a", "prison_a", "bone arc (drawn)"], "a deep rock shaft fading to black + the embedded bone rib (broken end, marrow) + the prison hall wall")
    return out


def cliff_pieces() -> tuple[np.ndarray, np.ndarray]:
    kw = dict(fog="222b54", haze=0.08, lscale=0.9, loff=6, chroma=0.9, push_ab=BL, pal=CLIFF_PAL, warm_keep=1.0)
    return np.array(grade(load("cliff_a"), **kw)), np.array(grade(load("cliff_b"), **kw))


def stone_mass(sol: np.ndarray) -> np.ndarray:
    """Rock for the two masses (x 24-340 and 620-936, y 40-560) and the floor / frame: big carved shapes from two PixelLab cliff pictures, NOT tiled (each mass is its own crop; the right is mirrored from
    the picture's other half), with a 28-row Bayer seam between its upper and lower picture."""
    ca, cb = cliff_pieces()
    out = np.zeros((H, W, 4), dtype=np.uint8)
    def put(x0: int, y0: int, pic: np.ndarray) -> None:
        h, w = pic.shape[:2]
        out[y0:y0 + h, x0:x0 + w] = pic
    left_top = ca[:, 0:316]
    right_top = ca[:, ::-1][:, 0:316]  # the picture's right half, mirrored
    # the two masses meet their lower picture at different heights (left y 410, right y 330) so no seam runs across the column
    for (x0, top, bot, seam, r0) in ((24, left_top, cb[100:260, 0:316], 410, 100), (620, right_top[:300], cb[:, ::-1][0:260, 0:316], 340, 0)):
        put(x0, 40, top)
        nrows = 560 - seam
        src = bot if r0 == 100 else cb[:, ::-1][0:260, 0:316]
        for yy in range(nrows):
            Y = seam + yy
            k = 1.0 if yy >= 28 else (yy + 1) / 28.0
            keep = BAY[Y % 4, (np.arange(316) + x0) % 4] < k
            out[Y, x0:x0 + 316][keep] = src[min(yy, src.shape[0] - 1)][keep]
    # the floor and the frame: the lower picture's boulders and slabs, tiled by mirror only along the floor strip (y 860-940) and the ceiling / outer walls (not seen: air only above)
    from itertools import product
    flo = cb[200:300]
    for i, x in enumerate(range(-40, 1040, 640)):
        t = flo if i % 2 == 0 else flo[:, ::-1]
        xs0, xs1 = max(0, x), min(W, x + 640)
        out[860:900, xs0:xs1] = np.tile(t[:40], (1, 1, 1))[:, xs0 - x:xs1 - x]
    out[..., 3] = 255
    return out


def broken_edge(mask: np.ndarray, seed: int, keep: float = 0.55, cell: int = 9) -> np.ndarray:
    """A lit edge that is never a line: the mask's pixels kept where a 1-D value noise (cells of `cell` px along the edge) passes."""
    ys, xs = np.nonzero(mask)
    n1 = vnoise1(max(H, W) + 8, cell, seed)
    n2 = vnoise1(max(H, W) + 8, cell + 4, seed + 1)
    ok = (n1[ys] + n2[xs]) * 0.5 > (1.0 - keep)
    r = np.zeros_like(mask)
    r[ys[ok], xs[ok]] = True
    return r


def play() -> tuple[np.ndarray, np.ndarray]:
    sol = solids_mask()
    from scipy import ndimage
    tex = stone_mass(sol)
    out = np.zeros((H, W, 4), dtype=np.uint8)
    out[sol] = tex[sol]
    out[sol, 3] = 255
    d_air = ndimage.distance_transform_edt(sol)  # distance to the nearest air pixel
    ys, xs = np.mgrid[0:H, 0:W]
    rnd = np.random.RandomState(77)
    # depth: the rock darkens with distance from its faces (flat steps, Bayer seams): the faces read as the lit surface, the inside as volume
    lev = np.clip(0.84 - np.clip(d_air - 8.0, 0, 120.0) / 120.0 * 0.34, 0.42, 0.84)
    lev = np.where((ys > 512) & (ys <= 560), lev * (1.0 - 0.55 * np.clip((ys - 512) / 48.0, 0, 1)), lev)  # the roof's underside falls into shadow: no hard step to the prison wall  # never brighter than 0.84 of the picture: the hero stays the brightest
    q = lev * 5.0
    lo = np.floor(q)
    lv = (lo + (q - lo > BAY[ys % 4, xs % 4])) / 5.0
    px = out[..., :3].astype(np.float32) * lv[..., None]
    snapped = CLIFF_PAL.snap(np.clip(px, 0, 255))
    out[..., :3] = np.where(sol[..., None], snapped, 0)
    # rough faces: art lumps out of every face by 0-2 px (value noise along the face), never inward, so the hero never stands inside painted rock; the lumps take the rock's own colour
    edge_air = (~sol) & (ndimage.distance_transform_edt(~sol) <= 2.0)
    nz = (vnoise1(H, 7, 3)[:, None] + vnoise1(W, 9, 4)[None, :]) * 0.5
    lump = edge_air & (nz > 0.5) & (ys > 40) & (ys < 860)
    near = ndimage.distance_transform_edt(~sol, return_indices=True)
    iy, ix = near[1]
    for yy, xx in zip(*np.nonzero(lump)):
        out[yy, xx] = out[iy[yy, xx], ix[yy, xx]]
        out[yy, xx, :3] = hx("222b54").astype(np.uint8)
        out[yy, xx, 3] = 255
    solp = sol | lump
    # lit edges (broken, 2-3 px strokes, only on faces that look into the light: left-facing faces of the right mass, tops)
    top_edge = solp & ~np.roll(solp, 1, axis=0)
    out[broken_edge(top_edge, 11, 0.6), :3] = hx("5e6a90").astype(np.uint8)
    side_l = solp & ~np.roll(solp, 1, axis=1)  # a pixel with air to its left: the right mass's inner face
    out[broken_edge(side_l, 21, 0.4, 13), :3] = hx("4a577f").astype(np.uint8)
    # FROZEN SEEPS on the faces: vertical runs of blue-green ice 3-7 px wide and 30-150 px long (a pale core, a darker rim, a bulb at the foot), spaced irregularly, plus short drapes under the ledges
    ice = [hx(c).astype(np.uint8) for c in ("2c3764", "3b666a", "507a76", "767f9e", "8f8aa0")]
    for f in AR["ice_faces"] + AR["hall_faces"]:
        x, y0_, y1_, left = int(f["x"]), int(f["y0"]), int(f["y1"]), f["side"] == "left"
        r2 = random.Random(x * 31 + y0_)
        y = y0_ + r2.randint(0, 30)
        while y < y1_ - 20:
            wd = r2.randint(4, 10)
            ln = r2.randint(24, 90)
            for j in range(min(ln, y1_ - y)):
                wob = int(1.4 * math.sin(j / 9.0 + y))
                ww = wd if j < ln - 9 else max(1, wd - (j - (ln - 9)) // 2)
                for k in range(ww):
                    xx = (x - 1 - k - wob) if left else (x + k + wob)
                    yy = y + j
                    if 0 <= xx < W and yy < H and (sol[yy, xx] or k == 0):
                        t = k / max(1, ww - 1)
                        out[yy, xx, :3] = ice[1] if (k == 0 or k == ww - 1) else (ice[3] if (j + k) % 7 else ice[4])
                        out[yy, xx, 3] = 255
            y += ln + r2.randint(50, 170)
    # the roof's underside with icicles at E's columns (y 560, hanging into the hall): long, thin, glassy, a lit left side
    for side in ("left", "right"):
        for cx in AR["icicle_cols"][side]:
            r2 = random.Random(cx * 7)
            ln = r2.randint(18, 44)
            for j in range(ln):
                wid = 4 if j < ln * 0.3 else (3 if j < ln * 0.55 else (2 if j < ln * 0.8 else 1))
                for dx in range(-(wid // 2), wid - wid // 2):
                    xx = cx + dx
                    yy = 560 + j
                    if 0 <= xx < W and 0 <= yy < H:
                        out[yy, xx, :3] = ice[4] if dx == -(wid // 2) else (ice[3] if j < ln * 0.7 else ice[2])
                        out[yy, xx, 3] = 255
    # the ledges: E's shelves are rock tongues out of the face (rough 8 px slab, a lit top, a tapering wedge under it) with a frost cap; the hall's planks are boards hung from chains
    for px_, py_, pw, ph in AR["platforms"]:
        px_, py_, pw = int(px_), int(py_), int(pw)
        hang = py_ >= 690 and not (340 <= px_ <= 620 and py_ < 560)
        if hang or (px_ > 400 and py_ > 650):  # hall planks: boards (leather_mid/dark), hanging by chains
            for x in range(px_, px_ + pw):
                e = min(x - px_, px_ + pw - 1 - x)
                y0 = py_ + (1 if e < 1 else 0)
                out[y0, x, :3] = hx("767f9e") if x % 3 else hx("5e6a90")
                for k in range(1, 8):
                    out[y0 + k, x, :3] = hx("6b4230") if k < 4 else hx("3b221f")
                out[y0:y0 + 8, x, 3] = 255
            for ex in (px_ + 6, px_ + pw - 7):
                for yy in range(py_ - 1, 560, -1):
                    k = (py_ - yy) % 5
                    if k < 3 and not (ex > 340 and ex < 620 and yy < 560):
                        out[yy, ex:ex + 2, :3] = hx("5e6a90") if (yy // 5) % 2 else hx("394572")
                        out[yy, ex:ex + 2, 3] = 255
            continue
        for x in range(px_, px_ + pw):
            e = min(x - px_, px_ + pw - 1 - x)
            y0 = py_ + (1 if e < 2 else 0)
            out[y0, x, :3] = hx("8f8aa0") if x % 4 else hx("767f9e")
            out[y0 + 1, x, :3] = hx("5e6a90")
            for k in range(2, 8):
                out[y0 + k, x, :3] = hx("394572") if k < 5 else hx("2c3764")
            out[y0:y0 + 8, x, 3] = 255
            wedge = int(10 * (1.0 - abs((x - px_) / max(1.0, pw - 1) * 2 - 1) ** 1.2)) if pw > 20 else 0  # a rock wedge under the shelf: deepest in the middle
            for k in range(8, 8 + wedge):
                out[y0 + k, x, :3] = hx("2c3764") if k < 12 else hx("222b54")
                out[y0 + k, x, 3] = 255
            if (x - px_) % 9 == 4 and e > 3:
                for k in range(8 + wedge, 8 + wedge + 3 + (x % 5)):
                    out[y0 + k, x, :3] = hx("767f9e")
                    out[y0 + k, x, 3] = 255
    emit = np.zeros((H, W, 4), dtype=np.uint8)
    # the braziers: PixelLab iron bowl on its legs standing on the floor / the ledges; the flame goes to the emit layer
    br = grade(load("brazier_a"), haze=0.0, lscale=0.85, loff=0, chroma=1.0, push_ab=(0.0, 0.0), pal=Pal(_names("belltower", 1, 8) + ["ichor_1", "ichor_2", "belltower_12", "belltower_13", "leather_dark", "leather_mid", "gate_08"]), warm_keep=1.0)
    ba = np.array(br)
    warm = (ba[..., 3] > 0) & (ba[..., 0].astype(int) - ba[..., 2].astype(int) > 40)
    for bx, by in AR["braziers"]:
        ox, oy = int(bx - ba.shape[1] // 2), int(by - ba.shape[0] + 2)
        for yy in range(ba.shape[0]):
            for xx in range(ba.shape[1]):
                X, Y = ox + xx, oy + yy
                if ba[yy, xx, 3] > 0 and 0 <= X < W and 0 <= Y < H:
                    if warm[yy, xx]:
                        emit[Y, X] = ba[yy, xx]
                    else:
                        out[Y, X] = ba[yy, xx]
    # the chain rings (the grapple points): a steel ring with a cold blue stud at E's ring positions (no gold)
    mid = np.zeros((H, W, 4), dtype=np.uint8)
    for ch in AR["chains"]:
        x, top = int(ch["x"]), int(ch["top"])
        rx, ry = int(ch["ring"][0]), int(ch["ring"][1])
        for y in range(top, ry - 6):  # chain links: 3 px wide, alternating 3-row links
            k = (y - top) % 6
            c = hx("394572") if k < 3 else hx("222b54")
            mid[y, x - 1:x + 2, :3] = np.where(k in (0, 3), hx("5e6a90"), c)
            mid[y, x - 1:x + 2, 3] = 255
            if k < 3:
                mid[y, x, :3] = hx("131833")
        for ang in range(0, 360, 12):
            rr = 5.0
            X = int(round(rx + rr * math.cos(math.radians(ang))))
            Y = int(round(ry + rr * math.sin(math.radians(ang))))
            out[Y, X, :3] = hx("8f8aa0")
            out[Y, X, 3] = 255
        out[ry, rx, :3] = hx("507a76") if False else hx("5e6a90")
    note("arena_play", ["cave_b", "brazier_a"], "rock masses (stone blocks), ice faces, ice ledges, roof icicles, braziers, chain rings")
    return out, emit, mid


def fg() -> np.ndarray:
    out = np.zeros((H, W, 4), dtype=np.uint8)
    rnd = random.Random(61)
    dark = [hx(c).astype(np.uint8) for c in ("0d1024", "131833", "1a2142")]
    for cx in range(8, W, 26):  # a ragged fringe of stalactite tips along the ceiling (y 40.. down 14-34 px), left and right ends only
        if 120 < cx < W - 120:
            continue
        ln = rnd.randint(14, 34)
        for j in range(ln):
            wid = max(1, 5 - j // 8)
            for dx in range(wid):
                xx, yy = cx + dx, 40 + j
                if 0 <= xx < W:
                    out[yy, xx, :3] = dark[0 if j < ln * 0.5 else 1]
                    out[yy, xx, 3] = 255
    for cx in list(range(0, 90, 6)) + list(range(W - 90, W, 6)):  # rubble at the floor's two ends
        hgt = rnd.randint(3, 14)
        for j in range(hgt):
            out[860 - j - 1, min(W - 1, cx):min(W, cx + 6), :3] = dark[min(2, j // 5)]
            out[860 - j - 1, min(W - 1, cx):min(W, cx + 6), 3] = 255
    note("arena_fg", [], "dark stalactite tips at the ends, rubble at the floor's ends")
    return out


def main() -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    layers = {"arena_back": back()}
    pl, em, mid = play()
    layers["arena_play"], layers["arena_emit"], layers["arena_mid"] = pl, em, mid
    layers["arena_fg"] = fg()
    for n, a in layers.items():
        a = a.copy()
        a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
        a[a[..., 3] == 0, :3] = 0
        Image.fromarray(a).save(DIR / (n + ".png"), optimize=True)
        print(n, a.shape)
    prov = ROOT / "art" / "kit" / "provenance.json"
    try:
        d = json.loads(prov.read_text(encoding="utf-8")) if prov.exists() else {}
    except Exception:
        d = {}
    d["snow_boss"] = LOG
    prov.write_text(json.dumps(d, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
