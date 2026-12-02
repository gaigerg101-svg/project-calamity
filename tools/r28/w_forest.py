"""Run 28 lane W: the Ichor Forest's art and its chunks (WORLD_PLAN section 3, areas.md 1, world_layers.md W1-W15).

  python tools/r28/w_forest.py [--preview]

The place: 6 screens (s0..s5, 640 each) + the Greatwood's arena (s6, 960) = 4800 px; screen 3 climbs (a fallen giant's trunk you go up
and over: ledges to y 40), so the art is 720 tall (world y -360..360).
Resident strips (one per layer across the whole place, rooms/forest/forest.gd draws them; world y of row r = r - 360):
  l0 sky   0.08  the pale sliver of sky through the canopy, the dead god's skull on a far ridge
  l1 gw    0.18  the Greatwood far (our pro generation, <= 6 colours, haze one step darker at its foot)
  l2 far   0.32  far trunks, flat, two steps, hanging moss
  l3 mid   0.50  mid trunks (dim), the canopy with its gaps, the Greatwood's mid copy (it comes in near the arena)
  l4 near  0.70  near trunks with wetwood and veins (the veins on l4_emit), fungus
  l5 brush 0.85  roots and vines at the top and bottom edges only (the fight band stays calm)
  fg       1.50  near-black trunks and leaf clusters at the edges; the threshold wall before the arena
Chunks (rooms/forest/chunks/s<N>.tscn, written here): the play slice (loam, roots, logs, props, the climb), its emissive slice (veins),
its shafts (additive drawn shapes: one angle, flat steps, a floor pool), its solids (floor, ledges, the trunk wall) and enemy spots.
Manifest: art/arenas/forest/props.json (Run 26 format: the detectors read it). Data: rooms/forest/forest.json.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r27"))
from w_kit import (ROOT, canvas, fill, no_gold, paste, rgb, rng, save, as_array, key_corner)  # noqa: E402

GEN = ROOT / "art" / "wip" / "r28w" / "gen"
OUT = ROOT / "art" / "arenas" / "forest"
CHUNKS = ROOT / "rooms" / "forest" / "chunks"
RW = 4800
ARENA_X0 = 3840
H = 720  # world y -360..360
Y0 = -360
FLOOR = 320
FR = FLOOR - Y0  # the floor's row in a 720 strip
SCROLL = {"l0": 0.08, "gwf": 0.12, "l1": 0.18, "l2": 0.32, "l3": 0.50, "l4": 0.70, "l5": 0.85, "fg": 1.50}
HOLLOW = ["070e15", "0c1823", "12242f", "193340", "21434d", "2c545b", "3b666a", "507a76", "6a8e83"]
CHUNK_X = [0, 640, 1280, 1920, 2560, 3200, 3840, 4800]
CLIMB = {"x0": 1980, "wall_x": 2236, "wall_w": 64, "top": 40}  # screen 3: ledges up to the fallen giant's top, then down on the far side
LEDGES = [  # fungus shelves round the climbing trunk, each overlapping the one below by ~50 px (a straight jump up the stack), a short
    # branch onto the fallen giant's top, then shelves down the second trunk (never a slat in the air: each grows from a trunk)
    (2010, 266, 82), (2040, 212, 82), (2010, 158, 82), (2040, 104, 82), (2030, 40, 100), (2142, 40, 94)]
CLIMB_TRUNKS = [(2040, 50, 30)]  # (x, width, top y): the trunks the shelves grow from
CLIMB_PATH = [(2068, 266), (2068, 212), (2068, 158), (2068, 104), (2068, 40)]


def plate_w(layer: str) -> int:
    return int(round(640 + (RW - 640) * SCROLL[layer]))


def lum(a: np.ndarray) -> np.ndarray:
    return 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]


def gen(name: str) -> np.ndarray:
    im = Image.open(GEN / f"{name}.png").convert("RGBA")
    a = np.asarray(im).astype(np.float32).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    ys, xs = np.nonzero(a[..., 3])
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()


def to_ramp(a: np.ndarray, ramp: list[str], lo_q: float = 0.02, hi_q: float = 0.98, keep_warm: bool = False) -> None:
    """Opaque pixels onto a ramp by their own luminance (a far layer's few colours: the haze in the palette). keep_warm leaves the amber
    vein pixels alone (they are a source)."""
    m = a[..., 3] > 0
    if not m.any():
        return
    warm = (a[..., 0] > a[..., 2] + 30) & (a[..., 0] > 90) & m if keep_warm else np.zeros_like(m)
    l = lum(a)
    lo, hi = np.quantile(l[m], lo_q), np.quantile(l[m], hi_q)
    t = np.clip((l - lo) / max(1e-3, hi - lo), 0, 0.999)
    cols = np.array([rgb(c) for c in ramp], dtype=np.float32)
    idx = (t * len(ramp)).astype(int)
    mm = m & ~warm
    a[mm, :3] = cols[idx[mm]]


def veins(a: np.ndarray) -> np.ndarray:
    """The Ichor vein pixels of a generated piece (dim amber/orange: R well above B)."""
    f = a[..., :3]
    return (f[..., 0] > f[..., 2] + 40) & (f[..., 0] > 100) & (a[..., 3] > 0)


def ichor_tone(a: np.ndarray, m: np.ndarray) -> None:
    """Vein pixels onto the world Ichor steps (ichor.md): #6b4230 -> #8a4410, a 1 px core may reach #bf5700; never the gold band."""
    l = lum(a)
    core = m & (l > np.quantile(l[m], 0.85)) if m.any() else m
    a[m, :3] = rgb("8a4410")
    a[m & (l < np.quantile(l[m], 0.35) if m.any() else m), :3] = rgb("6b4230")
    a[core, :3] = rgb("bf5700")


def wash(a: np.ndarray, m: np.ndarray, reach: int = 6) -> None:
    """The light a vein throws on the bark round it: a narrow flat wash (#3b221f -> #6b4230), only on the piece's own pixels, two steps."""
    from scipy.ndimage import binary_dilation
    near2 = binary_dilation(m, iterations=2) & ~m & (a[..., 3] > 0)
    far_ = binary_dilation(m, iterations=reach) & ~m & ~near2 & (a[..., 3] > 0)
    a[far_, :3] = a[far_, :3] * 0.6 + rgb("3b221f") * 0.4
    a[near2, :3] = a[near2, :3] * 0.45 + rgb("6b4230") * 0.55


_BARK: list = []


def _bark(seed: int):
    """One of our generated bark columns (forest_bark_0..3: vertical, seamless), as (x0, x1, rgba) of its opaque span; None if missing."""
    if not _BARK:
        for i in range(4):
            p = GEN / f"forest_bark_{i}.png"
            if p.exists():
                b = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32)
                xs = np.nonzero((b[..., 3] > 0).mean(axis=0) > 0.9)[0]
                if xs.size > 8:
                    _BARK.append((int(xs.min()), int(xs.max()) + 1, b))
    if not _BARK:
        return None
    return _BARK[seed % len(_BARK)]


def tall_trunk(t: np.ndarray, height: int, seed: int = 0) -> np.ndarray:
    """A trunk piece extended up to `height` rows. Above the piece the bole is DRAWN (a repeated row or patch drew barcodes and zippers):
    the width of the piece's top, three flat tones from its own colours (shadow side, body, a 1-2 px lit edge), bark furrows as short
    dark dashes, a knot now and then, a slow lean; the first rows above the piece cross into it by an ordered dither."""
    h, w = t.shape[:2]
    out = np.zeros((height, w, 4), dtype=np.float32)
    out[height - h:] = t
    r = rng(900 + seed)
    # the piece's own bole at its top: the widest solid run in its top rows
    y_ref = 2
    xs = np.nonzero(t[y_ref, :, 3])[0]
    for yy in range(2, min(30, h)):
        xx = np.nonzero(t[yy, :, 3])[0]
        if xx.size >= 8:
            xs = xx
            y_ref = yy
            break
    if xs.size < 4:
        return out
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    body = t[y_ref:y_ref + 20, x0:x1][t[y_ref:y_ref + 20, x0:x1, 3] > 0][:, :3]
    l = lum(body[None])[0]
    order = np.argsort(l)
    dark, mid_, lit = body[order[len(order) // 5]], body[order[int(len(order) * 0.6)]], body[order[int(len(order) * 0.95)]]
    top = height - h + y_ref
    lean = 0.0
    dashes = [(int(r.integers(x0 + 2, max(x0 + 3, x1 - 2))), int(r.integers(0, top)), int(r.integers(4, 13))) for _ in range(int(top * (x1 - x0) / 60))]
    for y in range(top - 1, -1, -1):
        lean += r.normal(0, 0.08)
        lean = max(-4.0, min(4.0, lean))
        taper = int((top - y) / 90)  # the bole narrows going up, 1 px a side every 90 px
        wob0 = int(round(0.8 * np.sin(y / 9.0 + seed)))
        wob1 = int(round(0.8 * np.sin(y / 11.0 + seed * 2)))
        a0 = x0 + int(round(lean)) + taper + wob0
        a1 = x1 + int(round(lean)) - taper + wob1
        if a1 - a0 < 6:
            a1 = a0 + 6
        ww = a1 - a0
        bark = _bark(seed)
        for x in range(max(0, a0), min(w, a1)):
            u = (x - a0) / max(1, ww - 1)
            if bark is not None:  # take 3: the bole textured from our generated bark column (stretched across, tiled down), toned to the piece
                bx0, bx1, barr = bark
                bx = bx0 + int(u * (bx1 - bx0 - 1))
                px_ = barr[(top - 1 - y) % barr.shape[0], bx]
                if px_[3] > 0:
                    lb = 0.2126 * px_[0] + 0.7152 * px_[1] + 0.0722 * px_[2]
                    tlv = np.clip((lb - 20.0) / 90.0, 0.0, 1.0)
                    col = dark + (lit - dark) * tlv if tlv > 0.5 else dark + (mid_ - dark) * (tlv * 2.0)
                else:
                    col = dark
            else:
                col = dark if u < 0.3 else (lit if u > 1.0 - 2.0 / ww else mid_)
            out[y, x, :3] = col
            out[y, x, 3] = 255
        out[y, max(0, a0), :3] = rgb("070e15")
        out[y, min(w - 1, a1 - 1), :3] = rgb("070e15")
    for (dx, dy, ln) in dashes:
        for k in range(ln):
            yy = dy + k
            if 0 <= yy < top and out[yy, dx, 3] > 0:
                out[yy, dx, :3] = dark * 0.8
    for k in range(6):  # the dither join into the piece
        yy = top + k
        bay = [[0, 2], [3, 1]]
        for x in range(w):
            if out[yy - k - 1, x, 3] > 0 and t[y_ref + k, x, 3] > 0 and bay[yy % 2][x % 2] >= k * 4 / 6:
                out[yy, x] = out[top - 1, x]
    return out


# ------------------------------------------------------------------------------------------------------------------------- layers
def l0() -> np.ndarray:
    W = plate_w("l0")
    c = canvas(W, H)
    # the sliver of sky low between the trunks, darker up into the canopy
    steps = [("0c1823", 0), ("12242f", 300), ("193340", 440), ("21434d", 540), ("2c545b", 610)]
    for i, (col, y0) in enumerate(steps):
        y1 = steps[i + 1][1] if i + 1 < len(steps) else H
        c[y0:y1, :, :3] = rgb(col)
        c[y0:y1, :, 3] = 255
    r = rng(401)
    for i in range(1, len(steps)):
        yb = steps[i][1]
        wave = (np.sin(np.arange(W) / (29.0 + i * 4)) * 2.0 + r.normal(0, 0.5, W)).round().astype(int)
        for x in range(W):
            d = wave[x]
            if d > 0:
                c[yb:yb + d, x, :3] = rgb(steps[i - 1][0])
            elif d < 0:
                c[yb + d:yb, x, :3] = rgb(steps[i][0])
    # the far ridge with the dead god's skull on it (the town's horizon god, from the other side: far and small, in the haze)
    ridge_y = FR - 40
    for x in range(W):
        h = int(10 + 6 * np.sin(x / 47.0) + 4 * np.sin(x / 13.0))
        c[ridge_y - h:FR + 60, x, :3] = rgb("3b666a")
    sk = as_array(key_corner(Image.open(GEN / "town_god.png").convert("RGBA"), tol=6))
    sk = sk[20:140, 90:240]
    l = lum(sk)
    pale = (l > 150) & (sk[..., 3] > 0)
    out = np.zeros_like(sk)
    out[pale] = sk[pale]
    from scipy.ndimage import label
    lab, n = label(pale)
    if n:
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        out[lab != int(np.argmax(sizes))] = 0
    out[..., 3] = np.where(out[..., 3] > 0, 255, 0)
    ys, xs = np.nonzero(out[..., 3])
    out = out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    to_ramp(out, ["2c545b", "3b666a", "2c545b"])
    paste(c, out, 120, ridge_y - out.shape[0] + 14)
    no_gold(c)
    return c


def l1() -> np.ndarray:
    W = plate_w("l1")
    c = canvas(W, H)
    g = gen("forest_gw_far_2")
    v = veins(g)
    to_ramp(g, ["12242f", "193340", "21434d", "2c545b", "3b666a"])
    g[v, :3] = rgb("6b4230")
    gx = 520  # on screen at x = gx - 0.18 L: about 520 at the start, about 0 at the arena
    paste(c, g, gx, FR - 52 - g.shape[0])
    # the haze band at its foot (one step darker than the band behind the tree: W14)
    for x in range(W):
        h = int(3 * np.sin(x / 23.0) + 2 * np.sin(x / 7.0))
        fill(c, x, FR - 54 + h, x + 1, FR - 48, rgb("21434d"))
    no_gold(c)
    return c


def l2() -> np.ndarray:
    W = plate_w("l2")
    c = canvas(W, H)
    r = rng(421)
    x = -10
    while x < W:
        w = int(r.integers(5, 12))
        lean = r.normal(0, 0.03)
        for y in range(0, FR + 20):
            xx = int(x + lean * (FR - y))
            fill(c, xx, y, xx + w, y + 1, rgb("2c545b"))
            fill(c, xx, y, xx + max(1, w // 3), y + 1, rgb("3b666a"))  # the lit side: two steps only, near the mist colour (far)
        for m in range(int(r.integers(0, 3))):  # hanging moss
            my = int(r.integers(80, FR - 120))
            for k in range(int(r.integers(8, 22))):
                fill(c, x - 2 + (k % 3), my + k, x - 1 + (k % 3), my + k + 1, rgb("3b666a"))
        x += int(r.integers(26, 64))
    fill(c, 0, FR - 30, W, FR + 30, rgb("2c545b"))
    for x in range(W):
        h = int(3 * np.sin(x / 19.0) + r.integers(0, 2))
        fill(c, x, FR - 34 + h, x + 1, FR - 30, rgb("2c545b"))
    return c


def l3() -> tuple[np.ndarray, list[tuple[int, int]]]:
    """Mid trunks (dim), the canopy (dark, with gaps: the shafts' mouths) and the Greatwood's mid copy. Returns the canopy gaps (plate x
    ranges) so the shafts below can start in them."""
    W = plate_w("l3")
    c = canvas(W, H)
    r = rng(431)
    trunks = [gen(f"forest_trunk_{i}") for i in range(4)]
    x = 0
    k = 0
    while x < W:
        t = trunks[int(r.integers(0, 4))]
        if r.random() < 0.5:
            t = t[:, ::-1].copy()
        tt = tall_trunk(t, FR + 10, k)
        v = veins(tt)
        to_ramp(tt, ["193340", "21434d", "2c545b", "3b666a"])  # the mid trunks: hazier and flatter than the near (the ladder)
        tt[v, :3] = rgb("3b221f")
        paste(c, tt, x, 0)
        x += int(r.integers(140, 230))
        k += 1
    # the Greatwood's mid copy: on screen at x = p - 0.5 L, centred at the arena's mouth (L ~ 3840 -> p ~ 2240)
    gw = gen("forest_gw_mid")
    v = veins(gw)
    to_ramp(gw, ["0c1823", "12242f", "193340", "21434d", "2c545b", "3b666a"], keep_warm=False)
    ichor_tone(gw, v)
    paste(c, gw, 2240 - gw.shape[1] // 2, FR - gw.shape[0] + 8)
    # the canopy: a dark mass across the top with ragged edges and gaps, its underside lit one step
    gaps: list[tuple[int, int]] = []
    canopy_bottom = np.zeros(W, dtype=int)
    gx = 60
    while gx < W:
        gw_ = int(r.integers(26, 50))
        gaps.append((gx, gx + gw_))
        gx += int(r.integers(180, 320))
    for x in range(W):
        base = 330 + int(18 * np.sin(x / 37.0) + 9 * np.sin(x / 11.0))
        if any(a <= x < b for a, b in gaps):
            base = 300 + int(4 * np.sin(x / 5.0))
        base += int(3 * np.sin(x / 2.3) * np.sin(x / 7.1))  # leaf clumps: the edge breaks every few px
        canopy_bottom[x] = base
        fill(c, x, 0, x + 1, base, rgb("070e15"))
        fill(c, x, base - 4, x + 1, base, rgb("0c1823"))
        if (x // 3) % 4 == 0:
            fill(c, x, base - 7, x + 1, base - 4, rgb("12242f"))  # the leaves' underside caught by the light below
        if r.random() < 0.08:  # a leaf hanging off the canopy's edge
            fill(c, x, base, x + 1, base + int(r.integers(2, 7)), rgb("0c1823"))
        if r.random() < 0.02:  # a lighter leaf cluster in the mass
            ly = int(r.integers(120, max(121, base - 20)))
            fill(c, x, ly, x + 4, ly + 3, rgb("0c1823"))
    no_gold(c)
    return c, gaps


def l4() -> tuple[np.ndarray, np.ndarray]:
    W = plate_w("l4")
    c = canvas(W, H)
    e = canvas(W, H)
    r = rng(441)
    trunks = [gen(f"forest_trunk_{i}") for i in range(4)]
    x = 90
    while x < W:
        t = trunks[int(r.integers(0, 4))]
        if r.random() < 0.5:
            t = t[:, ::-1].copy()
        tt = tall_trunk(t, FR + 14, x)
        v = veins(tt)
        tt[..., :3] = tt[..., :3] * 0.78  # nearer than l3, darker than the play layer (the calm band)
        if x < 900:  # the Ichor budget: the landing screen has none (WORLD_PLAN 3: s1 0%); its veins are bark here
            tt[v, :3] = tt[v, :3] * 0.0 + rgb("2c1a18")
            v = np.zeros_like(v)
        else:
            core = v & (lum(tt) > np.quantile(lum(tt)[v], 0.9)) if v.any() else v
            wash(tt, v)
            ichor_tone(tt, v)
            tt[v & ~core, :3] = rgb("6b4230")  # most of the vein one step down; only its brightest tenth is a core
        paste(c, tt, x, 0)
        ev = np.zeros_like(tt)
        ev[v] = tt[v]
        paste(e, ev, x, 0)
        x += int(r.integers(300, 460))
    no_gold(c)
    return c, e


def l5() -> np.ndarray:
    W = plate_w("l5")
    c = canvas(W, H)
    r = rng(451)
    ink = rgb("070e15")
    x = 0
    while x < W:
        # vines hanging from the very top of the frame (they pass the top 40 px of the view only)
        if r.random() < 0.6:
            vx = x + int(r.integers(0, 120))
            ln = int(r.integers(20, 46))
            for k in range(ln):
                yy = 330 + k  # world y -30.. (the view's top is world y 0 at ground level)
                xx = vx + int(2 * np.sin(k / 6.0))
                fill(c, xx, yy, xx + 2, yy + 1, rgb("0c1823"))
        # roots and ferns along the bottom edge
        for k in range(int(r.integers(10, 26))):
            tx = x + int(r.integers(0, 160))
            th = int(r.integers(4, 16))
            fill(c, tx, H - 6 - th, tx + 1, H - 6, rgb("0c1823"))
        x += int(r.integers(150, 260))
    fill(c, 0, H - 6, W, H, ink)
    return c


def fg() -> np.ndarray:
    """Near-black trunks passing in front at the frame's edges (tapering, ragged, a branch, a 1 px rim one step lighter), leaf clusters at
    the top, and the threshold wall before the arena (trunks 12-28 px wide, gaps >= 56: he stays > 70% visible; ~0.85 s at run speed)."""
    W = plate_w("fg")
    c = canvas(W, H)
    ink = rgb("070e15")
    rim = rgb("0c1823")
    r = rng(461)

    def trunk(x: int, w: int, seed: int) -> None:
        """A dark front trunk WITH texture (take 3 spot fix: a flat bar read as a black column): our bark column darkened to the two
        darkest steps, a ragged outline, moss specks, a 1 px cool rim, the foot flaring into roots."""
        rr = rng(seed)
        bark = _bark(seed)
        off = 0.0
        for y in range(0, H):
            off += rr.normal(0, 0.35)
            off = max(-4.0, min(4.0, off))
            ww = w + int(6 * max(0.0, (y - (H - 80)) / 80.0) ** 2 * 3) + int(rr.integers(0, 2))
            xa = x + int(off + 3 * np.sin(y / 40.0))
            for xx in range(xa, xa + ww):
                if not 0 <= xx < W:
                    continue
                col = ink
                if bark is not None:
                    bx0, bx1, barr = bark
                    bx = bx0 + int((xx - xa) / max(1, ww - 1) * (bx1 - bx0 - 1))
                    bp = barr[y % barr.shape[0], bx]
                    if bp[3] > 0:
                        lb = 0.2126 * bp[0] + 0.7152 * bp[1] + 0.0722 * bp[2]
                        col = rgb("12242f") if lb > 70 else (rgb("0c1823") if lb > 40 else ink)
                c[y, xx, :3] = col
                c[y, xx, 3] = 255
            if 0 <= xa + ww - 1 < W:
                c[y, xa + ww - 1, :3] = rgb("193340")
            if rr.random() < 0.04 and 0 <= xa + 2 < W:
                c[y:y + 2, xa + 1:xa + 3, :3] = rgb("1c2a2c")
        for k in range(int(rr.integers(1, 3))):  # a dead branch reaching out
            by = int(rr.integers(250, 420))
            dirn = 1 if rr.random() < 0.5 else -1
            ln = int(rr.integers(20, 50))
            for i in range(ln):
                bx = x + (w if dirn > 0 else 0) + dirn * i
                yy = by - i // 3
                fill(c, bx, yy, bx + 1, yy + max(1, 4 - i // 12), ink)

    x = 380  # the dark front at the frame's edges: ferns at the bottom, leaves at the top (take 3 spot fix: the lone bars cut)
    while x < W - 200:
        w = int(r.integers(18, 30))
        for k in range(int(r.integers(10, 18))):  # a fern at its foot (the bottom edge only)
            fx = x - 30 + int(r.integers(0, w + 60))
            for j in range(int(r.integers(10, 26))):
                yy = H - 1 - j
                xx = fx + int((j / 4.0) * (1 if k % 2 else -1))
                fill(c, xx, yy, xx + 2, yy + 1, ink)
        for k in range(int(r.integers(30, 60))):  # leaves at the top
            lx = x - 40 + int(r.integers(0, w + 80))
            ly = 360 + int(r.integers(0, 36))
            fill(c, lx, ly, lx + int(r.integers(2, 5)), ly + 2, ink)
        x += int(r.integers(620, 900))
    wall0 = int(1.5 * 3300)
    x = wall0
    for k, gap in enumerate((34, 92, 40, 110, 46)):  # the threshold: irregular (pairs and wide gaps: an even run read as a cage)
        w = int(r.integers(16, 34))
        trunk(x, w, x * 7)
        x += w + gap
    return c


# --------------------------------------------------------------------------------------------------------------------------- play
def ground(c: np.ndarray, x0: int, x1: int, r: np.random.Generator) -> None:
    """Wet black loam from the walk line down with a BROKEN top: moss tufts and root knuckles rising a few px above the walk line, dips,
    puddles with a 1 px sheen; roots as dark shapes under the surface (never the short red dashes the judge read as a dotted pattern)."""
    for x in range(x0, x1):
        c[FR:H, x, :3] = rgb("0c1823")
        c[FR:H, x, 3] = 255
        c[FR, x, :3] = rgb("193340")
        c[FR + 1:FR + 3, x, :3] = rgb("12242f")
    x = x0
    while x < x1:  # the broken top: clumps of moss and root knuckles above the line, then a stretch of bare wet edge
        w = int(r.integers(6, 30))
        kind = r.random()
        for i in range(w):
            xx = x + i
            if not x0 <= xx < x1:
                continue
            t = i / max(1, w - 1)
            if kind < 0.5:  # moss clump: a mound 1-4 px with a lit top
                h = int(round(4 * np.sin(np.pi * t) * (0.6 + 0.4 * r.random())))
                if h > 0:
                    c[FR - h:FR, xx, :3] = rgb("21434d")
                    c[FR - h:FR, xx, 3] = 255
                    c[FR - h, xx, :3] = rgb("2c545b") if r.random() < 0.7 else rgb("3b666a")
            elif kind < 0.75:  # a root knuckle breaking the surface
                h = int(round(3 * np.sin(np.pi * t)))
                if h > 0:
                    c[FR - h:FR, xx, :3] = rgb("1c120f")
                    c[FR - h:FR, xx, 3] = 255
                    c[FR - h, xx, :3] = rgb("3b221f")
        x += w + int(r.integers(4, 40))
    for k in range((x1 - x0) // 90):  # roots under the surface: dark, thick, curving (shapes, not dashes)
        rx = x0 + int(r.integers(0, max(1, x1 - x0)))
        ry = FR + int(r.integers(6, 32))
        ln = int(r.integers(24, 70))
        th = int(r.integers(2, 4))
        for i in range(ln):
            xx = rx + i
            yy = ry + int(3 * np.sin(i / 9.0 + rx))
            if x0 <= xx < x1 and yy + th < H:
                c[yy:yy + th, xx, :3] = rgb("070e15")
    for k in range((x1 - x0) // 140):  # puddles: a black pool sunk into the edge, a 1 px sheen on its far side
        px = x0 + int(r.integers(10, max(11, x1 - x0 - 40)))
        pw = int(r.integers(16, 40))
        fill(c, px, FR + 1, px + pw, FR + 4, rgb("070e15"))
        fill(c, px + 3, FR + 1, px + pw - 3, FR + 2, rgb("2c545b"))
    # take 3: the generated floor segments (ours, forest_floor_0..3: moss, ferns, knuckles, a puddle, roots and stones in the soil) laid
    # along the walk line, their surface row on it, flipped and shuffled so no two neighbours repeat; the drawn loam stays behind them
    segs = []
    for i in (0, 2, 3):
        p_ = GEN / f"forest_floor_{i}.png"
        if p_.exists():
            g = np.asarray(Image.open(p_).convert("RGBA")).astype(np.float32).copy()
            g[..., 3] = np.where(g[..., 3] >= 128, 255, 0)
            filled = (g[..., 3] > 0).mean(axis=1)
            surf = int(np.argmax(filled > 0.6))
            g[..., :3] *= 0.92
            segs.append((g, surf))
    if segs:
        x = x0 - int(r.integers(0, 60))
        last = -1
        while x < x1:
            k = int(r.integers(0, len(segs)))
            if k == last:
                k = (k + 1) % len(segs)
            last = k
            g, surf = segs[k]
            if r.random() < 0.5:
                g = g[:, ::-1]
            paste(c, g, x, FR - surf)
            x += g.shape[1] - int(r.integers(0, 10))


def warm_wash(c: np.ndarray, cx: int, half: int, top_y: int, k: float = 0.45) -> None:
    """An Ichor source's warm light where it lands (ichor.md: dim amber, below danger): a flat banded wash on the ground's top rows and the
    bark round it, two steps, wide and low; amber steps #3b221f -> #6b4230 only (never the gold band)."""
    for band, (hh, kk) in enumerate(((half, k * 0.55), (half // 2, k))):
        for y in range(max(top_y, FR - 2), FR + 4 - band):  # the ground's lip only (on bark it read as a see-through rust rectangle)
            for x in range(cx - hh + abs(y - FR) // 3, cx + hh - abs(y - FR) // 3):
                if 0 <= x < c.shape[1] and c[y, x, 3] > 0:
                    col = rgb("6b4230") if band else rgb("3b221f")
                    c[y, x, :3] = c[y, x, :3] * (1 - kk) + col * kk + 4


def ledge_art(c: np.ndarray, x: int, y: int, w: int) -> None:
    """A bracket fungus growing out of the trunk behind it (the critic: "thin planks float with nothing holding them up"): its flat top
    row on the walk line, a thick half-disc body below (deepest at its middle, 2 px at its tips), gill lines under it, a ragged rim, and
    a dark stalk running up into the bark at its back. Cool teal-grey, dim (never brighter than the shafts' light)."""
    yr = y - Y0
    r = rng(x * 31 + y)
    lobes = max(2, w // 34)  # 2-3 overlapping caps (one long slab read as a plank)
    for i in range(w):
        lt = (i * lobes / max(1, w - 1)) % 1.0
        d = int(3 + 10 * np.sin(np.pi * min(0.999, lt)) ** 0.7)  # each lobe deepest at its middle
        xx = x + i
        fill(c, xx, yr, xx + 1, yr + 1, rgb("507a76"))  # the lit top, the walk line
        fill(c, xx, yr + 1, xx + 1, yr + 3, rgb("2c545b"))
        fill(c, xx, yr + 3, xx + 1, yr + d, rgb("21434d"))
        if d > 4:
            fill(c, xx, yr + d - 2, xx + 1, yr + d, rgb("193340"))  # its shadowed underside
            if i % 3 == 0:
                fill(c, xx, yr + 3, xx + 1, yr + d - 1, rgb("21434d"))  # gills
        if r.random() < 0.15:  # a ragged rim
            fill(c, xx, yr + d, xx + 1, yr + d + 1, rgb("193340"))
    for lb in range(lobes):  # each cap's stalk into the bark behind it
        cxs = x + int((lb + 0.5) * w / lobes)
        fill(c, cxs - 3, yr + 8, cxs + 3, yr + 14, rgb("12242f"))
        fill(c, cxs - 2, yr + 14, cxs + 2, yr + 18, rgb("0c1823"))


def trunk_wall(c: np.ndarray) -> None:
    """Screen 3: the climbing trunk (the shelves grow from it) and the fallen giant he goes up and over. Take 3: both cut from our
    painted mid band (whole painted trunks with roots and moss: drawn boles read as bars), veins as bark (the budget); else drawn."""
    pm = GEN / "forest_paint_mid.png"
    if pm.exists():
        a = np.asarray(Image.open(pm).convert("RGBA")).astype(np.float32).copy()
        a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
        v = veins(a)
        a[v, :3] = rgb("2c1a18")
        # the painting's mist bank at its foot (pale grey-teal, low saturation) is not part of a trunk: cut it, keep the trunk's own pieces
        f = a[..., :3]
        lum_ = 0.2126 * f[..., 0] + 0.7152 * f[..., 1] + 0.0722 * f[..., 2]
        mist = (lum_ > 40) & (np.abs(f[..., 0] - f[..., 1]) < 34) & (f[..., 2] >= f[..., 1] - 16) & (np.arange(a.shape[0])[:, None] > 200)
        a[mist, 3] = 0
        from scipy.ndimage import label as _label
        for (x0c, x1c, cx, top_y, shade) in ((0, 130, 2065, 24, 0.95), (378, 472, CLIMB["wall_x"] + CLIMB["wall_w"] // 2, CLIMB["top"], 1.0)):
            crop = a[0:338, x0c:x1c].copy()
            lb, n = _label(crop[..., 3] > 0)
            if n:
                sz = np.bincount(lb.ravel())
                sz[0] = 0
                crop[lb != int(np.argmax(sz)), 3] = 0
            crop[..., :3] *= shade
            h = FR + 6 - (top_y - Y0) + 14  # 14 px taller than the walk top: the snapped top is eaten below
            if crop.shape[0] > h:
                crop = crop[crop.shape[0] - h:]
            # the critic (Build 2): no rectangle edges, no horizontal seam: the crop's two sides eaten raggedly (a wandering 2-16 px a
            # row) and its top snapped (a jagged break 6-20 px deep per column), then a moss cap on whatever top pixel is left
            rr = rng(990 + x0c)
            lw, rw = 6.0, 6.0
            for y_ in range(crop.shape[0]):
                lw = float(np.clip(lw + rr.normal(0, 1.2), 2, 16))
                rw = float(np.clip(rw + rr.normal(0, 1.2), 2, 16))
                crop[y_, :int(lw), 3] = 0
                crop[y_, crop.shape[1] - int(rw):, 3] = 0
            depth = 12.0
            for x_ in range(crop.shape[1]):
                depth = float(np.clip(depth + rr.normal(0, 2.2), 6, 20))
                crop[:int(depth), x_, 3] = 0
                ys_ = np.nonzero(crop[:, x_, 3])[0]
                if ys_.size:
                    t0 = int(ys_.min())
                    crop[t0:t0 + 2, x_, :3] = rgb("2c3a34") if (x_ * 7) % 5 else rgb("3b4a3e")
            paste(c, crop, cx - (x1c - x0c) // 2, FR + 6 - crop.shape[0])
        return
    for i, (x, w, top_y) in enumerate(CLIMB_TRUNKS + [(CLIMB["wall_x"], CLIMB["wall_w"], CLIMB["top"])]):
        t = gen(f"forest_trunk_{(i + 1) % 4}")
        v = veins(t)
        t[v, :3] = rgb("2c1a18")
        xs = np.nonzero(t[..., 3].max(axis=0))[0]
        cx = (xs.min() + xs.max()) // 2
        tt = tall_trunk(t, FR + 4 - (top_y - Y0), 300 + i)
        tt[..., :3] *= 0.82 if i < 2 else 0.92
        paste(c, tt, x + w // 2 - cx, top_y - Y0)


PROPS = [  # (gen index, world x, id, tags) : areas.md 1's list (sizes near SCALE), none in the first screen's landing spot
    (4, 330, "dead_camp", ["human_trace", "cluster"]), (1, 470, "axe_stump", ["human_trace"]), (13, 560, "trail_sign", ["human_trace"]),
    (0, 760, "stump_shrine", ["human_trace", "cluster"]), (6, 880, "fence_gate", ["human_trace"]), (11, 1010, "fungus_stump_1", ["unsettling"]),
    (7, 1120, "tree_ward", ["unsettling", "human_trace"]),
    (2, 1340, "tipped_cart", ["work", "cluster"]), (14, 1420, "log_pile", ["work"]), (12, 1560, "old_well_2", ["human_trace"]),
    (3, 1700, "sap_buckets", ["work", "unsettling"]), (12, 1820, "old_well", ["human_trace"]),
    (11, 1940, "fungus_stump", []), (15, 2200, "bone_pile", ["unsettling"]), (8, 2700, "hart_skeleton", ["unsettling"]),
    (10, 2800, "collapsed_hut", ["cluster", "human_trace"]), (4, 2960, "camp_2", ["human_trace"]), (1, 3080, "axe_stump_2", ["human_trace"]),
    (0, 3300, "shrine_2", ["human_trace", "cluster"]), (6, 3420, "fence_2", ["human_trace"]), (4, 3560, "camp_3", ["human_trace"]),
    (1, 3700, "axe_stump_3", ["human_trace"]),
]


def play() -> tuple[np.ndarray, np.ndarray, list[dict]]:
    c = canvas(RW, H)
    e = canvas(RW, H)
    r = rng(471)
    items: list[dict] = []
    ground(c, 0, RW, r)
    # logs and root arches lying on the floor (props that stand on the walk line)
    for gi, x in ((0, 1180), (2, 2960), (1, 3500)):
        g = gen(f"forest_ground_{gi}")
        g[..., :3] *= 0.85
        v = veins(g)
        ichor_tone(g, v)
        paste(c, g, x, FR - g.shape[0] + 8)
        items.append({"id": f"log_{x}", "piece": f"gen:forest_ground_{gi}", "class": "prop", "rule": "props", "layer": "play",
                      "rect": [x, FLOOR - g.shape[0] + 8, g.shape[1], g.shape[0] - 8]})
    for (gi, x, pid, tags) in PROPS:
        p = gen(f"forest_props_{gi}")
        # the judge: no pale hard-edged grass slab under a prop: the pale greens in its bottom rows go (it sits IN the ground)
        bh = min(8, p.shape[0])
        fb = p[-bh:, :, :3]
        pale = (fb[..., 1] > 95) & (fb[..., 1] >= fb[..., 0]) & (p[-bh:, :, 3] > 0)
        p[-bh:, :, 3][pale] = 0
        ys_, xs_ = np.nonzero(p[..., 3])
        p = p[:ys_.max() + 1, :].copy() if ys_.size else p
        v = veins(p)
        p[..., :3] *= 0.9
        if v.any():
            ichor_tone(p, v)
        h, w = p.shape[:2]
        paste(c, p, x, FR - h)
        for xx in range(x - 1, x + w + 1):  # contact shadow
            if 0 <= xx < RW:
                c[FR:FR + 2, xx, :3] *= 0.5
        items.append({"id": pid, "piece": f"gen:forest_props_{gi}", "class": "prop", "rule": "props", "layer": "play",
                      "rect": [x, FLOOR - h, w, h], "tags": tags})
    # Ichor-lit trees standing on the play layer (from screen 2 on: the budget), each throwing its warm wash on the ground and the bark
    pm_ = GEN / "forest_paint_mid.png"
    painted_vein = None
    if pm_.exists():  # take 3: the painted vein trunk (its amber wash already painted on the bark), mist cut away
        pa = np.asarray(Image.open(pm_).convert("RGBA")).astype(np.float32).copy()
        pa[..., 3] = np.where(pa[..., 3] >= 128, 255, 0)
        f_ = pa[..., :3]
        lm = 0.2126 * f_[..., 0] + 0.7152 * f_[..., 1] + 0.0722 * f_[..., 2]
        pa[(lm > 40) & (np.abs(f_[..., 0] - f_[..., 1]) < 34) & (f_[..., 2] >= f_[..., 1] - 16) & (np.arange(pa.shape[0])[:, None] > 200), 3] = 0
        painted_vein = pa[0:338, 196:336].copy()
        rr_ = rng(77)
        for y_ in range(painted_vein.shape[0]):  # the crop's two side edges ragged: 0-14 px eaten per row (never a straight cut)
            painted_vein[y_, :int(rr_.integers(0, 15)), 3] = 0
            painted_vein[y_, painted_vein.shape[1] - int(rr_.integers(0, 15)):, 3] = 0
        from scipy.ndimage import label as _lb
        lb_, n_ = _lb(painted_vein[..., 3] > 0)
        if n_:
            sz = np.bincount(lb_.ravel())
            sz[0] = 0
            painted_vein[lb_ != int(np.argmax(sz)), 3] = 0
    for i, x in enumerate((1460, 2880, 3260, 3620)):
        if painted_vein is not None:
            tt = painted_vein if i % 2 == 0 else painted_vein[:, ::-1].copy()
            tt = tt.copy()
            v = veins(tt)
        else:
            t = gen(f"forest_trunk_{(i + 2) % 4}")
            tt = tall_trunk(t, FR + 4, 600 + i)
            v = veins(tt)
            tt[..., :3] *= 0.86
            wash(tt, v, 7)
            core = v & (lum(tt) > np.quantile(lum(tt)[v], 0.9)) if v.any() else v
            ichor_tone(tt, v)
            tt[v & ~core, :3] = rgb("6b4230")
        paste(c, tt, x, FR + 4 - tt.shape[0])
        ev = np.zeros_like(tt)
        ev[v] = tt[v]
        paste(e, ev, x, FR + 4 - tt.shape[0])
        xs = np.nonzero(tt[..., 3].max(axis=0))[0]
        cxw = x + (xs.min() + xs.max()) // 2
        warm_wash(c, cxw, 52, FR - 10, 0.6)
        for y_ in range(FR - 16, FR):  # the roots' lower rows warmed (the vein's light on its own roots), two bands
            for x_ in range(cxw - 40, cxw + 40):
                if 0 <= x_ < RW and c[y_, x_, 3] > 0:
                    k_ = 0.35 if abs(x_ - cxw) < 22 else 0.18
                    c[y_, x_, :3] = c[y_, x_, :3] * (1 - k_) + rgb("6b4230") * k_
    for (gi, x, pid, tags) in PROPS:  # the fungus and the vein props light the ground round them too
        if pid.startswith("fungus") or pid.startswith("sap"):
            warm_wash(c, x + 30, 30, FR - 4, 0.35)
    # the Crows' perches (a perched Crow on nothing read as floating): a broken snag from our painted trunk under each, its jagged top
    # at the perch's height (feet y 220-222), the snag standing on the walk line
    pm2 = GEN / "forest_paint_mid.png"
    if pm2.exists():
        pa2 = np.asarray(Image.open(pm2).convert("RGBA")).astype(np.float32).copy()
        pa2[..., 3] = np.where(pa2[..., 3] >= 128, 255, 0)
        v2 = veins(pa2)
        pa2[v2, :3] = rgb("2c1a18")
        f2_ = pa2[..., :3]
        lm2 = 0.2126 * f2_[..., 0] + 0.7152 * f2_[..., 1] + 0.0722 * f2_[..., 2]
        pa2[(lm2 > 40) & (np.abs(f2_[..., 0] - f2_[..., 1]) < 34) & (f2_[..., 2] >= f2_[..., 1] - 16) & (np.arange(pa2.shape[0])[:, None] > 200), 3] = 0
        r2 = rng(781)
        for i_, (cx_, ch, en) in enumerate(((2820, 4, 0), (3580, 5, 1))):
            perch_y = int(ENEMIES[ch][en].get("y", 220))
            hgt = FLOOR + 6 - perch_y
            col0 = 400 + i_ * 30
            snag = pa2[338 - hgt:338, col0:col0 + 60].copy()
            for xx in range(snag.shape[1]):  # snapped: a jagged top, a few px of splinters
                snag[:int(r2.integers(0, 7)), xx, 3] = 0
            for y_ in range(snag.shape[0]):
                snag[y_, :int(r2.integers(0, 6)), 3] = 0
                snag[y_, snag.shape[1] - int(r2.integers(0, 6)):, 3] = 0
            paste(c, snag, cx_ - 30, FR + 6 - snag.shape[0])
            items.append({"id": f"snag_{cx_}", "piece": "gen:forest_paint_mid", "class": "prop", "rule": "props", "layer": "play",
                          "rect": [cx_ - 30, FLOOR + 6 - snag.shape[0], 60, snag.shape[0] - 6]})
    trunk_wall(c)
    # the top crossing (two caps at y 40, from the climbing trunk to the giant) grows on a fallen branch lying between the two trunks:
    # a dark bark limb under the caps, thickest at its ends where it rests on the trunks, a few twigs and moss
    bx0, bx1, by = 2020, 2244, 40 - Y0 + 8
    for xx in range(bx0, bx1):
        t = (xx - bx0) / float(bx1 - bx0)
        th = int(5 + 4 * abs(2 * t - 1))
        sag = int(3 * np.sin(np.pi * t))
        fill(c, xx, by + sag, xx + 1, by + sag + th, rgb("1c120f"))
        fill(c, xx, by + sag, xx + 1, by + sag + 1, rgb("3b221f"))
        if xx % 23 == 0:
            for k in range(6):
                fill(c, xx + k // 2, by + sag + th + k, xx + k // 2 + 1, by + sag + th + k + 1, rgb("1c120f"))
        if xx % 9 < 3:
            fill(c, xx, by + sag + 1, xx + 1, by + sag + 2, rgb("2c3a34"))
    for (x, y, w) in LEDGES:
        ledge_art(c, x, y, w)
        items.append({"id": f"ledge_{x}_{y}", "piece": "ledge:ledge", "class": "structure", "rule": "structure", "layer": "play",
                      "rect": [x, y, w, 9]})
    items.append({"id": "giant_trunk", "piece": "code:trunk_wall", "class": "structure", "rule": "structure", "layer": "play",
                  "rect": [CLIMB["wall_x"], CLIMB["top"], CLIMB["wall_w"], FLOOR - CLIMB["top"]]})
    no_gold(c)
    return c, e, items


def shafts(gaps3: list[tuple[int, int]]) -> list[dict]:
    """2-3 drawn shafts per screen at ONE angle, from the canopy gaps (l3) to the walk line; screen 0's biggest is the hole he fell
    through (over the LandSpot). Returned as world-space quads for the chunks (an additive sprite each, two flat steps)."""
    out: list[dict] = []
    slant = 0.22  # px of x per px of y: one angle everywhere
    land = 168
    out.append({"x_top": land - 30 - int(slant * (FLOOR - 0)), "w_top": 40, "w_foot": 64, "strong": True})  # the hole he fell through
    r = rng(481)
    for cx in range(0, ARENA_X0, 640):
        n = 2
        for k in range(n):
            xt = cx + 140 + k * 260 + int(r.integers(-40, 40))
            if cx == 0 and k == 0:
                continue
            if CLIMB["x0"] - 80 < xt + int(slant * FLOOR) < CLIMB["wall_x"] + 260:
                continue
            out.append({"x_top": xt, "w_top": int(r.integers(14, 26)), "w_foot": int(r.integers(28, 46))})
    for s in out:
        s["slant"] = slant
    return out


def shaft_sprite(s: dict) -> tuple[np.ndarray, int]:
    """An additive shaft: two flat steps (an outer step and a core), straight edges at one angle, from y 0 to the walk line, and its
    floor pool (wide and flat, aspect >= 2.5:1). Returns (rgba, world x of column 0). Values are what is ADDED (small: lit surface <= +15%)."""
    slant = s["slant"]
    hgt = FLOOR + 4
    x_foot = s["x_top"] + int(slant * FLOOR)
    x_min = s["x_top"] - 4
    x_max = x_foot + s["w_foot"] + 4
    W = x_max - x_min + 30
    a = np.zeros((hgt + 6, W, 4), dtype=np.float32)
    gain = 2.6 if s.get("strong") else 2.2  # take 2 (the judge: invisible light)
    outer = np.array([10, 20, 20], dtype=np.float32) * gain
    core = np.array([18, 34, 32], dtype=np.float32) * gain
    for y in range(0, hgt):
        t = y / float(FLOOR)
        x0 = s["x_top"] + slant * y
        w = s["w_top"] + (s["w_foot"] - s["w_top"]) * t
        xa, xb = int(round(x0)) - x_min, int(round(x0 + w)) - x_min
        a[y, xa:xb, :3] = outer
        a[y, xa:xb, 3] = 255
        ca, cb = int(round(x0 + w * 0.3)) - x_min, int(round(x0 + w * 0.7)) - x_min
        a[y, ca:cb, :3] = core
    pw = int(s["w_foot"] * 2.2)  # the pool where it lands: wide, flat, three bands (on the ground's top and the bases there)
    px = int(round(x_foot + s["w_foot"] / 2 - pw / 2)) - x_min
    for yy, (k, pad) in enumerate(((0.55, 10), (1.0, 0), (0.8, 4), (0.5, 12))):
        y = FLOOR - 1 + yy
        a[y, max(0, px + pad):max(0, px + pw - pad), :3] = core * k
        a[y, max(0, px + pad):max(0, px + pw - pad), 3] = 255
    return a, x_min


def leaf_gap(c: np.ndarray, s: dict) -> None:
    """The shaft's source drawn on the play layer: a ragged ring of dark leaves round the shaft's top (world y 0..30), the gap the light
    comes through (the judge: a drawn leaf-gap at the top)."""
    r = rng(int(s["x_top"]) * 3 + 7)
    x0 = int(s["x_top"])
    w = int(s["w_top"])
    for x in range(x0 - 40, x0 + w + 40):
        if not 0 <= x < c.shape[1]:
            continue
        inside = x0 - 2 <= x < x0 + w + 2
        depth = int(4 + 10 * r.random()) if inside else int(14 + 18 * r.random() * (1 - abs(x - (x0 + w / 2)) / (w / 2 + 40)))
        y0 = -Y0
        top = y0
        bot = y0 + (3 if inside else max(4, depth))
        c[top:bot, x, :3] = rgb("507a76") if inside else rgb("070e15")  # the gap shows a sliver of the pale sky; the leaves round it dark
        c[top:bot, x, 3] = 255
        if not inside and r.random() < 0.4:
            c[bot - 1:bot + 2, x, :3] = rgb("0c1823")
            c[bot - 1:bot + 2, x, 3] = 255


# --------------------------------------------------------------------------------------------------------------------------- chunks
def tres_path(p: Path) -> str:
    return "res://" + p.relative_to(ROOT).as_posix()


def write_chunk(i: int, x0: int, x1: int, play_slice: Path, emit_slice: Path, shaft_files: list[tuple[Path, int, int]], enemies: list[dict]) -> None:
    w = x1 - x0
    gaps: list[str] = []
    plats = []
    for (lx, ly, lw) in LEDGES:
        if x0 <= lx < x1:
            plats.append(f"Rect2({lx - x0}, {ly}, {lw}, 8)")
    walls = []
    if x0 <= CLIMB["wall_x"] < x1:
        walls.append(f"Rect2({CLIMB['wall_x'] - x0}, {CLIMB['top']}, {CLIMB['wall_w']}, {FLOOR - CLIMB['top']})")
    ext = [f'[ext_resource type="Script" path="res://game/world/forest/forest_chunk.gd" id="1_chunk"]',
           f'[ext_resource type="Texture2D" path="{tres_path(play_slice)}" id="2_play"]',
           f'[ext_resource type="Texture2D" path="{tres_path(emit_slice)}" id="3_emit"]']
    for k, (sp, _, _z) in enumerate(shaft_files):
        ext.append(f'[ext_resource type="Texture2D" path="{tres_path(sp)}" id="{4 + k}_shaft"]')
    n_ext = len(ext)
    lines = [f"[gd_scene load_steps={n_ext + 2} format=3]", ""] + ext + ["",
             '[sub_resource type="CanvasItemMaterial" id="CanvasItemMaterial_add"]', "blend_mode = 1", "",
             f'[node name="S{i}" type="Node2D"]', 'script = ExtResource("1_chunk")', f"width = {float(w)}", "greybox = false",
             f"top = {float(Y0)}"]
    if plats:
        lines.append("platforms = Array[Rect2]([" + ", ".join(plats) + "])")
    if walls:
        lines.append("walls = Array[Rect2]([" + ", ".join(walls) + "])")
    if enemies:
        lines.append("enemies = Array[Dictionary]([" + ", ".join("{" + ", ".join(f'"{k}": {json.dumps(v)}' for k, v in en.items()) + "}" for en in enemies) + "])")
    lines += ["", '[node name="Play" type="Sprite2D" parent="."]', "z_index = -10", 'texture = ExtResource("2_play")', "centered = false",
              f"position = Vector2(0, {Y0})", "texture_filter = 1", "",
              '[node name="PlayEmit" type="Sprite2D" parent="."]', "z_index = -9", "self_modulate = Color(1.5, 1.5, 1.5, 1)",
              'texture = ExtResource("3_emit")', "centered = false", f"position = Vector2(0, {Y0})", "texture_filter = 1"]
    for k, (sp, sx, z) in enumerate(shaft_files):
        lines += ["", f'[node name="Shaft{k}" type="Sprite2D" parent="."]', f"z_index = {z}", 'material = SubResource("CanvasItemMaterial_add")',
                  f'texture = ExtResource("{4 + k}_shaft")', "centered = false", f"position = Vector2({sx - x0}, 0)", "texture_filter = 1"]
    (CHUNKS / f"s{i}.tscn").write_text("\n".join(lines) + "\n")


ENEMIES = {  # quiet first, then one, then two, then a mix (F's scenes by path; spawned when the chunk comes in)
    1: [{"scene": "res://game/enemies/forest/mawroot.tscn", "x": 420}],
    2: [{"scene": "res://game/enemies/forest/logroller.tscn", "x": 300}, {"scene": "res://game/enemies/forest/mawroot.tscn", "x": 520}],
    # F's notes: each Crow perched low over the walk line (~100 px up) where the only path runs under it; the Husk hangs 80-100 px up
    4: [{"scene": "res://game/enemies/forest/rot_crow.tscn", "x": 260, "y": 220}, {"scene": "res://game/enemies/forest/mawroot.tscn", "x": 440}],
    5: [{"scene": "res://game/enemies/forest/logroller.tscn", "x": 200}, {"scene": "res://game/enemies/forest/rot_crow.tscn", "x": 380, "y": 222},
        {"scene": "res://game/enemies/forest/hanging_husk.tscn", "x": 520, "y": 232}],
}


def mist_band(a: np.ndarray, y_mid: int, col: str, edge: str, seed: int, half: int = 10) -> None:
    """A ragged uneven mist band across a layer at world y y_mid: it hides where each drawn bole meets its generated piece (the judge's
    straight seam). Opaque mist colour (haze in the palette, no alpha), thickness and both edges wandering, a darker edge step."""
    r = rng(seed)
    W = a.shape[1]
    up = 0.0
    dn = 0.0
    for x in range(W):
        up = max(-6.0, min(6.0, up + r.normal(0, 0.6)))
        dn = max(-6.0, min(6.0, dn + r.normal(0, 0.6)))
        t0 = y_mid - Y0 - half + int(up + 3 * np.sin(x / 23.0))
        t1 = y_mid - Y0 + half + int(dn + 3 * np.sin(x / 17.0 + 1.0))
        if t1 <= t0:
            continue
        a[t0:t1, x, :3] = rgb(col)
        a[t0:t1, x, 3] = 255
        a[t0:t0 + 1, x, :3] = rgb(edge)
        a[t1 - 1:t1, x, :3] = rgb(edge)


def calm_band(a: np.ndarray, k: float, y0: int = 244, y1: int = 322) -> None:
    """W7 (the calm fight band): in the rows behind the fight (world y y0..y1) the layer's contrast is pulled k of the way to its own mean
    there, so the fighters read and the detail lives above and below."""
    r0, r1 = y0 - Y0, y1 - Y0
    band = a[r0:r1]
    m = band[..., 3] > 0
    if not m.any():
        return
    mean = band[m, :3].mean(axis=0)
    band[m, :3] = band[m, :3] * (1 - k) + mean * k


def moss_strands(a: np.ndarray, seed: int, every: int = 26) -> None:
    """Hanging moss from the canopy down the upper frame (the detail goes to the top, W7): 1 px strands, two steps, swaying shape."""
    r = rng(seed)
    W = a.shape[1]
    x = int(r.integers(0, every))
    while x < W:
        ln = int(r.integers(14, 70))
        y0 = 330 + int(r.integers(-10, 30))
        for k in range(ln):
            xx = x + int(round(1.5 * np.sin(k / 7.0 + x)))
            yy = y0 + k
            if 0 <= xx < W and yy < a.shape[0]:
                a[yy, xx, :3] = rgb("21434d") if k % 9 < 6 else rgb("193340")
                a[yy, xx, 3] = 255
        x += int(r.integers(every // 2, every * 2))


def extend_up(a: np.ndarray, rows: int, darken: float = 0.985) -> np.ndarray:
    """A painted band grown upward by `rows`: each opaque column's top pixel carried up, a touch darker each row toward the canopy's dark
    (bark grain and canopy shadow run vertically; transparent columns stay transparent)."""
    h, w = a.shape[:2]
    out = np.zeros((h + rows, w, 4), dtype=np.float32)
    out[rows:] = a
    top = a[0].copy()
    for y in range(rows - 1, -1, -1):
        top[:, :3] *= darken
        out[y] = top
    return out


def cap_ichor(a: np.ndarray, vmax: float = 0.58) -> int:
    """W15 / ichor.md: world Ichor (hue 6-34, saturated) never brighter than V 0.58 (below danger): such pixels scaled down to it."""
    f = a[..., :3] / 255.0
    mx = f.max(axis=2)
    mn = f.min(axis=2)
    d = mx - mn
    sat = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    hue = np.where((mx == r) & (d > 1e-6), ((g - b) / np.maximum(d, 1e-6)) % 6 * 60, -1.0)
    hot = (hue >= 6) & (hue <= 34) & (sat >= 0.5) & (mx > vmax) & (a[..., 3] > 0)
    a[hot, :3] = a[hot, :3] * (vmax / mx[hot])[:, None]
    return int(hot.sum())


def grade_paintings() -> None:
    """The raw pro paintings (a white frame round a 640x360 picture) to the bands the Forest uses: cropped, the far band x0.6 (the hero and
    danger stay brightest), the mid band's veins on the world Ichor steps, every warm pixel capped at V 0.58 (W15)."""
    rf = GEN / "forest_paint_far_raw.png"
    rm = GEN / "forest_paint_mid_raw.png"
    if rf.exists():
        a = np.asarray(Image.open(rf).convert("RGBA")).astype(np.float32)[12:372, 24:664].copy()
        a[..., :3] = a[..., :3] * 0.6 + np.array([4, 10, 14], dtype=np.float32)
        a[..., 3] = 255
        cap_ichor(a)
        no_gold(a)
        Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").save(GEN / "forest_paint_far.png")
    if rm.exists():
        b = np.asarray(Image.open(rm).convert("RGBA")).astype(np.float32)[12:372, 24:664].copy()
        white = (b[..., :3] > 245).all(axis=2)
        b[white, 3] = 0
        b[..., 3] = np.where(b[..., 3] >= 128, 255, 0)
        v = veins(b)
        core = v & (lum(b) > np.quantile(lum(b)[v], 0.9)) if v.any() else v
        ichor_tone(b, v)
        b[v & ~core, :3] = rgb("6b4230")
        b[..., :3] = np.where(v[..., None], b[..., :3], b[..., :3] * 0.82)
        cap_ichor(b)
        b[core, :3] = rgb("bf5700")  # the vein's 1-2 px core may reach umbra_2 (ichor.md: cores <= 2 px, <= 0.5% of the frame)
        no_gold(b)
        Image.fromarray(np.clip(b, 0, 255).astype(np.uint8), "RGBA").save(GEN / "forest_paint_mid.png")


def painted_far() -> np.ndarray | None:
    """Take 3 (the lead: paint each depth band as ONE picture with its light in it): the far band, opaque, its bottom at world y 360,
    grown up to the strip's top. Our own pro painting (style: O's kept forest shot)."""
    p = GEN / "forest_paint_far.png"
    if not p.exists():
        return None
    a = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32).copy()
    a[..., 3] = 255
    full = extend_up(a, H - a.shape[0], 0.99)
    no_gold(full)
    return full


def painted_mid(W: int) -> np.ndarray | None:
    """Take 3: the mid trunk band painted (vein washes and mist at their feet in the picture), laid across the 0.5 strip, alternate copies
    shifted (never a mirror at a seam), the Greatwood's mid copy among them near the arena; its bottom just under the walk line."""
    p = GEN / "forest_paint_mid.png"
    if not p.exists():
        return None
    a = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    band = np.zeros((FR + 24, a.shape[1], 4), dtype=np.float32)
    band[FR + 24 - a.shape[0]:] = a
    c = canvas(W, H)
    x = -40
    k = 0
    # the copies meet only where the painting is sparse: one crop between its two thinnest columns (170, 510: branch tips), laid
    # alternately as drawn and mirrored, so every seam is tip against tip (no hard vertical line, no dither column)
    crop = band[:, 170:510]
    dead = crop.copy()  # the same trunks with their veins gone dark (bark): the Ichor budget (s0 none) and fewer repeats of the lit trunk
    dv = veins(dead)
    dl = 0.2126 * dead[..., 0] + 0.7152 * dead[..., 1] + 0.0722 * dead[..., 2]
    warmish = (dead[..., 0] > dead[..., 2] + 12) & (dead[..., 3] > 0)
    dead[warmish, :3] = np.stack([dl[warmish] * 0.55, dl[warmish] * 0.62, dl[warmish] * 0.66], axis=1)
    dead[dv, :3] = rgb("1c1a18")
    while x < W:
        lit = x > 1000 and k % 3 == 1  # a lit vein trunk on every third copy, never in the landing screen's view (plate x < ~960)
        src = crop if lit else dead
        piece = src if k % 2 == 0 else src[:, ::-1]
        paste(c, piece, x, 0)
        x += piece.shape[1]
        k += 1
    gw = gen("forest_gw_mid")
    v = veins(gw)
    to_ramp(gw, ["0b1215", "121c20", "1a272a", "243334", "30403e", "3e4d48"])  # toned to the painting's own greys (it read too blue)
    ichor_tone(gw, v)
    cap_ichor(gw)
    paste(c, gw, 2240 - gw.shape[1] // 2, FR - gw.shape[0] + 8)
    # above the painting (only seen while he climbs): the canopy's dark mass, its lower edge leafy and ragged over the painting's top rows
    top = FR + 24 - a.shape[0]
    r = rng(561)
    for x in range(W):
        edge = top + 26 + int(10 * np.sin(x / 13.0) + 6 * np.sin(x / 4.1) + r.integers(0, 4))
        fill(c, x, 0, x + 1, edge, rgb("070e15"))
        fill(c, x, edge - 3, x + 1, edge, rgb("0c1823"))
        if (x // 3) % 4 == 0:
            fill(c, x, edge - 6, x + 1, edge - 3, rgb("12242f"))
        if r.random() < 0.1:
            fill(c, x, edge, x + 1, edge + int(r.integers(2, 9)), rgb("0c1823"))
    no_gold(c)
    return c


def gw_far_layer() -> np.ndarray:
    """The Greatwood seen from the first screen (the brief's landmark): our far copy (pro, 128 px) on its own far layer (0.12, between the
    painted far band and the mid trunks): on screen at x ~ 420 at the start, drifting to ~ -80 by the arena; seen between the mid trunks;
    hazed one step darker than the band behind it, its veins a dim line; a mist band at its foot."""
    W = plate_w("gwf")
    c = canvas(W, H)
    g = gen("forest_gw_far_2")
    v = veins(g)
    to_ramp(g, ["16252b", "203238", "2a4046", "37515a"])  # one step off the band behind it (W14), so it reads as the landmark
    g[v, :3] = rgb("6b4230")
    paste(c, g, 420, FR - 36 - g.shape[0])
    r = rng(571)
    for x in range(W):
        h = int(3 * np.sin(x / 19.0) + r.integers(0, 3))
        fill(c, x, FR - 40 + h, x + 1, FR - 28, rgb("2a3a3e"))
    return c


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    CHUNKS.mkdir(parents=True, exist_ok=True)
    grade_paintings()
    pf = painted_far()
    pm = painted_mid(plate_w("l3"))
    painted = pf is not None and pm is not None
    if painted:  # take 3: two painted bands replace the four code layers behind the near trunks
        SCROLL["p0"] = (pf.shape[1] - 640) / float(RW - 640)
        L: dict[str, np.ndarray] = {"p0": pf, "gwf": gw_far_layer(), "l3": pm}
        gaps3: list[tuple[int, int]] = []
    else:
        L = {"l0": l0(), "l1": l1(), "l2": l2()}
        L["l3"], gaps3 = l3()
    L["l4"], L["l4_emit"] = l4()
    L["l5"] = l5()
    L["fg"] = fg()
    if not painted:
        for ln, k in (("l2", 0.4), ("l3", 0.55), ("l4", 0.5)):
            calm_band(L[ln], k)
        mist_band(L["l3"], 206, "2c545b", "21434d", 551, 9)  # over the boles' joins (l3 pieces' tops at world ~205)
        mist_band(L["l4"], 208, "21434d", "193340", 552, 8)
        moss_strands(L["l3"], 501, 30)
    else:
        calm_band(L["l4"], 0.35)
    moss_strands(L["l4"], 502, 44)
    for n, a in L.items():
        save(a, OUT / f"{n}.png")
    pl, pe, items = play()
    sh = shafts(gaps3)
    for s_ in sh:
        leaf_gap(pl, s_)
    shaft_imgs: list[tuple[np.ndarray, int]] = [shaft_sprite(s) for s in sh]
    chunks = []
    for i in range(len(CHUNK_X) - 1):
        x0, x1 = CHUNK_X[i], CHUNK_X[i + 1]
        ps = OUT / f"s{i}_play.png"
        es = OUT / f"s{i}_play_emit.png"
        save(pl[:, x0:x1].copy(), ps)
        save(pe[:, x0:x1].copy(), es)
        files: list[tuple[Path, int, int]] = []
        for k, (img, sx) in enumerate(shaft_imgs):
            foot = sx + img.shape[1] // 2
            if x0 <= foot < x1:
                # take 3 spot fix: the beam BEHIND the play layer (over a tree's base it read as a pale see-through rectangle), its
                # pool on the ground IN FRONT of it (z -8: the opaque ground hid it at -11)
                for part, z in (("beam", -11), ("pool", -8)):
                    b = np.clip(img, 0, 255).round().astype(np.uint8).copy()
                    if part == "beam":
                        b[FLOOR - 1:] = 0
                    else:
                        b[:FLOOR - 1] = 0
                    b[..., 3] = np.where(b[..., 3] >= 128, 255, 0)
                    p = OUT / f"s{i}_shaft{len(files)}.png"
                    Image.fromarray(b, "RGBA").save(p)
                    files.append((p, sx, z))
        write_chunk(i, x0, x1, ps, es, files, ENEMIES.get(i, []))
        chunks.append({"id": f"s{i}", "path": f"res://rooms/forest/chunks/s{i}.tscn", "x0": x0, "x1": x1})
    # take 3: the code-drawn near trunks (l4) are dropped with the painted bands (their drawn boles read as straight bars cutting the
    # painting); the near depth is the play layer's Ichor trees, the brush and the dark front trunks
    order = ("p0", "gwf", "l3", "l5", "fg") if painted else ("l0", "l1", "l2", "l3", "l4", "l4_emit", "l5", "fg")
    layers = [{"id": n, "path": f"res://art/arenas/forest/{n}.png", "scroll": SCROLL[n.split("_")[0]], "emit": n.endswith("_emit")}
              for n in order]
    data = {"_about": "Run 28 W: the Ichor Forest (tools/r28/w_forest.py writes this file, the art and the chunks). World px; art rows are world y + 360.",
            "floor_y": FLOOR, "land_drop_px": 220, "exit_pad_px": 24, "top": -360, "bottom": 360, "art_y0": Y0, "arena_x0": ARENA_X0,
            "layers": layers, "chunks": chunks,
            "climb": [[x, y] for (x, y) in CLIMB_PATH], "climb_x": [CLIMB["x0"] - 60, CLIMB["wall_x"] + CLIMB["wall_w"]]}
    (ROOT / "rooms" / "forest" / "forest.json").write_text(json.dumps(data, indent=1))
    plates = {n: L[n].shape[1] for n in order if not n.endswith("_emit")}
    m = {"room": "forest", "made_by": "tools/r28/w_forest.py (Run 28 lane W)", "room_w": RW, "floor_y": FLOOR, "plates": plates,
         "parallax": "plate pixel p is on screen at world x = p + L * (1 - scroll), L = the camera's left edge", "items": items}
    (OUT / "props.json").write_text(json.dumps(m, indent=1))
    if "--preview" in sys.argv:
        preview(L, pl, pe, shaft_imgs)
    print("forest ok", {k: v.shape[1] for k, v in L.items()}, "chunks", len(chunks), "shafts", len(sh))


def preview(L: dict[str, np.ndarray], pl: np.ndarray, pe: np.ndarray, shaft_imgs: list[tuple[np.ndarray, int]]) -> None:
    out = ROOT / "proofs" / "r28" / "w" / "forest_preview"
    out.mkdir(parents=True, exist_ok=True)
    for name, cam, cy in (("s0", 0, 180), ("s1", 760, 180), ("s3_up", 1980, -120), ("s5", 3260, 180), ("arena", 3960, 180)):
        img = np.zeros((360, 640, 4), dtype=np.float32)
        img[..., 3] = 255
        top = cy - 180  # the view's top in world y
        for ln in [k for k in ("p0", "l0", "l1", "l2", "l3", "l4", "l5") if k in L]:
            a = L[ln]
            f = SCROLL[ln]
            ox = round(cam * (1 - f)) - cam
            oy = round(top * (1 - f)) - top + Y0
            paste(img, a, ox, oy)
            if ln + "_emit" in L:
                paste(img, L[ln + "_emit"], ox, oy)
        sub = pl[top - Y0: top - Y0 + 360, cam:cam + 640]
        paste(img, sub, 0, 0)
        for (s, sx) in shaft_imgs:
            x = sx - cam
            hs = s[..., 3] > 0
            ys, xs = np.nonzero(hs)
            for y_, x_ in zip(ys, xs):
                yy, xx = y_ - top, x_ + x
                if 0 <= yy < 360 and 0 <= xx < 640:
                    img[yy, xx, :3] = np.clip(img[yy, xx, :3] + s[y_, x_, :3], 0, 255)
        img[FLOOR - 47 - top:FLOOR - top, 300:316, :3] = rgb("8f80f0")
        a = L["fg"]
        paste(img, a, round(cam * (1 - 1.5)) - cam, round(top * (1 - 1.5)) - top + Y0)
        Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").convert("RGB").save(out / f"forest_{name}.png")


if __name__ == "__main__":
    main()
