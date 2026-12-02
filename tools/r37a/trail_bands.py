"""Run 37 lane A: the Trail's bands (S1 the Fir Line + S2 the Cairn Trail, one scene 11520 x 720, W's TRAIL scene) from PixelLab pieces.
  python tools/r37a/trail_bands.py            -> art/arenas/snow/trail/{sky_warm,sky_cool,far,mid,near}.png + front/*.png + layers.json + provenance
  python tools/r37a/trail_bands.py preview    -> proofs/r37/a/trail_prev/*.png (640x360 frames at chosen camera states, the hero beside for scale)
Geometry (docs/goal37/SNOW_LOOK_RULES.md S3; W's message 23:00): world y -360..360, walk line row 680 = y 320; S1 x 0..5119 floor rises 320 -> -40; S2 floor -40.
A band at scroll f sits at holder (cam_left*(1-f), cam_top*(1-f)); a picture at local y shows its row r at screen y + r - f*cam_top. We set y = -360*f so a band's row r IS the
S2 screen row (cam_top = -360); at S1's start (cam_top 0) every band reads 360*f rows lower in its picture. A strip's width = 640 + f*(place_w - 640).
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
from rib import make_far as rib_make  # noqa: E402
from snowkit import (BAND_PAL, ICE, OUT, ROOT, SKY_PAL, SNOW_PAL, Pal, Strip, crossfade_x, extend_down, grade, hx, load, skyline, stats, trim, _names)  # noqa: E402

ARCH_PAL = Pal(_names("belltower", 1, 10) + _names("dream", 3, 7) + ["ichor_1"])  # the bone: dusty lavender ivory, never the tan/cream that would read as the parry gold
FAR_PAL = Pal(_names("belltower", 1, 10) + _names("dream", 3, 6) + ["gate_09"])  # the ladder: a band back never brighter than the one in front of it (the hero stays the brightest)
MID_PAL = Pal(_names("belltower", 1, 9) + _names("dream", 3, 5))
NEAR_PAL = Pal(_names("belltower", 1, 8) + _names("dream", 3, 5))

PLACE_W = 11520
S1_W = 5120
SCROLL = {"sky": 0.0117, "far": 0.125, "mid": 0.30, "near": 0.55, "front": 1.4}
# W's camera (measured in the real scene): the floor stands at screen row ~222 once the camera has risen (limit_bottom 360 clamps cam_top at 0 while the floor is low), so
#   cam_top(x) = min(0, floor_y(x) - 222); S1's floor rises (0,320) .. (2000,224) .. (3200,164) .. (3840,84) .. (4240,4) .. (5120,-40), S2 flat at -40.
CAM_FLOOR_ROW = 222.0
S1_FLOOR = [(0, 320), (640, 320), (1100, 280), (1360, 280), (1360, 248), (1560, 248), (1560, 224), (2000, 224), (2560, 224), (3200, 164), (3840, 84), (3960, 84), (3960, 44), (4100, 44), (4100, 4), (4240, 4), (4240, -36), (5120, -40)]
# a band's picture y: its rows sit so that at S1's start (cam_top 0) the near firs' feet (row 470) stand on the floor (screen 320), the mid ridge's base is at screen 290, the far ridge's base at 230;
# at S2 (cam_top -262) every band is f * 262 px lower on the screen than at S1's start (the climb: the far wall sinks least).
LAYER_Y = {"sky": -4, "far": -115, "mid": -110, "near": -150}
BL = (2.0, -7.0)  # the push toward blue-violet (a, b in Lab)
DIR = OUT / "trail"
LOG: list[dict] = []



# the value ladder (SNOW_LOOK_RULES S2): far = light, cool, low contrast (close to the sky's horizon); mid darker; near the darkest, with a warm rim from the low sun notch
LADDER = {
    "far": dict(fog="7a84a4", haze=0.58, lscale=0.7, loff=14, chroma=0.7),
    "mid": dict(fog="3a4673", haze=0.38, lscale=0.62, loff=3, chroma=0.7),
    "near": dict(fog="151a38", haze=0.30, lscale=0.5, loff=0, chroma=0.6),
}
RIM = "a58983"  # gate_09, the dusk's rose: a 1 px rim on the sun-facing (top, upper-left) edges of the near silhouettes


def rim(p: Image.Image, col: str = RIM, every: int = 1) -> Image.Image:
    a = np.array(p)
    al = a[..., 3] > 0
    up = np.roll(al, 1, axis=0)
    up[0] = False
    left = np.roll(al, 1, axis=1)
    left[:, 0] = False
    edge = al & (~up | (~left & np.roll(~up, 0, axis=0)))
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    keep = edge & (((xx + yy) % every) == 0)
    a[keep, :3] = hx(col).astype(np.uint8)
    return Image.fromarray(a)


def sun_notch(w: int = 640, h: int = 78) -> Image.Image:
    """The low sun's glow behind the far wall: horizontal strata (cream at the horizon -> amber-rose -> mauve -> violet), the stratum edges Bayer-dithered and both ends
    stippled away by a falling density (alpha 0/255, no hard side). No concentric rings: a sunset, never an orb."""
    cols = ["cf9d68", "bd9d8a", "a58983", "8d7578", "75646f", "5f5465", "4b4357"]
    tops = [4, 10, 18, 28, 40, 54, 72]  # rows above the horizon where each stratum ends
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    out = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        up = (h - 1) - y
        i = next((k for k, t in enumerate(tops) if up < t), -1)
        if i < 0:
            continue
        for x in range(w):
            ax = abs(x - w / 2.0) / (w / 2.0)
            dens = max(0.0, min(1.0, 1.5 * (1.0 - ax))) ** 1.3 * (1.0 - 0.35 * (i / 6.0)) * max(0.0, min(1.0, (tops[-1] - up) / 22.0)) ** 0.8  # the top stipples away
            if bay[y % 4, x % 4] >= dens:
                continue
            col = cols[i]
            if i > 0 and up < tops[i - 1] + 3 and bay[(y + 2) % 4, x % 4] < 0.5:
                col = cols[i - 1]
            out[y, x, :3] = hx(col).astype(np.uint8)
            out[y, x, 3] = 255
    return Image.fromarray(out)


def carve_valley(im: Image.Image, x0: int, x1: int, x2: int, x3: int, floor_row: int, ramp: int = 170) -> Image.Image:
    """Make the pass: the ridge strip has no pieces between x0 and x3 (the caller skipped them); the skyline of the last piece before the gap slides (a smoothstep over
    `ramp` columns) down to floor_row exactly where its picture ends, and the first piece after the gap climbs from floor_row the same way, so no piece ends in a vertical wall."""
    a = np.array(im)
    h, w = a.shape[:2]
    has = (a[..., 3] > 0).any(0)
    xe = next((x for x in range(x0, x3) if not has[x]), x1)  # the first empty column: the left piece ends here
    xs = next((x for x in range(x3, x0, -1) if not has[x]), x2) + 1  # the first column of the right piece
    for x in range(max(0, xe - ramp), xe):
        t = (x - (xe - ramp)) / float(ramp)
        k = t * t * (3 - 2 * t)
        col = a[:, x, 3] > 0
        if col.any():
            top = int(np.argmax(col))
            if floor_row > top:
                a[top:int(top + (floor_row - top) * k), x, 3] = 0
    for x in range(xs, min(w, xs + ramp)):
        t = (xs + ramp - x) / float(ramp)
        k = t * t * (3 - 2 * t)
        col = a[:, x, 3] > 0
        if col.any():
            top = int(np.argmax(col))
            if floor_row > top:
                a[top:int(top + (floor_row - top) * k), x, 3] = 0
    return Image.fromarray(a)


def solidify(im: Image.Image, skin: int, steps: list[tuple[int, str]], fade: int = 28) -> Image.Image:
    """Skin + body: every column keeps the pictures' own pixels for `skin` rows under its topmost opaque pixel, the skin's last `fade` rows dissolve (a 4x4 Bayer
    threshold, whole pixels) into the body, and below is one flat body [(rows, hex), ...] (the last repeats): overlapped pieces never leave a vertical wall."""
    a = np.array(im)
    h, w = a.shape[:2]
    opaque = a[..., 3] > 0
    top = np.where(opaque.any(0), opaque.argmax(0), h)
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    first = hx(steps[0][1]).astype(np.uint8)
    for x in range(w):
        y0 = int(top[x])
        if y0 >= h:
            continue
        ys = y0 + skin - fade
        for y in range(max(0, ys), min(h, y0 + skin)):
            t = (y - ys + 1) / float(fade)
            if bay[y % 4, x % 4] < t:
                a[y, x, :3] = first
                a[y, x, 3] = 255
        y = y0 + skin
        for n, col in steps:
            y1 = h if n < 0 else min(h, y + n)
            a[y:y1, x, :3] = hx(col).astype(np.uint8)
            a[y:y1, x, 3] = 255
            y = y1
            if y >= h:
                break
    return Image.fromarray(a)


def smooth_bone(p: Image.Image, r: int = 5) -> Image.Image:
    """Morphological opening of the silhouette (erode then dilate by r): removes the vertebra nubs along the rib's back so it reads as one tapering curve."""
    a = np.array(p)
    m = a[..., 3] > 0
    def shift(arr, dx, dy):
        out = np.zeros_like(arr)
        h, w = arr.shape
        out[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = arr[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
        return out
    offs = [(dx, dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if dx * dx + dy * dy <= r * r + 1]
    er = m.copy()
    for dx, dy in offs:
        er &= shift(m, dx, dy)
    di = np.zeros_like(m)
    for dx, dy in offs:
        di |= shift(er, dx, dy)
    keep = di & m
    a[~keep, 3] = 0
    return Image.fromarray(a)


def band_w(f: float) -> int:
    return int(math.ceil(640 + f * (PLACE_W - 640)))


def floor_y(x: float) -> float:
    pts = S1_FLOOR
    if x >= pts[-1][0]:
        return pts[-1][1]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= x <= x1:
            return y0 if x1 == x0 else y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return 320.0


def cam_top(x: float) -> float:
    return min(0.0, floor_y(x) - CAM_FLOOR_ROW)


def band_h(f: float) -> int:
    return {0.0117: 372, 0.125: 482, 0.30: 480, 0.55: 566}.get(f, int(round(360 + 360 * f)) + 8)


def soft_edges(p: Image.Image, n: int = 64, slope: float = 1.5) -> Image.Image:
    """A ridge piece's outer columns slope down (the skyline falls toward each end), so overlapped neighbours meet in a valley, never a vertical wall."""
    a = np.array(p)
    h, w = a.shape[:2]
    for d in range(n):
        k = int((n - d) * slope)
        for x in (d, w - 1 - d):
            col = a[:, x, 3] > 0
            if not col.any():
                continue
            f = int(np.argmax(col))
            a[f:f + k, x, 3] = 0
    return Image.fromarray(a)


def col_of(f: float, x_hero: float) -> float:
    """The band column that sits at the screen's centre when the hero stands at world x_hero (cam_left = x - 320)."""
    return 320 + f * (x_hero - 320)


def G(name: str, **kw) -> Image.Image:
    return grade(load(name), **kw)


def note(strip: str, pieces: list[str], what: str) -> None:
    LOG.append({"asset": strip, "pieces": pieces, "tool": "create_image_pixen (PixelLab, 1 generation each), snapped by tools/r37a/snowkit.py", "note": what})


# ---------------------------------------------------------------------------------------------------------------------------------------------------------
def fill_below(st: Strip, row: int, rgb: str) -> None:
    arr = np.array(st.im)
    f = hx(rgb).astype(np.uint8)
    reg = arr[row:, :, :]
    m = reg[..., 3] == 0
    reg[m, :3] = f
    reg[m, 3] = 255
    arr[row:, :, :] = reg
    st.im = Image.fromarray(arr)


def bottom_colour(p: Image.Image) -> str:
    a = np.array(p)
    rows = a[-6:, :, :]
    m = rows[..., 3] > 0
    c = np.median(rows[m][:, :3], axis=0).astype(int)
    return "%02x%02x%02x" % tuple(c)


def sky(warm: bool) -> Image.Image:
    """768 x 372: ONE PixelLab sky (the sky's scroll is 0.0117: a 640 window slides 127 px over the whole 11520 px place, so no stitch is needed).
    warm = the climb-out's dusk (S1's first screens), cool = the rest; the game dissolves cool over warm by the camera's x (SnowLook)."""
    w, h = 768, 372
    name = "sky_t2" if warm else "sky_t5"
    kw = dict(haze=0.0 if warm else 0.22, lscale=0.58 if warm else 0.5, loff=7 if warm else 6, chroma=0.85 if warm else 0.75, push_ab=BL, pal=SKY_PAL, warm_keep=0.75 if warm else 0.3)
    g = G(name, **kw)
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    i = np.array(g.convert("RGB"))
    arr[:340] = i
    arr[340:] = i[339:340]
    note("sky_warm" if warm else "sky_cool", [name], "one sky picture, graded")
    return Image.fromarray(arr).convert("RGBA")


def far_band() -> Image.Image:
    f = SCROLL["far"]
    w, h = band_w(f), band_h(f)
    rnd = random.Random(3701)
    L = LADDER["far"]
    kw = dict(push_ab=BL, pal=FAR_PAL, **L)
    mtn = [soft_edges(G(n, **kw), 48, 0.5) for n in ("farmtn_t1", "farmtn_t2", "farmtn_t4")]
    ridge = soft_edges(G("farridge_t3", **dict(kw, haze=L["haze"] - 0.1)), 40, 0.5)
    body = [(30, "5e6a90"), (-1, "4a577f")]
    base = Strip(w, h)  # the sun notch behind the wall, at the Rib Gate's column
    notch = sun_notch()
    base.paste(notch, 1160 - notch.width // 2, 300 - notch.height + 10)
    back = Strip(w, h)
    x = -80
    k = 0
    while x < w:  # the back row: the high peaks, bottoms at row 290 (a valley at the Rib Gate: the sun notch shows)
        p = mtn[k % len(mtn)]
        if not (x + p.width > 940 and x < 1380):
            back.paste(p, x, 290 - p.height, flip=(k % 3 == 2))
        x += p.width - rnd.randint(40, 90)
        k += 1
    back.im = solidify(carve_valley(back.im, 850, 1030, 1320, 1500, 290), 70, body)
    # the landmarks: the Rib Gate (one arch: S1's end sees it first, S2 walks toward it) and the frozen waterfall's cliff (seen from S2's screen 8 on)
    arch = rib_make()  # drawn in code (tools/r37a/rib.py): ONE asymmetric rib, a thick knuckle rooted on the left, tapering to a broken tip in the air, huge and low contrast, behind the peaks
    falls = soft_edges(trim(G("falls_t1", **dict(kw, haze=L["haze"] - 0.05))), 56, 1.2)
    marks = Strip(w, h)
    marks.paste(falls, 1700 - falls.width // 2, 340 - falls.height)
    front = Strip(w, h)
    x = -120
    low = soft_edges(G("hills_t1", **dict(kw, haze=L["haze"] - 0.1)), 64, 1.4)
    while x < w:  # the front row: darker ridges with their tree lines, bottoms at row 345 (low hills at the Rib Gate)
        p = low if (x + ridge.width > 940 and x < 1380) else ridge
        front.paste(p, x, 345 - p.height, flip=(rnd.random() < 0.5))
        x += p.width - rnd.randint(30, 80)
    front.im = solidify(front.im, 60, body)
    out = base.im.copy()
    ribl = Strip(w, h)
    ribl.paste(arch, 640, 26)  # the knuckle (local 40, 308) lands at (680, 334): ROOTED BEHIND the left peaks (they hide it), the bone towers over them and its tip hangs over the pass
    out.alpha_composite(ribl.im)
    for layer in (back.im, marks.im, front.im):
        out.alpha_composite(layer)
    st = Strip(w, h)
    st.im = out
    fill_below(st, 345, bottom_colour(ridge))
    note("far", ["farmtn_t1", "farmtn_t2", "farmtn_t4", "farridge_t3", "rib.py (drawn)", "falls_t1"], "the far wall: light cool peaks (haze 0.5), the sun notch glow (scripted bands), the Rib Gate arch and the frozen waterfall cliff")
    return st.im


def mid_band() -> Image.Image:
    f = SCROLL["mid"]
    w, h = band_w(f), band_h(f)
    st = Strip(w, h)
    rnd = random.Random(3702)
    kw = dict(push_ab=BL, pal=MID_PAL, **LADDER["mid"])
    dense = soft_edges(G("firdense_t2", **kw), 28, 0.6)
    hill = soft_edges(G("firhill_t1", **kw), 40)
    sparse = soft_edges(G("firsparse_t3", **kw), 40)
    small = G("firsmall_t1", **kw)
    slope = [soft_edges(G("slope_t1", **kw), 72, 1.8), soft_edges(G("rslope_t2", **kw), 72, 1.8), soft_edges(G("farmtn_t4", **dict(kw, haze=0.3)), 64, 1.4), soft_edges(G("hills_t1", **kw), 64, 1.4)]
    s1_end = int(col_of(f, S1_W))
    pieces: list[tuple[Image.Image, int, int, bool]] = []
    x = -60
    while x < w:
        prog = min(1.0, max(0.0, x / max(1, s1_end)))
        if x < s1_end:  # S1: the fir crowd, thinning toward the tree line
            p = dense if rnd.random() < 0.8 - 0.6 * prog else (hill if rnd.random() < 0.65 else sparse)
            base = 400 + rnd.randint(-10, 10)
        else:  # S2: bare slopes, the odd stand of firs
            p = slope[rnd.randrange(len(slope))] if rnd.random() < 0.8 else (small if rnd.random() < 0.55 else hill)
            base = 392 + rnd.randint(-6, 6)
        pieces.append((p, x, base - p.height, rnd.random() < 0.5))
        x += p.width - rnd.randint(60, 150)
    for p, px, py, fl in pieces:
        st.paste(p, px, py, flip=fl)
    st.im = solidify(st.im, 64, [(36, "2c3764"), (60, "222b54"), (-1, "1a2142")])
    note("mid", ["firdense_t2", "firhill_t1", "firsparse_t3", "firsmall_t1", "slope_t1", "rslope_t2", "farmtn_t4", "hills_t1"], "mid ridges: fir crowds -> bare slopes")
    return st.im


def near_band() -> Image.Image:
    f = SCROLL["near"]
    w, h = band_w(f), band_h(f)
    st = Strip(w, h)
    rnd = random.Random(3703)
    kw = dict(push_ab=BL, pal=NEAR_PAL, **LADDER["near"])
    firs = [rim(G("fir_t4", **kw)), rim(G("firpair_t1", **kw)), rim(G("firsmall_t1", **kw))]
    rocks = {"spire": rim(G("spire_t1", **kw)), "pile": rim(G("boulders_t1", **kw)), "tall": rim(G("rocks_t2", warm_keep=0.2, **kw)), "slate": rim(G("boulder_c", **kw)),
             "drift": rim(G("drift_a", **kw)), "bank": rim(G("bank_a", **kw)), "tree": rim(G("deadtree_a", **kw))}
    s1_end = int(col_of(f, S1_W))
    x = -60
    prev = ""
    while x < w:
        prog = x / max(1, s1_end)
        if x < s1_end:
            if rnd.random() < max(0.35, 0.95 - 0.6 * prog):
                kind = "fir%d" % rnd.randrange(3)
                p = firs[int(kind[3])]
                base = 470 + rnd.randint(0, 80)  # trunks well below the walk line: at S1's start they stand behind him, as the camera climbs they sink
            else:
                kind = rnd.choice(["spire", "pile", "slate", "bank", "drift", "tree"])
                p = rocks[kind]
                base = 420 + rnd.randint(0, 50)
            step = rnd.randint(120, 260)
        else:  # S2: open ground, few things, never the same twice running
            opts = [k for k in ("spire", "pile", "tall", "slate", "bank", "drift", "tree") if k != prev]
            kind = rnd.choice(opts)
            p = rocks[kind]
            base = 400 + rnd.randint(-6, 70)  # some partly buried
            step = rnd.randint(620, 1250)
        if kind == prev and kind.startswith("fir"):
            x += 40
        st.paste(p, x, base - p.height, flip=(rnd.random() < 0.5))
        prev = kind
        x += step
    fill_below(st, 470, "131833")
    note("near", ["fir_t4", "firpair_t1", "firsmall_t1", "spire_t1", "boulders_t1", "rocks_t2", "boulder_c", "drift_a", "bank_a", "deadtree_a"], "near band: dark fir mass thinning to varied rocks, drifts, a dead tree; sparse in S2")
    return st.im


FRONT_PAL = Pal(_names("belltower", 1, 5))
FRONT_X = [900, 1900, 3100, 4200, 4900]  # hero x where a laden branch crosses the top of the view (S1 only: the firs thin out toward S2)


def front_pieces() -> list[dict]:
    """The front band (scroll 1.4) is sparse: a few dark laden branches hanging from the top edge, each its own small picture (a whole strip would be 15872 px)."""
    f = SCROLL["front"]
    out = []
    br = trim(G("branch_t1", haze=0.0, lscale=0.42, loff=1, chroma=0.5, push_ab=BL, pal=FRONT_PAL)).crop((0, 0, 256, 110))
    DIR.joinpath("front").mkdir(parents=True, exist_ok=True)
    for i, xh in enumerate(FRONT_X):
        flip = i % 2 == 1
        im = br.transpose(Image.FLIP_LEFT_RIGHT) if flip else br
        path = DIR / "front" / ("branch_%d.png" % i)
        a = np.array(im)
        a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
        Image.fromarray(a).save(path, optimize=True)
        t = cam_top(float(xh))
        sx = [80, 400, 150, 380, 120][i]  # the screen x where its left edge sits when the hero is at xh
        out.append({"id": "front_branch_%d" % i, "path": "res://art/arenas/snow/trail/front/branch_%d.png" % i, "scroll": f, "x": int(round(320 + f * (xh - 320) + sx - 320)), "y": int(round(f * t))})  # screen y of the branch top = y - f * cam_top = 0 at that hero x
    note("front", ["branch_t1"], "laden branches (top 110 rows), dark")
    return out


# ---------------------------------------------------------------------------------------------------------------------------------------------------------
def build() -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    layers = []
    for name, im, f in [("sky_warm", sky(True), SCROLL["sky"]), ("sky_cool", sky(False), SCROLL["sky"]), ("far", far_band(), SCROLL["far"]), ("mid", mid_band(), SCROLL["mid"]),
                        ("near", near_band(), SCROLL["near"])]:
        st = Strip(*im.size)
        st.im = im
        st.save(DIR / (name + ".png"))
        layers.append({"id": name, "path": "res://art/arenas/snow/trail/%s.png" % name, "scroll": f, "x": 0, "y": LAYER_Y["sky" if name.startswith("sky") else name]})
        print(name, im.size, stats(im, name))
    layers += front_pieces()
    (DIR / "layers.json").write_text(json.dumps({"_about": "Run 37 A: the Trail's painted bands (docs/goal37/SNOW_LOOK_RULES.md S3). Row r of a band = the S2 screen row; y = -360 * scroll.", "layers": layers}, indent=1), encoding="utf-8")
    prov = ROOT / "art" / "kit" / "provenance.json"
    try:
        d = json.loads(prov.read_text(encoding="utf-8")) if prov.exists() else {}
    except Exception:
        d = {}
    d["snow_trail"] = LOG
    prov.write_text(json.dumps(d, indent=1), encoding="utf-8")


# ---------------------------------------------------------------------------------------------------------------------------------------------------------
def hero_frame() -> Image.Image:
    im = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "idle.png").convert("RGBA")
    return im.crop((0, 0, 64, 64))


def floor_y_of(x: float) -> float:
    return 320 - 360 * min(1.0, x / (S1_W - 1))


def render(x_hero: float, out: Path, fade_warm: float | None = None) -> None:
    """One 640x360 frame: the bands at the hero's x (camera follows the floor), a plain snow plate for the play layer, the hero."""
    fy = floor_y_of(x_hero)
    cam_top = max(-360.0, min(0.0, fy - 320.0))
    cam_left = max(0.0, min(PLACE_W - 640.0, x_hero - 320.0))
    frame = Image.new("RGBA", (640, 360), (0, 0, 0, 255))
    wl = max(0.0, min(1.0, 1.0 - (x_hero - 600.0) / 1800.0)) if fade_warm is None else fade_warm
    for name, f in [("sky_warm", SCROLL["sky"]), ("sky_cool", SCROLL["sky"]), ("far", SCROLL["far"]), ("mid", SCROLL["mid"]), ("near", SCROLL["near"])]:
        im = Image.open(DIR / (name + ".png")).convert("RGBA")
        sx = int(round(-f * cam_left))
        sy = int(round(-360 * f + 0 - f * cam_top))
        if name == "sky_cool":
            # a stepped dissolve over the warm sky by x (16 steps)
            lv = round((1.0 - wl) * 16) / 16.0
            bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
            tmp = Image.new("RGBA", (640, 360), (0, 0, 0, 0))
            tmp.alpha_composite(im, (sx, sy)) if sx <= 0 and sy <= 0 else tmp.paste(im, (sx, sy))
            arr = np.array(tmp)
            yy, xx = np.mgrid[0:360, 0:640]
            keep = bay[yy % 4, xx % 4] < lv
            arr[..., 3] = np.where(keep, arr[..., 3], 0)
            frame.alpha_composite(Image.fromarray(arr))
            continue
        frame.alpha_composite(im.crop((-sx, -sy, -sx + 640, -sy + 360)) if True else im, (0, 0))
    # the play layer's plate (W paints the real one): a snow top at the floor row 320
    plate = Image.new("RGBA", (640, 360 - 320), (46, 56, 98, 255))
    frame.alpha_composite(plate, (0, 320))
    for x in range(640):
        frame.putpixel((x, 320), (118, 127, 158, 255))
    hero = hero_frame()
    frame.alpha_composite(hero, (320 - 32, 320 - 62))
    out.parent.mkdir(parents=True, exist_ok=True)
    frame.convert("RGB").save(out)


def preview() -> None:
    d = ROOT / "proofs" / "r37" / "a" / "trail_prev"
    pts = [("s1_start", 200), ("s1_mid", 2400), ("s1_end", 5000), ("s2_start", 5400), ("s2_mid", 8200), ("s2_end", 11200)]
    for n, x in pts:
        render(float(x), d / (n + ".png"))
    # a contact sheet 3 x 2 at 1x
    sheet = Image.new("RGB", (640 * 3 + 8, 360 * 2 + 4), (255, 0, 255))
    for i, (n, _) in enumerate(pts):
        sheet.paste(Image.open(d / (n + ".png")), ((i % 3) * 644, (i // 3) * 364))
    sheet.save(d / "sheet.png")
    print("preview ok", d)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "preview":
        preview()
    else:
        build()
        preview()
