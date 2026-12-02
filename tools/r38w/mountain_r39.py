"""Run 39 W: S6's background wall as ROCK BY ROLE and the god's rib as BONE (docs/goal38/WORLD_RULES.md R7, R11; the brief item 3).
  art/arenas/snow/mountain/mid_r38.png + layers_r38.json  (Run 37's mid.png / layers.json stay untouched: R38 SNOW WHOLE OFF = Run 37)
The Run 37 mid band was PixelLab cobble/prison pictures side by side (cobblestone everywhere) with a smooth symmetric pink tube for the rib. Here:
  wall: strata (bands 8-30 px thick, wavy, one of 5 dark tones each), slabs cut in every stratum (60-200 px long joints, never aligned between strata), a lit top edge and a dark under-lip on each stratum,
        fractures that wander down through 2-4 strata, frozen seeps (ice streaks 2-3 px wide from a stratum edge with a Bayer tail). No stones, no bricks.
  rib:  ASYMMETRIC bone: a bezier arch rooted low on the left (thick, a knuckle swelling at the base and a second joint at 47 percent), the right leg thin, TAPERING, ending in a jagged FRACTURE with MARROW
        (dark porous core, a few ichor specks) at the break; growth cracks with frost; lit from the upper left; hazed 60 percent into the wall; palette-snapped.
  python tools/r38w/mountain_r39.py [--preview]
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
import mountain_bands as MB  # noqa: E402
import boss_art as B  # noqa: E402
from snowkit import Pal, Strip, _names, hx, palette  # noqa: E402

BAY = B.BAY


def vnoise(h: int, w: int, cell: int, seed: int) -> np.ndarray:
    g = np.random.RandomState(seed).rand(h // cell + 3, w // cell + 3).astype(np.float32)
    return np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((w + 2 * cell, h + 2 * cell), Image.BICUBIC), dtype=np.float32)[cell:cell + h, cell:cell + w] / 255.0


def wall(w: int, h: int) -> np.ndarray:
    rs = np.random.RandomState(39)
    yy, xx = np.mgrid[0:h, 0:w]
    ramp = [r for r in palette(_names("belltower", 1, 7))]  # dark to mid
    n1 = vnoise(h, w, 90, 1)
    u = yy + 9 * n1 + 2.5 * np.sin(xx / 57.0)  # strata lie nearly level: a gentle undulation, not waves
    th = (9 + 26 * rs.rand(200) ** 1.6).astype(int)
    edges = np.cumsum(th)
    bi = np.searchsorted(edges, u)
    tone = 1 + ((bi * 7919 + 13) % 4)  # 1..4 of the ramp
    Lb = 80 + (bi * 104729) % 190
    ob = (bi * 7777) % 200
    sj = (xx + ob + ((bi * 13 + yy // 7) % 3)) // Lb  # a joint that wanders 0-2 px, never a curve
    tone = tone + ((sj * 31 + bi * 17) % 3 - 1)  # each slab one step lighter or darker than its neighbour
    tone = np.clip(tone, 0, 5)
    up = np.zeros_like(bi)
    up[1:] = bi[:-1]
    dn = np.zeros_like(bi)
    dn[:-1] = bi[1:]
    top_edge = bi != up
    bot_edge = bi != dn
    tone = np.where(top_edge, np.minimum(6, tone + 2), tone)  # the stratum's lit top edge
    tone = np.where(bot_edge & ~top_edge, np.maximum(0, tone - 2), tone)  # its dark under-lip
    joint = ((xx + ob + ((bi * 13 + yy // 7) % 3)) % Lb) < 1
    tone = np.where(joint & ~top_edge, 0, tone)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., :3] = np.array(ramp, dtype=np.uint8)[tone]
    out[..., 3] = 255
    # fractures: wander down through 2-4 strata
    for k in range(w // 300 + 1):
        x = int(rs.randint(40, w - 40))
        y = int(rs.randint(0, h // 2))
        for _ in range(int(rs.randint(70, 220))):
            if 0 <= y < h and 0 <= x < w:
                out[y, x, :3] = ramp[0].astype(np.uint8)
                if rs.rand() < 0.3 and x + 1 < w:
                    out[y, x + 1, :3] = ramp[1].astype(np.uint8)
            y += 1
            x += int(rs.choice([-1, 0, 0, 1]))
    # frozen seeps: ice streaks from a stratum edge, a Bayer tail
    ice = [r.astype(np.uint8) for r in palette(["hollow_05", "hollow_06", "belltower_07"])]
    for k in range(w // 130):
        x = int(rs.randint(10, w - 10))
        ys = np.nonzero(top_edge[:, x])[0]
        if ys.size == 0:
            continue
        y0 = int(ys[rs.randint(0, ys.size)])
        ln = int(rs.randint(40, 130))
        wd = int(rs.randint(2, 4))
        for t in range(ln):
            for dx in range(wd):
                X, Y = x + dx, y0 + t
                if 0 <= X < w and 0 <= Y < h and BAY[Y % 4, X % 4] < 1.0 - t / float(ln) + 0.1:
                    out[Y, X, :3] = ice[0] if dx == 0 else (ice[1] if t < ln * 0.6 else ice[2])
    return out


def _pl(n: int, knot: int, rs: np.random.RandomState) -> np.ndarray:
    """Piecewise-linear noise over n samples, knots every `knot`, values -1..1: angular, never a smooth bulge."""
    k = n // knot + 3
    return np.interp(np.arange(n) / float(knot), np.arange(k), rs.uniform(-1.0, 1.0, k)).astype(np.float32)


def _ramp(i: int, side: float, hw: np.ndarray) -> float:
    return float(hw[i]) * side


def bone(w: int, h: int, seed: int = 53, wmul: float = 1.0, ctrl: tuple | None = None, brk: float = 0.845) -> np.ndarray:
    """Run 39 XR: the rib as BONE, not a pipe. Thin (31 px at the root to ~16 at the break), each edge with its OWN angular wobble (width varies ~45 percent),
    no round bulb: an angular shoulder knuckle with a lit ridge facet, longitudinal fissures + transverse cracks with frost, pits with a lit lip, nicks, a jagged break with a splinter and
    a dark porous marrow. Lit upper left. The colours are chosen from the palette (gate warm greys, belltower frost): no snapping needed. A background: one step under the play layer."""
    rs = np.random.RandomState(seed)
    P0, P1, P2, P3 = (0.52 * w, h + 10.0), (0.40 * w, 0.30 * h), (0.80 * w, -0.02 * h), (0.97 * w, 0.46 * h)
    if ctrl is not None:  # Run 41 A (the Rib Gate): four control points in band pixels, the root off-screen and the break where the rib ends; `wmul` thickens the bone (all its widths and facets)
        P0, P1, P2, P3 = ctrl
    n = 1000
    t = np.linspace(0.0, 1.0, n, dtype=np.float64)
    u = 1.0 - t
    cx = u ** 3 * P0[0] + 3 * u * u * t * P1[0] + 3 * u * t * t * P2[0] + t ** 3 * P3[0]
    cy = u ** 3 * P0[1] + 3 * u * u * t * P1[1] + 3 * u * t * t * P2[1] + t ** 3 * P3[1]
    dx, dy = np.gradient(cx), np.gradient(cy)
    L_ = np.hypot(dx, dy)
    tx, ty = dx / L_, dy / L_
    nx, ny = ty, -tx  # left of travel: the lit (upper/left) side on this arch
    # per-side half widths: a taper, two independent angular wobbles (long + short), a shoulder knuckle at the root (the + side juts, the - side steps), a notch above it
    base = 13.0 - 6.0 * t ** 0.9
    wp = 1.0 + 0.40 * _pl(n, 64, rs) + 0.12 * _pl(n, 16, rs)
    wm = 1.0 + 0.40 * _pl(n, 56, rs) + 0.12 * _pl(n, 14, rs)
    i_ = np.arange(n, dtype=np.float64)

    def trap(a: float, b: float, c: float, d: float) -> np.ndarray:  # 0 at a, 1 at b..c, 0 at d: straight ramps, no curve
        return np.clip(np.minimum((i_ - a) / max(b - a, 1e-6), (d - i_) / max(d - c, 1e-6)), 0.0, 1.0)

    k_p = 8.0 * trap(24, 34, 60, 122)  # sharp facet up, a short flat shoulder, a long slant down
    k_m = 5.0 * trap(44, 50, 64, 100)
    notch = -3.0 * trap(122, 124, 130, 138)
    neck = -3.5 * np.clip(1.0 - i_ / 24.0, 0.0, 1.0)  # the root narrows into the rock: no trunk foot
    hwp = (base * wp + k_p + notch + neck) * wmul + 1.2 + 1.2 * _pl(n, 5, rs)  # + a chipped, faceted edge at 1 px scale
    hwm = (base * wm + k_m + neck) * wmul + 1.2 + 1.2 * _pl(n, 5, rs)
    icut = int(brk * (n - 1))
    # --- raster: nearest centre sample, signed offset along the normal
    best = np.full((h, w), 1e9, dtype=np.float32)
    idx = np.full((h, w), -1, dtype=np.int32)
    sgn = np.zeros((h, w), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for i in range(0, min(n, icut + 16)):
        r = max(hwp[i], hwm[i]) + 2.0
        x0, x1 = int(max(0, cx[i] - r - 1)), int(min(w, cx[i] + r + 2))
        y0, y1 = int(max(0, cy[i] - r - 1)), int(min(h, cy[i] + r + 2))
        if x1 <= x0 or y1 <= y0:
            continue
        sx, sy = xx[y0:y1, x0:x1] - cx[i], yy[y0:y1, x0:x1] - cy[i]
        d = np.sqrt(sx * sx + sy * sy)
        s_ = sx * nx[i] + sy * ny[i]
        inside = np.where(s_ >= 0, s_ <= hwp[i], -s_ <= hwm[i]) & (d < best[y0:y1, x0:x1])
        best[y0:y1, x0:x1][inside] = d[inside]
        idx[y0:y1, x0:x1][inside] = i
        sgn[y0:y1, x0:x1][inside] = s_[inside]
    mask = idx >= 0
    # --- the break: a jagged line across the bone at icut, oblique, with a splinter and a notch
    a_ = (xx - cx[icut]) * tx[icut] + (yy - cy[icut]) * ty[icut]
    v_ = (xx - cx[icut]) * nx[icut] + (yy - cy[icut]) * ny[icut]
    kn = rs.uniform(-4.2, 4.2, 12)
    jag = np.interp((v_ + 18.0) / 3.0, np.arange(12), kn)
    v0, v1 = -0.45 * hwm[icut], 0.5 * hwp[icut]
    brk = 1.5 + 0.55 * v_ + jag + 9.0 * np.clip(1.0 - np.abs(v_ - v0) / 3.2, 0, 1) - 5.0 * np.clip(1.0 - np.abs(v_ - v1) / 2.6, 0, 1)
    mask &= (a_ <= brk) | (idx < icut - 40)  # the break only shapes the last stretch: the oblique term must not eat the root
    # --- surface: lighting from the upper left, a flat bone (not a tube), longitudinal grain, 6-tone warm-grey ramp (gate_03..08)
    I = np.where(mask, idx, 0)
    S = np.where(mask, sgn, 0.0)
    side_hw = np.where(S >= 0, hwp[I], hwm[I])
    sn = np.clip(S / np.maximum(side_hw, 1e-3), -1.0, 1.0)
    fac = nx[I] * -0.62 + ny[I] * -0.78
    lit = np.clip(fac * 1.8, -1.0, 1.0)
    b = 0.41 + 0.27 * sn * lit + 0.05 * fac  # one value step under the play layer: a lower mean and a lower contrast
    # facets of the knuckle: the rising facet faces up-left (lighter), the long slant under the shoulder faces down (darker)
    isk = mask & (S > 0.15 * hwp[I])
    b = np.where(isk & (I >= 24) & (I < 36), b + 0.16, b)
    b = np.where(isk & (I >= 60) & (I < 122), b - 0.10, b)
    g1 = vnoise(h, w, 7, 5)
    strands = np.stack([_pl(n, int(rs.randint(18, 40)), rs) for _ in range(9)])  # grain: 9 strands along the bone, each its own slow noise (streaks, not blocks)
    gsel = np.clip(((sn + 1.0) * 4.5).astype(int), 0, 8)
    b = b + strands[gsel, I] * 0.10 + (g1 - 0.5) * 0.08
    b = b - 0.10 * (yy / float(h))  # hazed down: the root is the darkest
    bay = np.tile(BAY, (h // 4 + 1, w // 4 + 1))[:h, :w]
    ramp = np.array([hx(c) for c in ("383345", "4b4357", "5f5465", "75646f", "8d7578", "a58983")], dtype=np.uint8)  # gate_04..09 (Run 40 B: one ramp step warmer: it read mauve-grey, bone reads ivory)
    tone = np.clip(np.floor(b * 6.0 + (bay - 0.5) * 0.9), 0, 5).astype(int)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[mask, :3] = ramp[tone[mask]]
    out[mask, 3] = 255

    def put(x: int, y: int, col: str | np.ndarray, only_inside: bool = True) -> None:
        if 0 <= x < w and 0 <= y < h and (mask[y, x] or not only_inside):
            out[y, x, :3] = hx(col).astype(np.uint8) if isinstance(col, str) else col

    ink, ink2, lip, frost, frost2 = "1d1b29", "292636", "8d7578", "767f9e", "5e6a90"  # gate_02, gate_03, gate_08 (Run 40 B: was gate_07), belltower_09, belltower_08
    crack = np.zeros((h, w), dtype=bool)

    def pix(i: int, s: float) -> tuple[int, int]:
        return int(round(cx[i] + nx[i] * s)), int(round(cy[i] + ny[i] * s))

    # longitudinal fissures: along the grain, broken, wandering a little
    for _ in range(10):
        i0 = int(rs.randint(40, icut - 80))
        s0 = float(rs.uniform(-0.6, 0.6)) * (hwp[i0] if rs.rand() < 0.5 else hwm[i0])
        ln = int(rs.randint(25, 85))
        s = s0
        gap = 0
        for k in range(ln):
            i = i0 + k
            if i >= icut - 6:
                break
            s += float(rs.choice([-0.4, 0.0, 0.0, 0.4]))
            if gap > 0:
                gap -= 1
                continue
            if rs.rand() < 0.03:
                gap = int(rs.randint(1, 3))
            x, y = pix(i, s)
            if 0 <= x < w and 0 <= y < h and mask[y, x]:
                crack[y, x] = True
    # transverse cracks: from an edge across, jagged, oblique, one branch each
    for _ in range(14):
        i0 = int(rs.randint(70, icut - 14))
        sd = 1.0 if rs.rand() < 0.5 else -1.0
        s = sd * (hwp[i0] if sd > 0 else hwm[i0]) * 0.96
        ln = float(rs.uniform(0.4, 0.95)) * (hwp[i0] + hwm[i0]) * 0.5
        sl = float(rs.uniform(-0.45, 0.45))
        i = float(i0)
        for k in range(int(ln * 1.3)):
            s -= sd * 0.75
            i += sl + float(rs.choice([-0.5, 0.0, 0.0, 0.5]))
            x, y = pix(int(round(i)), s)
            if 0 <= x < w and 0 <= y < h and mask[y, x]:
                crack[y, x] = True
            if k == int(ln * 0.5):  # the branch
                bi, bs = i, s
                for kk in range(int(ln * 0.5)):
                    bs -= sd * 0.4
                    bi += 0.9 * (1 if rs.rand() < 0.5 else -1) * 0.5 + sl
                    x, y = pix(int(round(bi)), bs)
                    if 0 <= x < w and 0 <= y < h and mask[y, x]:
                        crack[y, x] = True
    # the knuckle's ridge: a lit line along the shoulder's plateau, a dark crease under it
    for i in range(34, 70):
        for s_, col in ((0.80, "a58983"), (0.58, ink2)):
            x, y = pix(i, s_ * hwp[i])
            put(x, y, col)
    # pits: small ones with a lit lower-right lip, a few bigger ones
    ys, xs = np.nonzero(mask)
    pick = rs.choice(len(ys), size=min(420, len(ys)), replace=False)
    for q, j in enumerate(pick):
        y, x = int(ys[j]), int(xs[j])
        if out[y, x, 0] == 0 or crack[y, x]:
            continue
        big = q < 26
        if big:
            for oy in range(0, 3):
                for ox in range(0, 3 if q % 2 else 2):
                    put(x + ox, y + oy, ink2)
            for ox in range(0, 4 if q % 2 else 3):
                put(x + ox, y + 3 - (1 if q % 2 == 0 else 0), lip)
        else:
            put(x, y, ink2)
            if rs.rand() < 0.5:
                put(x + 1, y + 1, lip)
    # cracks drawn: dark core, a lit lip below-right, frost flecks inside
    cy_, cx_ = np.nonzero(crack)
    for y, x in zip(cy_.tolist(), cx_.tolist()):
        r = (x * 2654435761 ^ y * 40503) % 100
        put(x, y, frost if r < 22 else (frost2 if r < 34 else ink))
        if r >= 34 and not crack[min(h - 1, y + 1), x] and r % 3 != 0:
            put(x, y + 1, lip)
        if r < 12 and not crack[y, min(w - 1, x + 1)]:
            put(x + 1, y, frost2)
    # silhouette: nicks, a lit rim on the upper-left edge, a dark rim on the lower-right edge
    m = mask.copy()
    ye, xe = np.nonzero(m & ~(np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1)))
    for j in rs.choice(len(ye), size=min(34, len(ye)), replace=False):
        y, x = int(ye[j]), int(xe[j])
        if a_[y, x] > brk[y, x] - 14:
            continue
        r_ = int(rs.randint(1, 3))
        for oy in range(-r_ + 1, r_):
            for ox in range(-r_ + 1, r_):
                if abs(ox) + abs(oy) < r_ + 1 and 0 <= y + oy < h and 0 <= x + ox < w:
                    mask[y + oy, x + ox] = False
                    out[y + oy, x + ox] = 0
    m = mask
    upm, lfm, dnm, rtm = np.roll(m, 1, 0), np.roll(m, 1, 1), np.roll(m, -1, 0), np.roll(m, -1, 1)
    rim_l = m & (~upm | ~lfm)
    rim_d = m & (~dnm | ~rtm) & ~rim_l
    out[rim_l, :3] = ramp[4]  # gate_07: the lit edge (the very brightest is only the knuckle ridge and the break's lip)
    out[rim_d, :3] = ramp[1]  # gate_04
    # marrow at the break: a dark porous core, trabecula specks, the cortex's lit lip along the break
    prof = rs.uniform(-3.0, 3.0, 8)
    depth = 15.0 + 1.4 * np.interp((v_ + 12.0) / 3.0, np.arange(8), prof)
    core = mask & (idx >= icut - 40) & (a_ > brk - depth) & (sn > -0.7) & (sn < 0.66)
    ys2, xs2 = np.nonzero(core)
    for y, x in zip(ys2.tolist(), xs2.tolist()):
        r_ = ((x * 2654435761) ^ (y * 40503) >> 3) % 20
        put(x, y, "13121c" if r_ < 9 else ("1d1b29" if r_ < 16 else ("383345" if r_ < 19 else "4b4357")))
    lipm = mask & (idx >= icut - 40) & (a_ > brk - 1.6) & (a_ <= brk)
    out[lipm & (v_ > -1.0), :3] = ramp[5]
    out[lipm & (v_ <= -1.0), :3] = ramp[3]
    out[..., 3] = np.where(mask, 255, 0).astype(np.uint8)
    return out


S6_RIB_W = 1.9  # Run 41 A


def build(preview: bool = False) -> None:
    f = MB.SC["mid"]
    w, h = MB.dims(f)
    out = wall(w, h)
    ys = np.arange(h)[:, None]
    fac = np.clip(1.15 - (ys / float(h)) * 0.7, 0.35, 1.0) * np.ones((1, w))
    out[..., :3] = B.fade_down(out, fac, MB.MID_PAL)
    rib = bone(w, h, wmul=S6_RIB_W)  # Run 41 A: thicker (the Rib Gate's rib is the same bone: a smooth 31 px band read as a pipe at 1x)
    m = rib[..., 3] > 0
    out[m, :3] = rib[m, :3]
    d = ROOT / "art" / "arenas" / "snow" / "mountain"
    st = Strip(*Image.fromarray(out).size)
    st.im = Image.fromarray(out)
    st.save(d / "mid_r38.png")
    layers = json.loads((d / "layers.json").read_text(encoding="utf-8"))
    for ly in layers["layers"]:
        if ly["id"] == "mid":
            ly["path"] = "res://art/arenas/snow/mountain/mid_r38.png"
    layers["_about"] = "Run 39 W: Run 37's layers with the mid band's wall as strata/slabs and the rib as asymmetric bone (tools/r38w/mountain_r39.py)."
    (d / "layers_r38.json").write_text(json.dumps(layers, indent=1), encoding="utf-8")
    print("mid_r38", out.shape)
    if preview:
        Image.fromarray(out).save(ROOT / "proofs" / "r39" / "w" / "mountain_mid_preview.png")


if __name__ == "__main__":
    build("--preview" in sys.argv)
