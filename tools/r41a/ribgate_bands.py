"""Run 41 lane A: THE RIB GATE's bands (join, 1280 x 360, camera travel 640): the threshold out of the Snow, walk only, the one screen of awe.
What a player sees: the night's mountains fading into a dusk, a RIB the size of the mountain he left (mid band, scroll 0.3: it sweeps as he walks) rooted off the left edge, thick, knuckled, arching
over the top of the screen and coming down to a jagged break on the right, the Fortress on its mesa far off (the Wasteland's own sky picture, dissolved in by the camera's x), a floor that is
snow on the left and dusk-grey ash with stubble on the right, a few leaning dead stakes and ash mounds in front (near band).
All drawn here (mountain_r39.bone for the rib, procedural hills / stubble), the far mountains are the Ridge's own kept picture; nothing from a mock-up, no PixelLab.
  python tools/r41a/ribgate_bands.py [--preview <out_dir>]    writes art/arenas/snow/join/{far,mid,near}.png (the layers.json names and sizes are kept)
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
sys.path.insert(0, str(ROOT / "tools" / "r38w"))
import join_bands as J  # noqa: E402
import mountain_r39 as M  # noqa: E402
from snowkit import OUT, Pal, Strip, _names, hx  # noqa: E402

DIR = OUT / "join"
BAY = J.BAY
# the rib: control points in MID-band pixels (832 x 360): rooted off the left edge (its knuckle low on the screen), thick, the arch leaves the top of the screen, the break hangs at the right
RIB_CTRL = ((46.0, 430.0), (-34.0, -90.0), (560.0, -190.0), (770.0, 190.0))
RIB_BRK = 0.93
RIB_W = 2.3
# the ash ramp the floor strip and the stubble use (dusk-grey, a warm shift; gate_03..gate_07). B's first Wasteland screen continues it.
ASH = ["gate_03", "gate_04", "gate_05", "gate_06", "gate_07"]


def hill(w: int, h: int, y0: float, amp: float, seed: int, wl=(180, 90, 41), jag: float = 0.0) -> np.ndarray:
    """A skyline: per column the top row of a hill (sum of three sines + noise), the body below."""
    rs = np.random.RandomState(seed)
    xs = np.arange(w, dtype=np.float32)
    top = y0 + amp * (0.55 * np.sin(xs / wl[0] + rs.rand() * 6.28) + 0.30 * np.sin(xs / wl[1] + rs.rand() * 6.28) + 0.15 * np.sin(xs / wl[2] + rs.rand() * 6.28))
    top = top + jag * (rs.rand(w) - 0.5)
    return np.round(top).astype(np.int32)


FAR_RIB_CTRL = ((470.0, 420.0), (440.0, 40.0), (600.0, 20.0), (700.0, 150.0))


def far_noarch() -> Image.Image:
    """J.far_band() without the symmetric arch (SNOW_AUDIT J1): the Ridge's night mountains fading out to the right; the Wasteland's dusk shows through."""
    w, h = J.dims(J.SC["far"])
    out = np.zeros((h, w, 4), dtype=np.uint8)
    rf = np.array(Image.open(OUT / "ridge" / "far.png").convert("RGBA"))
    seg = rf[140:482, 0:w].copy()
    seg = J.fade_x(seg, 380, w, False)
    J.over(out, seg, 0, h - seg.shape[0])
    # a second rib, smaller and far: its root behind the mountains, hazed 45 percent into the band's fog (the rib cage of the thing under the pass)
    rib = M.bone(w, h, seed=29, wmul=1.2, ctrl=FAR_RIB_CTRL, brk=0.90)
    m = rib[..., 3] > 0
    fog = np.array(hx("394572"), dtype=np.float32)
    px = rib[..., :3].astype(np.float32) * 0.55 + fog * 0.45
    snap = Pal(_names("gate", 3, 8) + _names("belltower", 5, 8))
    sn = snap.snap(np.clip(px, 0, 255))
    out[m, :3] = sn[m]
    out[m, 3] = 255
    return Image.fromarray(out)


def mid_band() -> Image.Image:
    """The rib (bone, mid depth) BEHIND Run 37's mid band (the Ridge's mountain stretch crossfading into the Wasteland's pylons, the dozer and the wreckage: the Gate's richness and the
    hint of what is beyond), so the wrecks stand in front of the rib's right leg and the foreground ridge covers its root."""
    w, h = J.dims(J.SC["mid"])
    out = np.zeros((h, w, 4), dtype=np.uint8)
    rib = M.bone(w, h, seed=71, wmul=RIB_W, ctrl=RIB_CTRL, brk=RIB_BRK)
    m = rib[..., 3] > 0
    fog = np.array(hx("3a3560"), dtype=np.float32)
    px = rib[..., :3].astype(np.float32) * 0.80 + fog * 0.20
    snap = Pal(_names("gate", 3, 9) + _names("belltower", 5, 8) + _names("dream", 3, 5))
    sn = snap.snap(np.clip(px, 0, 255))
    out[m, :3] = sn[m]
    out[m, 3] = 255
    old = np.array(J.mid_band())
    J.over(out, old, 0, 0)
    props_r41(out, old)
    # the left ridge that hides the far band's ruler-straight lake edge (y 178): only the left of the screen, dissolving into nothing between x 300 and 460, BEHIND the rib's root
    night = Pal(_names("belltower", 3, 7))
    ys, xs = np.mgrid[0:h, 0:w]
    top = hill(w, h, 176.0, 30.0, 33, jag=2.0)
    body = (ys >= top[None, :]) & (xs < 300 + 160 * BAY[ys % 4, xs % 4]) & (out[..., 3] == 0)
    out[body, :3] = night.rgb[1].astype(np.uint8)
    out[body, 3] = 255
    lipm = body & (ys < top[None, :] + 2)
    out[lipm, :3] = night.rgb[3].astype(np.uint8)
    return Image.fromarray(out)


def props_r41(out: np.ndarray, old: np.ndarray) -> None:
    """The lead (Run 41 head 2): the left third's flat navy band wants snow-buried shapes at the far-mid depth: a cairn, a dead fir, a half-buried sledge. Drawn on the mid ridge's own skyline
    (the first opaque row of Run 37's mid picture), each a little hazed (a step toward the band's fog), snow heaped round the foot, lit from the left; whole pixels, palette colours."""
    a = old[..., 3] > 0
    top = np.where(a.any(0), a.argmax(0), 360)
    pal = Pal(_names("belltower", 3, 9) + _names("gate", 3, 8) + ["leather_dark", "leather_mid"])
    rs = np.random.RandomState(8)
    H, W = out.shape[:2]

    def put(x: int, y: int, h: str) -> None:
        if 0 <= x < W and 0 <= y < H:
            out[y, x, :3] = pal.snap(hx(h)[None, :].astype(np.float32))[0]
            out[y, x, 3] = 255

    def mound(cx: int, base: int, wd: int, ht: int) -> None:
        for dx in range(-wd, wd + 1):
            hh = int(round(ht * math.sqrt(max(0.0, 1.0 - (dx / float(wd)) ** 2))))
            for k in range(hh):
                put(cx + dx, base - k, "5e6a90" if k >= hh - 1 or (dx < -wd // 3 and k >= hh - 2) else "4a577f")

    # a cairn: five stones, each a step narrower, a snow cap, a drift at its foot
    cx = 118
    base = int(top[cx]) + 5
    y = base
    for i, (wd, hh) in enumerate(((16, 6), (13, 5), (10, 5), (7, 4), (4, 4))):
        jx = int(rs.randint(-2, 3))
        for yy in range(hh):
            for dx in range(-wd // 2, wd // 2 + 1):
                col = "4a577f" if dx < 0 else ("394572" if dx < wd // 4 else "2c3764")
                if yy == 0:
                    col = "5e6a90"
                put(cx + dx + jx, y - yy, col)
        y -= hh
    for dx in range(-3, 4):
        put(cx + dx, y + 1, "767f9e" if abs(dx) < 3 else "5e6a90")
        put(cx + dx, y, "5e6a90")
    mound(cx, base + 2, 22, 5)
    # a dead fir: a 3 px trunk, a snapped top, stub branches that droop, snow lumps on them, buried in a drift
    cx = 205
    base = int(top[cx]) + 5
    hgt = 48
    for j in range(hgt):
        wdt = 3 if j < hgt - 10 else (2 if j < hgt - 3 else 1)
        for dx in range(wdt):
            put(cx + dx + (j // 22), base - j, "2c3764" if dx == wdt - 1 else "394572")
    for k, (jy, ln, sd) in enumerate(((10, 11, -1), (17, 9, 1), (24, 12, -1), (30, 8, 1), (36, 9, -1), (41, 6, 1))):
        for i in range(ln):
            put(cx + 1 + sd * i, base - jy + i // 3, "2c3764")
            if i % 3 == 1:
                put(cx + 1 + sd * i, base - jy + i // 3 - 1, "767f9e")
    mound(cx + 1, base + 2, 15, 6)
    # a half-buried sledge: two runners (curved up at the front), three crossbars, a slanted board; the left half under a drift
    cx = 275
    base = int(top[cx]) + 6
    for i in range(30):
        yy = base - 4 - (i // 22) * 3 + (1 if i % 11 == 5 else 0)
        put(cx + i, yy, "6b4230")
        put(cx + i, yy + 1, "3b221f")
        put(cx + i, yy - 5, "6b4230")
    for bx in (cx + 6, cx + 15, cx + 24):
        for k in range(6):
            put(bx, base - 4 - k, "3b221f")
        put(bx, base - 10, "9c6a42")
    for i in range(18):
        put(cx + 9 + i, base - 11 - i // 6, "9c6a42" if i % 4 else "6b4230")
    mound(cx + 6, base + 2, 17, 8)
    mound(cx + 30, base + 2, 10, 4)


def stub(out: np.ndarray, x: int, y: int, hgt: int, lean: int, col, tip) -> None:
    """One stalk of stubble: a 1-2 px line leaning, a lit tip."""
    h, w = out.shape[:2]
    for j in range(hgt):
        X = x + int(round(lean * j / max(1, hgt)))
        Y = y - j
        if 0 <= X < w and 0 <= Y < h:
            out[Y, X, :3] = tip if j >= hgt - 1 else col
            out[Y, X, 3] = 255


def near_band() -> Image.Image:
    """Run 37's near band kept (the Wasteland's trenches and posts, dissolving in from the left): the Gate's foreground richness; the stubble is on the floor (ribgate_floor.py)."""
    return J.near_band()


def preview(outd: Path) -> None:
    """Compose what the screen shows at the camera's two ends (x 0 and 640) from the bands on disk + the play pictures: sky dissolved by x, far .12, mid .3, near .55, floor."""
    outd.mkdir(parents=True, exist_ok=True)
    sw = Image.open(DIR / "sky_warm.png").convert("RGBA")
    sc = Image.open(DIR / "sky_cool.png").convert("RGBA")
    bands = {n: Image.open(DIR / (n + ".png")).convert("RGBA") for n in ("far", "mid", "near")}
    play = Image.new("RGBA", (1280, 360), (0, 0, 0, 0))
    for i in range(2):
        p = ROOT / "art" / "arenas" / "snow" / "join" / "play" / ("join_r38_%d.png" % i)
        play.alpha_composite(Image.open(p).convert("RGBA"), (640 * i, 0))
    shots = []
    for cam in (0, 320, 640):
        scr = Image.new("RGBA", (640, 360), (0, 0, 0, 255))
        k = cam / 640.0
        a = np.array(sw.crop((int(cam * 0.0117), 4, int(cam * 0.0117) + 640, 364)))
        b = np.array(sc.crop((int(cam * 0.0117), 4, int(cam * 0.0117) + 640, 364)))
        ys, xs = np.mgrid[0:360, 0:640]
        use_b = BAY[ys % 4, xs % 4] < k
        sky = np.where(use_b[..., None], b, a)
        scr = Image.fromarray(sky.astype(np.uint8)).convert("RGBA")
        for n, f in (("far", 0.12), ("mid", 0.30), ("near", 0.55)):
            scr.alpha_composite(bands[n].crop((int(cam * f), 0, int(cam * f) + 640, 360)))
        scr.alpha_composite(play.crop((cam, 0, cam + 640, 360)))
        shots.append(scr.convert("RGB"))
    S = Image.new("RGB", (640 * 3 + 12, 360), (255, 0, 255))
    for i, s in enumerate(shots):
        S.paste(s, (i * 646, 0))
    S.save(outd / "preview_cam0_320_640.png")
    print("preview ->", outd)


def build() -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    for name, fn in (("far", far_noarch), ("mid", mid_band), ("near", near_band)):
        im = fn()
        st = Strip(*im.size)
        st.im = im
        st.save(DIR / (name + ".png"))
        print(name, im.size)


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(Path(sys.argv[sys.argv.index("--preview") + 1]))
    else:
        build()
