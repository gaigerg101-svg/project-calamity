"""Run 28 lane W: the town at dusk, 2 screens (art/arenas/town/), for lane O's town scene (rooms/story/spaces/town.tscn, StorySpace).

  python tools/r28/w_town.py [--preview]

Six layers, back to front (scroll = (plate_w - 640) / (room_w - 640), the StorySpace rule):
  sky 0.06   dusk bands with ragged edges, drawn clouds (the opening's own pieces), the dead god on the horizon (the face mountain from
             our Run 27 world still, pushed into the haze: <= 6 colours)
  far 0.25   the far rooftops with lit windows (PixelLab pixflux, our generation)
  mid 0.50   the second row of houses (PixelLab pro, ~0.5 size: they are further away), dimmer
  near 0.80  a low garden wall and two sick trees behind the street, dark
  play 1.00  the street: cobbles 3-6 px, the house fronts standing on the band's back edge (y BACK), the walk line at FLOOR (the band's
             front third), props on the walk line with contact shadows, warm window spill on the cobbles
  fg   1.40  near-black eaves and posts at the frame's top and bottom edges (8-30% of the frame)
Emissive layers (<layer>_emit.png) hold the lit windows only (ember ramp, out of the gold band). props.json in the Run 26 manifest format,
with "back_y" for the pieces that stand on the street's back edge.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r27"))
from w_kit import (ROOT, canvas, ember, fill, grade, key_corner, no_gold, paste, rgb, rng, save, stones, as_array, rim_light)  # noqa: E402

GEN = ROOT / "art" / "wip" / "r28w" / "gen"
OUT = ROOT / "art" / "arenas" / "town"
RW = 1280
H = 360
FLOOR = 320  # the walk line (feet)
BACK = 296  # the street's back edge: the house fronts stand here
FRONT = 334  # the street's front curb
SCROLL = {"sky": 0.06, "far": 0.25, "mid": 0.50, "near": 0.80, "play": 1.0, "fg": 1.40}
YARD = ["17122b", "221a3d", "31244f", "443060", "5b3d6e", "774a78", "94587a", "b0687a", "c97f6e", "dc9a64"]


def plate_w(layer: str) -> int:
    return int(round(640 + (RW - 640) * SCROLL[layer]))


def gen(name: str) -> Image.Image:
    im = Image.open(GEN / f"{name}.png").convert("RGBA")
    a = np.asarray(im).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    im = Image.fromarray(a)
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def quantize_to(a: np.ndarray, ramp: list[str]) -> None:
    """Every opaque pixel to the ramp step of its own luminance (a far layer: few colours, haze baked in)."""
    m = a[..., 3] > 0
    l = (0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]) / 255.0
    lo, hi = float(l[m].min()) if m.any() else 0.0, float(l[m].max()) if m.any() else 1.0
    t = np.clip((l - lo) / max(1e-3, hi - lo), 0, 0.999)
    idx = (t * len(ramp)).astype(int)
    cols = np.array([rgb(c) for c in ramp], dtype=np.float32)
    a[m, :3] = cols[idx[m]]


def lit_windows(a: np.ndarray, y_max: int) -> np.ndarray:
    """The warm lit-window pixels of a generated piece (orange-amber, bright): the emissive layer's pixels."""
    f = a[..., :3]
    return (f[..., 0] > 228) & (f[..., 1] > 195) & (f[..., 0] > f[..., 2] + 40) & (a[..., 3] > 0) & (np.arange(a.shape[0])[:, None] < y_max)


# ------------------------------------------------------------------------------------------------------------------------------- sky
def sky() -> np.ndarray:
    W = plate_w("sky")
    c = canvas(W, H)
    bands = ["221a3d", "2a1f47", "31244f", "3a2a58", "443060", "52366a", "5b3d6e", "694373", "774a78"]
    r = rng(281)
    y = 0
    edges = [0]
    for i in range(len(bands)):
        edges.append(int(18 + i * 26))
    for i, col in enumerate(bands):
        y0 = edges[i]
        y1 = edges[i + 1] if i + 1 < len(edges) else H
        if i == len(bands) - 1:
            y1 = H
        c[y0:y1, :, :3] = rgb(col)
        c[y0:y1, :, 3] = 255
    # ragged band edges: each boundary steps by a few px along x (long low waves), so no band is a ruled line
    for i in range(1, len(bands)):
        yb = edges[i]
        wave = (np.sin(np.arange(W) / (37.0 + i * 5)) * 2.2 + np.sin(np.arange(W) / (11.0 + i)) * 1.1 + r.normal(0, 0.4, W)).round().astype(int)
        for x in range(W):
            d = wave[x]
            if d > 0:
                c[yb:yb + d, x, :3] = rgb(bands[i - 1])
            elif d < 0:
                c[yb + d:yb, x, :3] = rgb(bands[i])
    # the dead god on the horizon: the face mountain of our world still, far and hazy (the town lives under its shoulder)
    still = Image.open(ROOT / "art" / "wip" / "r27w" / "gen" / "still_world_pro.png").convert("RGBA")
    god = as_array(still.crop((360, 70, 650, 262)))
    # cut it out of its sky: the sky is the smooth region connected to the crop's top edge (the rock is textured)
    from scipy.ndimage import label, binary_dilation
    l = 0.2126 * god[..., 0] + 0.7152 * god[..., 1] + 0.0722 * god[..., 2]
    gy_, gx_ = np.gradient(l)
    smooth = np.hypot(gx_, gy_) < 7.0
    lab, n = label(smooth)
    top = set(np.unique(lab[0])) - {0}
    sky_m = np.isin(lab, list(top))
    sky_m = binary_dilation(sky_m, iterations=1) & smooth | sky_m
    god[sky_m, 3] = 0
    # the crop's two sides: the ridge falls away in a slope into the haze (no vertical cut edge)
    gh, gw = god.shape[:2]
    for x in range(gw):
        d = min(x, gw - 1 - x)
        if d < 70:
            god[: gh - int(d * 2.2) - 8, x, 3] = 0
    lab2, n2 = label(god[..., 3] > 0)
    if n2 > 0:
        sizes = np.bincount(lab2.ravel())
        sizes[0] = 0
        god[lab2 != int(np.argmax(sizes)), 3] = 0
    quantize_to(god, ["3a2a58", "443060", "52366a", "5b3d6e", "694373"])
    gx, gy = 300, 274 - god.shape[0]
    paste(c, god, gx, gy)
    # a haze band at its foot (W14: the landmark breaks the ladder by one step: it is one step darker than the band behind it)
    fill(c, 0, 262, W, 278, rgb("5b3d6e"))
    fill(c, 0, 278, W, H, rgb("52366a"))
    # drawn clouds: the opening's own cloud pieces, recoloured to the dusk with a rose underside
    mid = np.asarray(Image.open(ROOT / "art" / "arenas" / "opening" / "r21" / "mid.png").convert("RGBA")).astype(np.float32)
    pieces = [(0, 380, 89, 44, "L"), (0, 623, 130, 71, "L")]
    spots = [(30, 20), (400, 30)]
    for (px, py, pw, ph, side), (sx, sy) in zip(pieces, spots):
        cl = mid[py:py + ph, px:px + pw].copy()
        cl = np.concatenate([cl[:, ::-1], cl], axis=1) if side == "L" else np.concatenate([cl, cl[:, ::-1]], axis=1)
        lum = (0.3 * cl[..., 0] + 0.59 * cl[..., 1] + 0.11 * cl[..., 2]) / 255.0
        lo, hi = rgb("31244f"), rgb("5b3d6e")
        cl[..., :3] = lo + (hi - lo) * np.clip(lum * 1.5, 0, 1)[..., None]
        al = cl[..., 3] > 0
        paste(c, cl, sx, sy)
    no_gold(c)
    return c


# ------------------------------------------------------------------------------------------------------------------------------- far
def far() -> tuple[np.ndarray, np.ndarray]:
    W = plate_w("far")
    c = canvas(W, H)
    roofs = as_array(key_corner(Image.open(GEN / "town_roofs.png").convert("RGBA"), tol=14))
    win = lit_windows(roofs, 200)
    keep = roofs[win].copy()
    quantize_to(roofs, ["17122b", "221a3d", "2a1f47", "31244f", "3a2a58"])
    roofs[win] = keep
    y = 284 - roofs.shape[0]
    x = 0
    k = 0
    while x < W:
        piece = roofs if k % 2 == 0 else roofs[:, ::-1]
        paste(c, piece, x, y + (6 if k % 2 else 0))
        x += piece.shape[1] - 6
        k += 1
    fill(c, 0, 284, W, H, rgb("221a3d"))
    e = canvas(W, H)  # take 2: no emissive far windows (a bright square far off read as a glyph); they stay dim embers in the picture
    f = c[..., :3]
    lw = (f[..., 0] > 150) & (f[..., 0] > f[..., 2] + 40) & (c[..., 3] > 0)
    c[lw, :3] = c[lw, :3] * 0.32  # unlit far windows (take 2)
    no_gold(c)
    return c, e


# ------------------------------------------------------------------------------------------------------------------------------- mid
def mid() -> tuple[np.ndarray, np.ndarray]:
    W = plate_w("mid")
    c = canvas(W, H)
    e = canvas(W, H)
    order = [(0, 0, False), (2, 128, True), (1, 250, False), (3, 380, False), (0, 505, True), (2, 640, False), (1, 770, True), (3, 880, True)]
    for idx, x, flip in order:
        h = as_array(gen(f"town_house_{idx}"))
        if flip:
            h = h[:, ::-1].copy()
        win = lit_windows(h, h.shape[0])
        lit = h[win].copy()
        h[..., :3] = h[..., :3] * np.array([0.42, 0.38, 0.55], dtype=np.float32) + np.array([14, 10, 30], dtype=np.float32)
        h[win] = lit * np.array([0.42, 0.3, 0.3, 1.0], dtype=np.float32)  # take 2 (the judge): a far window is a dim ember, never a bright square
        yy = 290 - h.shape[0] + (4 if idx % 2 else 0)
        paste(c, h, x, yy)
    fill(c, 0, 288, W, H, rgb("1a1622"))
    ember(e)
    no_gold(c)
    return c, e


# ------------------------------------------------------------------------------------------------------------------------------ near
def near() -> np.ndarray:
    W = plate_w("near")
    c = canvas(W, H)
    # a low garden wall behind the street, its top ragged with moss
    sid, mortar, rim = stones(W, 22, 6, 41, 0.6)
    t = rng(42).random(sid.max() + 1).astype(np.float32)
    wall = rgb("221a2e")[None, None, :] + (t[sid] - 0.5)[..., None] * np.array([10, 8, 12], dtype=np.float32)
    wall[mortar] = rgb("120f1a")
    wall[rim] += np.array([10, 8, 14], dtype=np.float32)
    c[BACK - 22:BACK, :, :3] = wall
    c[BACK - 22:BACK, :, 3] = 255
    r = rng(43)
    for x in range(W):
        d = int(r.integers(0, 3))
        if d:
            c[BACK - 22 - d:BACK - 22, x, :3] = rgb("1c2a2c")
            c[BACK - 22 - d:BACK - 22, x, 3] = 255
    for idx, x in ((1, 140), (3, 600)):
        tr = as_array(gen(f"town_tree_{idx}"))
        tr[..., :3] = tr[..., :3] * np.array([0.38, 0.34, 0.48], dtype=np.float32) + np.array([8, 6, 18], dtype=np.float32)
        paste(c, tr, x, BACK - 10 - tr.shape[0])
    no_gold(c)
    return c


# ------------------------------------------------------------------------------------------------------------------------------ play
def street_band(c: np.ndarray) -> None:
    sid, mortar, rim = stones(RW, FRONT - BACK, 4.6, 51, 0.62)
    tone = rng(52).random(sid.max() + 1).astype(np.float32)
    depth = np.linspace(0.0, 1.0, FRONT - BACK)[:, None]  # the band recedes: the back rows darker and flatter
    base = rgb("2a2434")[None, None, :] + (tone[sid] - 0.5)[..., None] * np.array([12, 10, 14], dtype=np.float32)
    base = base * (0.72 + 0.28 * depth[..., None])
    base[mortar] = rgb("120f18")
    base[rim] = base[rim] + np.array([14, 11, 18], dtype=np.float32)
    c[BACK:FRONT, :, :3] = base
    c[BACK:FRONT, :, 3] = 255
    # the curb's lit top edge and its face; the gutter below in shadow
    fill(c, 0, FRONT, RW, FRONT + 1, rgb("4a3e58"))
    fill(c, 0, FRONT + 1, RW, FRONT + 6, rgb("221c2c"))
    fill(c, 0, FRONT + 6, RW, H, rgb("120f18"))


def contact_shadow(c: np.ndarray, x0: int, x1: int, y: int) -> None:
    """A 1-2 px dark strip under a standing thing's foot (SCALE.md), dithered at its two ends."""
    for dy, pad in ((0, 1), (1, 3)):
        for x in range(x0 - 2 + pad, x1 + 2 - pad):
            if 0 <= x < RW and (dy == 0 or (x + y) % 2 == 0 or pad < x - x0 < x1 - x0 - pad):
                c[y + dy, x, :3] = c[y + dy, x, :3] * 0.45
                c[y + dy, x, 3] = 255


def spill(c: np.ndarray, x0: int, x1: int, warm: np.ndarray, rows: int = 4) -> None:
    """The light a lit window or an open door throws on the cobbles in front of it: banded, ragged ends, no oval (Run 27 street)."""
    for band, (pad, k) in enumerate(((26, 0.12), (12, 0.22))):
        for y in range(BACK, BACK + rows - band):
            jag = rng(900 + x0 * 7 + y * 13 + band)
            xa = max(0, x0 - pad + int(jag.integers(-3, 4)) + (y - BACK))
            xb = min(RW, x1 + pad + int(jag.integers(-3, 4)) - (y - BACK))
            if xb <= xa:
                continue
            fall = 1.0 - (y - BACK) / float(rows + 1)
            m = c[y, xa:xb, 3] > 0
            seg = c[y, xa:xb, :3]
            seg[m] = np.clip(seg[m] * (1 + 0.5 * k * fall) + warm * (0.45 * k * fall), 0, 255)  # lit cobbles: the stones and mortar stay


def sill_wash(c: np.ndarray, x0: int, x1: int, y0: int, warm: np.ndarray) -> None:
    """The window's light on the wall below its sill: a square, two flat steps (the wider dimmer, the narrower warmer), on the wall's own
    pixels only. Never round: the edges are straight, the bottom stepped."""
    for band, (pad, rows, k) in enumerate(((3, 12, 0.16), (1, 6, 0.26))):
        for y in range(y0 + 1, y0 + 1 + rows):
            xa, xb = max(0, x0 - pad), min(RW, x1 + pad)
            m = (c[y, xa:xb, 3] > 0) & (c[y, xa:xb, :3].sum(axis=1) > 120)
            seg = c[y, xa:xb, :3]
            seg[m] = seg[m] * (1 - k) + warm * k


def lantern_pool(c: np.ndarray, x0: int, x1: int, warm: np.ndarray) -> None:
    """The lantern's light where it lands: a wide flat banded pool on the cobbles under it (aspect > 3:1), no halo round the flame."""
    cx = (x0 + x1) // 2
    for band, (half, k) in enumerate(((34, 0.14), (18, 0.26))):
        for y in range(FLOOR - 8 + band * 3, FLOOR + 6 - band * 3):
            jag = rng(700 + cx * 3 + y * 11 + band)
            xa = max(0, cx - half + int(jag.integers(-2, 3)))
            xb = min(RW, cx + half + int(jag.integers(-2, 3)))
            m = c[y, xa:xb, 3] > 0
            seg = c[y, xa:xb, :3]
            seg[m] = np.clip(seg[m] * (1 + 1.6 * k) + warm * (0.35 * k), 0, 255)  # lit cobbles, never a flat smear


def play() -> tuple[np.ndarray, np.ndarray, list[dict]]:
    c = canvas(RW, H)
    items: list[dict] = []
    street_band(c)
    houses = as_array(gen("town_houses2"))
    # take 2 (the judge: an OVAL halo round each window): the generator's warm wall wash goes back to plaster; a square banded sill
    # wash is drawn below each window instead (sill_wash)
    f = houses[..., :3]
    halo = (np.abs(f - rgb("dc9a64")).sum(axis=2) < 30) & (houses[..., 3] > 0)
    houses[halo, :3] = rgb("c97f6e")
    hwin = lit_windows(houses, houses.shape[0] - 2)
    hlit = houses[hwin].copy()
    houses[..., :3] = houses[..., :3] * np.array([0.56, 0.52, 0.68], dtype=np.float32) + np.array([4, 2, 10], dtype=np.float32)
    houses[hwin] = hlit  # the dusk on the plaster (the windows stay warm)
    hw, hh = houses.shape[1], houses.shape[0]
    # the lead's leftover (2): the second house is not a copy: its plaster a cool grey-violet, its door and shutters another wood
    second = houses[:, ::-1].copy()
    f2 = second[..., :3]
    plaster = (f2[..., 0] > f2[..., 2] + 12) & (f2[..., 0] > 70) & (second[..., 3] > 0) & ~lit_windows(second, second.shape[0])
    lum2 = 0.2126 * f2[..., 0] + 0.7152 * f2[..., 1] + 0.0722 * f2[..., 2]
    f2[plaster] = (np.array([0.62, 0.6, 0.78], dtype=np.float32) * lum2[plaster][:, None] * 1.05 + np.array([6, 6, 18], dtype=np.float32))
    # (3) the generator's 2-px orange "eyes" in unlit windows: small warm specks on dark panes become the pane
    for arr in (houses, second):
        fa = arr[..., :3]
        warm_px = (fa[..., 0] > 120) & (fa[..., 0] > fa[..., 2] + 50) & (arr[..., 3] > 0) & ~lit_windows(arr, arr.shape[0])
        from scipy.ndimage import label as _lab, find_objects as _fo
        lb, _n = _lab(warm_px)
        for k_, sl in enumerate(_fo(lb)):
            if sl is None:
                continue
            if (sl[0].stop - sl[0].start) * (sl[1].stop - sl[1].start) <= 4:
                ys_, xs_ = sl
                around = fa[max(0, ys_.start - 1):ys_.stop + 1, max(0, xs_.start - 1):xs_.stop + 1]
                fa[sl][lb[sl] == k_ + 1] = np.array([20, 16, 30], dtype=np.float32) if around.mean() < 70 else around.reshape(-1, 3).min(axis=0)
    spots = [(-20, houses), (330, second)]
    e = canvas(RW, H)
    warm = rgb("c06a3e")
    for i, (x, h) in enumerate(spots):
        win = lit_windows(h, hh - 2)
        hc = h.copy()
        hm = hc[..., 3] > 0
        # the lead's leftover (1): the key light on the facades: the dusk sky (cool, from up-left) catches the roofs' and walls' edges that
        # face it, 1 px on the drawing's own contour (never a shape of its own)
        rim_light(hc, hm, -400.0, -600.0, np.array([143, 154, 208], dtype=np.float32), 0.55, 2400.0)
        paste(c, hc, x, BACK - hh)
        ew = np.zeros_like(h)
        ew[win] = h[win]
        paste(e, ew, x, BACK - hh)
        items.append({"id": f"houses_{i}", "piece": "gen:town_houses2", "class": "structure", "rule": "building", "layer": "play",
                      "rect": [x, BACK - hh, hw, hh], "stands": "back"})
        # the spill under each lit ground-floor window
        from scipy.ndimage import label, find_objects
        lab, _ = label(win & (np.arange(hh)[:, None] > hh - 80))
        for sl in find_objects(lab):
            if sl is None:
                continue
            if (sl[0].stop - sl[0].start) * (sl[1].stop - sl[1].start) < 12:
                continue
            spill(c, x + sl[1].start, x + sl[1].stop, warm)
            sill_wash(c, x + sl[1].start, x + sl[1].stop, BACK - hh + sl[0].stop, warm)
        # the doors: a banded pool on the cobbles in front of each (the dark door panels in the bottom rows)
        door = (h[..., 0] < 110) & (h[..., 0] > h[..., 2] + 8) & (h[..., 3] > 0) & (np.arange(hh)[:, None] > hh - 60)
        lab2, _ = label(door)
        for sl in find_objects(lab2):
            if sl is None or (sl[0].stop - sl[0].start) < 30 or (sl[1].stop - sl[1].start) < 14:
                continue
            spill(c, x + sl[1].start, x + sl[1].stop, warm * 0.8, rows=8)
    # props on the walk line (bottom row on FLOOR), each with its contact shadow
    plan = [("town_props_3", 250, "laundry", "human_trace"), ("town_props_4", 590, "barrels", "work"), ("town_props_14", 660, "firewood", "work"),
            ("town_props_0", 760, "notice", "human_trace"), ("town_props_10", 880, "lantern_post", "human_trace"),
            ("town_tree_0", 990, "sick_tree", "unsettling"), ("town_props_8", 1080, "bench", "human_trace"), ("town_props_12", 1150, "trough", "work"),
            ("town_props_6", 1190, "cart", "cluster")]
    for name, x, pid, tag in plan:
        im = as_array(gen(name))
        im[..., :3] = im[..., :3] * np.array([0.74, 0.68, 0.84], dtype=np.float32)
        if pid == "notice":
            _blank_sheets(im)
        w_, h_ = im.shape[1], im.shape[0]
        foot = BACK + 2 if pid == "sick_tree" else FLOOR  # take 2: the tree stands at the street's back edge (his feet stay clear of its roots)
        y = foot - h_
        if pid == "lantern_post":
            lw = (im[..., 0] > 150) & (im[..., 0] > im[..., 2] + 40) & (im[..., 3] > 0)
            if lw.any():
                ys, xs = np.nonzero(lw)
                lx0, lx1 = x + int(xs.min()), x + int(xs.max()) + 1
                lantern_pool(c, lx0, lx1, warm)
                ew = np.zeros_like(im)
                ew[lw] = im[lw]
                paste(e, ew, x, y)
        paste(c, im, x, y)
        contact_shadow(c, x, x + w_, foot)
        it = {"id": pid, "piece": "gen:" + name, "class": "prop", "rule": "props", "layer": "play", "rect": [x, y, w_, h_], "tag": tag}
        if foot == BACK + 2:
            it["stands"] = "back"
            it["rect"] = [x, y, w_, h_ - 2]
        items.append(it)
    ember(e)
    no_gold(c)
    return c, e, items


def _blank_sheets(im: np.ndarray) -> None:
    """The notice's pinned sheets: any dark marks inside a pale sheet (they could read as letters) become the sheet's own colour."""
    f = im[..., :3]
    l = 0.2126 * f[..., 0] + 0.7152 * f[..., 1] + 0.0722 * f[..., 2]
    pale = l > 150
    from scipy.ndimage import binary_closing, binary_fill_holes
    sheet = binary_fill_holes(pale)
    marks = sheet & ~pale & (im[..., 3] > 0)
    if marks.any() and pale.any():
        im[marks, :3] = f[pale].mean(axis=0)


# -------------------------------------------------------------------------------------------------------------------------------- fg
def fg() -> np.ndarray:
    """Near-black things between the camera and the street, at the frame's bottom edge: a broken fence (posts, a sagging rail), a rain
    barrel, tufts of grass. Never in the fight band (the bottom 50 px only) and never a straight bar across the frame."""
    W = plate_w("fg")
    c = canvas(W, H)
    ink = rgb("0c0a14")

    def put(x0: int, x1: int, y0: int) -> None:
        x0, x1 = max(0, x0), min(W, x1)
        if x1 > x0:
            c[y0:H, x0:x1, :3] = ink
            c[y0:H, x0:x1, 3] = 255

    r = rng(61)
    x = 30
    k = 0
    while x < W:
        kind = k % 3
        if kind == 0:  # a fence run: 3 posts, a sagging rail between them
            span = int(r.integers(40, 56))
            for p in range(3):
                px = x + p * span
                top = H - int(r.integers(30, 44))
                put(px, px + 5, top)
                put(px - 1, px + 6, top + 2)
                if p < 2:
                    for xx in range(px + 5, px + span):
                        t = (xx - px - 5) / float(span - 5)
                        sag = int(4 * (1 - (2 * t - 1) ** 2))
                        y = top + 10 + sag
                        put(xx, xx + 1, y) if False else None
                        c[y:y + 3, xx, :3] = ink
                        c[y:y + 3, xx, 3] = 255
            x += span * 2
        elif kind == 1:  # a rain barrel at the very edge
            bw = int(r.integers(16, 22))
            top = H - int(r.integers(22, 28))
            for xx in range(bw):
                bulge = 1 if 3 < xx < bw - 4 else 0
                put(x + xx, x + xx + 1, top - bulge)
        for t in range(int(r.integers(10, 22))):  # tufts
            tx = x - 20 + int(r.integers(0, 60))
            th = int(r.integers(5, 16))
            if 0 <= tx < W:
                c[H - th:H, tx, :3] = ink
                c[H - th:H, tx, 3] = 255
        x += int(r.integers(220, 360))
        k += 1
    return c


# ------------------------------------------------------------------------------------------------------------------------------ main
def preview(layers: dict[str, np.ndarray], out: Path) -> None:
    """Composites at four camera stops (the frames tool's left/middle/right/door) with a 48 px hero stand-in on the walk line."""
    out.mkdir(parents=True, exist_ok=True)
    for name, L in (("left", 0), ("middle", 213), ("right", 427), ("door", 640)):
        img = np.zeros((H, 640, 4), dtype=np.float32)
        img[..., 3] = 255
        for ln in ("sky", "far", "mid", "near", "play"):
            a = layers[ln]
            k = 1.0 - (a.shape[1] - 640.0) / (RW - 640.0)
            ox = round(L * k) - L
            paste(img, a, ox, 0)
            if ln + "_emit" in layers:
                paste(img, layers[ln + "_emit"], ox, 0)
        hx = 300
        img[FLOOR - 47:FLOOR, hx:hx + 16, :3] = rgb("8f80f0")
        a = layers["fg"]
        k = 1.0 - (a.shape[1] - 640.0) / (RW - 640.0)
        paste(img, a, round(L * k) - L, 0)
        Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").convert("RGB").save(out / f"town_{name}.png")


def main() -> None:
    L: dict[str, np.ndarray] = {}
    L["sky"] = sky()
    L["far"], L["far_emit"] = far()
    L["mid"], L["mid_emit"] = mid()
    L["near"] = near()
    L["play"], L["play_emit"], items = play()
    L["fg"] = fg()
    for n, a in L.items():
        save(a, OUT / f"{n}.png")
    plates = {n: L[n].shape[1] for n in ("sky", "far", "mid", "near", "fg")}
    m = {"room": "town", "made_by": "tools/r28/w_town.py (Run 28 lane W)", "room_w": RW, "floor_y": FLOOR, "back_y": BACK, "plates": plates,
         "scroll": SCROLL, "sky": True,
         "parallax": "plate pixel p is on screen at world x = p + L * (1 - (plate_w - 640) / (room_w - 640)), L = the camera's left edge",
         "items": items}
    (OUT / "props.json").write_text(json.dumps(m, indent=1))
    if "--preview" in sys.argv:
        preview(L, ROOT / "proofs" / "r28" / "w" / "town_preview")
    print("town ok", {n: a.shape[1] for n, a in L.items()})


if __name__ == "__main__":
    main()
