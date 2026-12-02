#!/usr/bin/env python3
"""Run 18 lane C: the ONE far sky of the finale (art/arenas/shared/s<N>/far.png, 1064 x 496; FINALE_WORLD.md 3), drawn in code: no picture
is read. A dithered vertical gradient, three layers of storm cloud from seeded value noise (each a hard-edged mass with a lit rim and
a dithered underside, never a repeating scallop), the sea of cloud under the horizon (y 300), the far academy on its spine-pillar
(the PixelLab silhouette pl_spires, its castle only, recoloured to the far ramp), and the dead god on the horizon about 880 px from
the left: a colossal skull-and-ribs silhouette drawn here, hidden in the storm at s0, standing black against a lit horizon at s1.
  s0  storm, the god hidden          s1  the god revealed on the lit horizon
  s2  the storm torn open, the moon  s3  the dawn (rose and peach low, the sun is the game's)
    python tools/r18/sky.py
"""
from __future__ import annotations

import math
import random
import sys
import zlib
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402
from kit import Canvas, c  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r19"))
import dead_god  # noqa: E402

GOD19 = True
FLAT = False  ## Run 19 (lane B: ordered dither reads as 2 px dot blocks in the ride's / endings' whole-frame 2x): flat steps, no dither
GOD_ON = False  ## Run 19 (the B2 critic scored the dead god 2 twice; the brief: can't reach 4 -> remove it): far.png has no god; far_god.png
                ## keeps it for F2 WORLD > DEAD GOD (off by default). Run with GOD_ON forced by main() for the _god copies.

ROOT = kit.ROOT
W, H, HORIZON = 1064, 496, 300
GOD_X = 880

STATES = {
    0: {"sky": ["gate_01", "yard_01", "yard_02", "dream_01", "yard_03"], "cloud": [["gate_01", "yard_01", "yard_02", "dream_02"],
        ["yard_01", "yard_02", "yard_03", "dream_03"], ["yard_02", "yard_03", "yard_04", "dream_04"]], "sea": ["gate_01", "yard_01", "yard_02", "dream_02"],
        "god": None, "glow": None},
    1: {"sky": ["gate_01", "yard_01", "yard_02", "yard_03", "yard_04", "dream_04"], "cloud": [["gate_01", "yard_01", "yard_02", "dream_02"],
        ["yard_01", "yard_02", "yard_03", "dream_03"], ["yard_02", "yard_03", "yard_04", "dream_04"]], "sea": ["gate_01", "yard_01", "yard_02", "dream_03"],
        "god": "yard_01", "glow": ["yard_04", "dream_04", "dream_05"]},
    2: {"sky": ["bt_01", "bt_02", "yard_02", "yard_03", "yard_04", "yard_05"], "cloud": [["bt_01", "bt_02", "bt_03", "bt_05"],
        ["bt_02", "yard_02", "yard_03", "dream_03"], ["yard_02", "yard_03", "yard_04", "dream_04"]], "sea": ["gate_01", "yard_01", "yard_03", "dream_03"],
        "god": "yard_01", "glow": ["yard_04", "yard_05", "yard_06"], "moon": True, "rent": True},
    3: {"sky": ["ink", "ink", "gate_01", "yard_01", "dream_01", "dream_02", "dream_03", "yard_05", "yard_07", "yard_08", "yard_09"], "cloud": [["dream_02", "dream_03", "dream_04", "dream_05"],
        ["dream_02", "dream_03", "dream_04", "dream_06"], ["yard_03", "dream_03", "dream_04", "dream_05"]], "sea": ["yard_03", "dream_03", "dream_04", "dream_05"],
        "god": "dream_03", "glow": ["yard_08", "yard_09", "yard_10"]},
}
for k in ("dream_06", "dream_07", "dream_08", "dream_09", "yard_06", "yard_07", "yard_08", "yard_09", "yard_10"):
    kit.P.setdefault(k, {"dream_06": "#8173a6", "dream_07": "#9a8cb8", "dream_08": "#b3a2c4", "dream_09": "#cdb2c0", "yard_06": "#774a78",
                         "yard_07": "#94587a", "yard_08": "#b0687a", "yard_09": "#c97f6e", "yard_10": "#dc9a64"}[k])


def noise2(seed: int, w: int, h: int, cell: int) -> list[list[float]]:
    rng = random.Random(seed)
    gw, gh = w // cell + 3, h // cell + 3
    g = [[rng.random() for _ in range(gw)] for _ in range(gh)]

    def sm(t: float) -> float:
        return t * t * (3 - 2 * t)
    out = [[0.0] * w for _ in range(h)]
    for y in range(h):
        gy, fy = divmod(y / cell, 1)
        gy = int(gy)
        for x in range(w):
            gx, fx = divmod(x / cell, 1)
            gx = int(gx)
            a = g[gy][gx] + (g[gy][gx + 1] - g[gy][gx]) * sm(fx)
            b = g[gy + 1][gx] + (g[gy + 1][gx + 1] - g[gy + 1][gx]) * sm(fx)
            out[y][x] = a + (b - a) * sm(fy)
    return out


def fbm(seed: int, w: int, h: int, cells: list[int], amps: list[float], stretch: float = 2.6) -> list[list[float]]:
    """Fractal value noise, stretched sideways (storm cloud lies in long streaks)."""
    acc = [[0.0] * w for _ in range(h)]
    tot = sum(amps)
    for i, (cl, a) in enumerate(zip(cells, amps)):
        n = noise2(seed * 31 + i, int(w / stretch) + 2, h, cl)
        for y in range(h):
            row, nr = acc[y], n[y]
            for x in range(w):
                row[x] += nr[int(x / stretch)] * a
    for y in range(h):
        acc[y] = [v / tot for v in acc[y]]
    return acc


def _stroke(cv: Canvas, pts: list, w0: float, w1: float, col) -> None:
    """A tapering stroke along a polyline (whole pixels)."""
    n = len(pts) - 1
    for k in range(n):
        (x0, y0), (x1, y1) = pts[k], pts[k + 1]
        steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for t in range(steps + 1):
            u = t / steps
            x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u
            r = (w0 + (w1 - w0) * ((k + u) / n)) / 2.0
            for yy in range(int(y - r), int(y + r) + 1):
                for xx in range(int(x - r), int(x + r) + 1):
                    if (xx - x) ** 2 + (yy - y) ** 2 <= r * r:
                        cv.put(xx, yy, col)


def god(cv: Canvas, col: str, cx: int, base: int, glow: str) -> None:
    """The dead god on the horizon, thousands of metres off: a colossal skeleton kneeling in the sea of cloud, its back bent, its long
    skull bowed to the west; the sky shows between its ribs and through its eye socket. One flat value (a far silhouette)."""
    k = c(col)
    spine = [(cx + 46, base + 10), (cx + 50, base - 40), (cx + 40, base - 90), (cx + 18, base - 126), (cx - 8, base - 140)]
    _stroke(cv, spine, 16, 11, k)
    for i in range(6):  # the ribs: long curves from the spine forward and down, each one a little shorter, with sky between
        sx, sy = cx + 48 - i * 3, base - 34 - i * 16
        ln = 92 - i * 9
        pts = [(sx, sy)]
        for t in range(1, 9):
            u = t / 8.0
            pts.append((sx - ln * u, sy + 30 * u * u + 14 * math.sin(u * 3.0)))
        _stroke(cv, pts, 6, 3, k)
    _stroke(cv, [(cx - 6, base - 138), (cx - 34, base - 118), (cx - 60, base - 70), (cx - 64, base + 10)], 10, 6, k)  # a long arm into the cloud
    # the skull: long, bowed, the jaw hanging
    for y in range(base - 186, base - 128):
        for x in range(cx - 70, cx + 4):
            dx, dy = (x - (cx - 30)) / 38.0, (y - (base - 160)) / 24.0
            if dx * dx + dy * dy <= 1.0 and not (x < cx - 52 and y > base - 150):
                cv.put(x, y, k)
    _stroke(cv, [(cx - 20, base - 140), (cx - 56, base - 126), (cx - 66, base - 118)], 9, 5, k)  # the jaw
    gl = c(glow)
    for y in range(base - 168, base - 158):  # the eye socket: the lit horizon seen through it
        for x in range(cx - 46, cx - 34):
            if ((x - (cx - 40)) / 6.0) ** 2 + ((y - (base - 163)) / 5.0) ** 2 <= 1.0:
                cv.put(x, y, gl)
    for i in range(3):  # three horns of the broken crown
        bx = cx - 10 - i * 18
        _stroke(cv, [(bx, base - 180), (bx + 4, base - 204 - i * 6), (bx + 10, base - 214 - i * 8)], 6, 2, k)


def bank_profile(seed: int, w: int, amp: float, cell: int) -> list[float]:
    n = noise2(seed, w + 4, 2, cell)[0]
    n2 = noise2(seed + 7, w + 4, 2, max(4, cell // 3))[0]
    return [amp * (0.88 * n[x] + 0.12 * n2[x]) for x in range(w)]


# RICH (the lead: "code-drawn noise clouds read as blobs"): the clouds are PixelLab text-only cloud pieces (a bank, a tower, a puff, a
# storm bank, the sea of cloud), palette-snapped per stage (darker and bluer in the storm, rose and peach at dawn), placed by hand.
STAGE_SNAP = {0: dict(gain=0.62, gamma=1.1, warm=0.0), 1: dict(gain=0.72, gamma=1.0, warm=0.0), 2: dict(gain=0.8, gamma=1.0, warm=0.0),
              3: dict(gain=1.05, gamma=0.9, warm=0.18)}
_PC: dict = {}


def _pc(name: str, state: int, k: float = 1.0) -> Image.Image:
    key = (name, state, k)
    if key not in _PC:
        sn = dict(STAGE_SNAP[state])
        sn["gain"] *= k
        im = kit.load_piece(name)
        if name in ("pl_cloud_bank", "pl_cloud_storm", "pl_cloud_tower"):
            h = zlib.crc32(name.encode())  # a stable seed (str hash() is salted per run: the pictures changed every build)
            im = kit.round_ends(kit.ragged_bottom(im, 14, h % 97), h % 31)
        _PC[key] = kit.snap(im, only=kit.CLOUD_FAMILIES, **sn)  # violet / indigo / steel only: a teal cloud reads as a tree
    return _PC[key]


def _piece_clouds(cv: Canvas, state: int, far: bool) -> None:
    if far:  # high, far and dim: banks and towers along the upper sky, gaps between them
        for name, x, y, k in (("pl_cloud_bank", -40, 30, 0.8), ("pl_cloud_tower", 300, -10, 0.75), ("pl_cloud_bank", 560, 50, 0.8),
                              ("pl_cloud_puff", 860, 70, 0.8), ("pl_cloud_storm", 120, 120, 0.85), ("pl_cloud_tower", 700, 110, 0.85),
                              ("pl_cloud_puff", 980, 150, 0.8)):
            if state == 2 and abs(x + 100 - (GOD_X - 130)) < 180 and y < 160:
                continue  # the rent round the moon
            cv.paste(_pc(name, state, k), x, y)
    else:  # low, nearer, bigger: banks sitting on the horizon in front of the god's knees
        for name, x, y, k in (("pl_cloud_bank", -60, HORIZON - 70, 0.95), ("pl_cloud_storm", 420, HORIZON - 80, 0.95),
                              ("pl_cloud_bank", 940, HORIZON - 64, 0.95), ("pl_cloud_puff", 250, HORIZON - 50, 1.0)):
            cv.paste(_pc(name, state, k), x, y)


def _piece_sea(cv: Canvas, state: int) -> None:
    """The sea of cloud under the horizon: rows of the sea piece, each row lower, darker and a little offset (never the same row twice)."""
    for r in range(7):
        y = HORIZON - 10 + r * 28
        k = 1.0 - r * 0.09
        sea = _pc("pl_cloud_sea", state, k)
        off = (r * 137) % 400
        for x in range(-off, cv.w, 400):
            cv.paste(sea, x, y)  # never mirrored: a flipped neighbour made X-shaped symmetry seams in the sea
        # below each row the cloud's own shadow so no sky shows between the rows
        for yy in range(y + 60, min(cv.h, y + 96)):
            for x in range(cv.w):
                if not cv.get(x, yy)[3] or True:
                    pass


def make_flat(state: int) -> Canvas:
    """The same sky drawn in flat steps: every ramp a hard band (no ordered dither), the glow's step edges broken by 1 px, the moon's
    halo one solid ring (Run 19: the ride and the endings are shown in whole-frame 2x)."""
    global FLAT
    orig = kit.ramp_at
    kit.ramp_at = lambda ramp, v, x=0, y=0, dither=True: orig(ramp, v, x, y, False)
    FLAT = True
    try:
        return make(state)
    finally:
        FLAT = False
        kit.ramp_at = orig


def make(state: int) -> Canvas:
    st = STATES[state]
    cv = Canvas(W, H)
    sky = st["sky"]
    for y in range(H):
        v = min(1.0, max(0.0, (y - 20) / (HORIZON + 40)))
        v = v ** (2.2 if state == 3 else 1.4)  # the dawn: night-dark indigo high where the fighters fly (both read against it, as at s0), the rose and peach only near the horizon
        for x in range(W):
            cv.put(x, y, kit.ramp_at(sky, v, x, y))
    if st.get("glow"):
        # Run 19 C (the B1 critic: "a flat, hard-edged orange dome"): the dawn glow is LIGHT, not a disc: wider and lower, its colour
        # coming in over the sky through an ordered-dither falloff (the outer third only a sparse sprinkle, never an edge), the hot
        # band hugging the horizon
        # Run 19 C (lane B's 2x close-ups: the wide checker falloff read as DOTS): stepped bands now, hard tone steps (the glow's three
        # colours), and only 3 px of ordered dither at each step's edge, so it reads as light at 1x and at 2x
        steps = (0.14, 0.34, 0.6)
        def _f(xx: float, yy: float) -> float:  # wide and low: light lying along the horizon, never a dome
            dd = math.hypot((xx - GOD_X) / 640.0, (yy - HORIZON) / 84.0)
            return (1.0 - dd) ** 1.7 if dd < 1.0 else 0.0
        for y in range(HORIZON - 90, HORIZON + 6):
            for x in range(max(0, GOD_X - 650), W):
                f = _f(x, y)
                k = sum(1 for t in steps if f >= t)
                if k == 0:
                    continue
                grad = max(1e-4, math.hypot(_f(x + 1, y) - _f(x - 1, y), _f(x, y + 1) - _f(x, y - 1)) * 0.5)
                px = (f - steps[k - 1]) / grad  # pixels inside this step's edge
                if FLAT:
                    pass  # hard steps only (a broken edge read as a dotted gold row: the walkthrough's check)
                elif px < 3.0 and kit.bayer4(x, y) >= px / 3.0:
                    k -= 1  # the edge's 3 px dither toward the step below
                if k > 0:
                    cv.put(x, y, c(st["glow"][k - 1]))
    if st.get("moon"):
        # the moon in the rent: a dithered halo, the disc with darker maria, a torn cloud crossing its lower half
        mx, my, mr = GOD_X - 130, 120, 22
        for y in range(my - mr - 14, my + mr + 15):
            for x in range(mx - mr - 14, mx + mr + 15):
                d = math.hypot(x - mx, y - my)
                if mr < d <= mr + 14:
                    k = 1.0 - (d - mr) / 14.0
                    if (k > 0.45 if FLAT else kit.bayer4(x, y) < k * 0.55):
                        cv.put(x, y, c("dream_04") if k < 0.6 else c("dream_05"))
        # the maria: one long irregular sea across the upper left and scattered craters (never two round "eyes": it read as a face)
        maria = [(mx - 9 + k * 2, my - 8 + k, 3 + (k % 2)) for k in range(6)] + [(mx + 9, my + 6, 2), (mx + 3, my + 12, 1.5), (mx + 12, my - 2, 1.5)]
        for y in range(my - mr - 1, my + mr + 2):
            for x in range(mx - mr - 1, mx + mr + 2):
                d = math.hypot(x - mx, y - my)
                if d > mr:
                    continue
                col = "steel"
                if any(math.hypot(x - ax, y - ay) < ar for ax, ay, ar in maria):
                    col = "lavender"
                if d > mr - 1.5:
                    col = "lavender" if x < mx else "steel"
                if x > mx + mr * 0.55 and (x + y) % 2 == 0:
                    col = "lavender"  # the terminator, dithered
                cv.put(x, y, c(col))
        for y in range(my + 6, my + 18):  # the torn cloud across its lower edge
            for x in range(mx - mr - 30, mx + mr + 34):
                edge = 4 + int(3 * math.sin(x / 5.0) + 2 * math.sin(x / 2.3))
                if my + 4 + edge <= y <= my + 12 - (1 if x % 7 == 0 else 0):
                    cv.put(x, y, c("yard_02") if y > my + 6 + edge else c("dream_03"))
    # cloud layers: (seed, centre y, half height, threshold, ramp index); density = fbm x a smooth vertical bump (no band edges)
    def clouds(layers: list) -> None:
        for seed, cy, hh, thr, li in layers:
            ramp = st["cloud"][li]
            y0, y1 = cy - hh, cy + hh
            n = fbm(seed, W, y1 - y0 + 1, [72, 28, 10], [1.0, 0.5, 0.22], stretch=2.2)
            def dens(yy: int, x: int) -> float:
                u = (yy / (y1 - y0)) * 2.0 - 1.0
                return n[yy][x] * (1.0 - u * u) ** 0.6
            for yy in range(y1 - y0 + 1):
                y = y0 + yy
                for x in range(W):
                    if st.get("rent") and li < 2 and abs(x - (GOD_X - 130)) < 150 - abs(y - 120) * 0.8:
                        continue
                    v = dens(yy, x)
                    if v <= thr:
                        continue
                    above = dens(yy - 2, x) if yy > 1 else 0.0
                    if above <= thr:
                        col = c(ramp[3]) if dens(yy - 1, x) <= thr else c(ramp[2])  # the moonlit top rim
                    else:
                        depth = min(1.0, (v - thr) * 4.0)
                        col = kit.ramp_at(ramp[:3], 0.9 - 0.7 * (yy / (y1 - y0)) * depth, x, y)
                    cv.put(x, y, col)
    _piece_clouds(cv, state, far=True)
    if st.get("god") and GOD_ON:
        # Run 19 C: the dead god redrawn from PixelLab text-only pieces, hazed into the sky behind it (tools/r19/dead_god.py); Run 18's
        # code-drawn outline (god() above) is no longer drawn. GOD19 = False brings the old one back for a comparison still.
        if GOD19:
            make.god_pieces = dead_god.paint(cv, state, GOD_X, HORIZON)
        else:
            gcv = Canvas(W, H)
            god(gcv, st["god"], GOD_X, HORIZON + 4, st["glow"][1])
            cv.paste(gcv, 0, 0)
    # the far academy on its spine-pillar, west, small and dark
    sp = kit.load_piece("pl_spires").crop((50, 4, 136, 86))
    px = sp.load()
    for y in range(sp.height):
        for x in range(sp.width):
            p = px[x, y]
            if p[3] and kit._lum(p) > 0.30:
                px[x, y] = (0, 0, 0, 0)
    sp = kit.load_piece_img(sp, keep_largest=True)
    sp = kit.recolour(sp, [sky[0], sky[1], sky[1], sky[2]], lo=0.05, hi=0.95)
    cv.paste(sp, 250, HORIZON - sp.height + 12)
    _piece_clouds(cv, state, far=False)
    _piece_sea(cv, state)
    return cv


def main() -> None:
    global GOD_ON
    for s in ([int(a) for a in sys.argv[1:]] or (0, 1, 2, 3)):
        for god_on, name in ((False, "far.png"), (True, "far_god.png")):
            if god_on and s == 0:
                continue  # the storm hides it: no god copy
            GOD_ON = god_on
            make.god_pieces = []
            p = ROOT / ("art/arenas/shared/s%d/%s" % (s, name))
            make(s).save(p)
            extra = list(getattr(make, "god_pieces", [])) if god_on else []
            kit.record(p, "tools/r18/sky.py", ["code: gradient, PixelLab cloud pieces", "pl_spires (castle only)"] + extra)
            print("wrote", p)
    GOD_ON = False


if __name__ == "__main__":
    main()
