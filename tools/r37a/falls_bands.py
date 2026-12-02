"""Run 37 lane A: the Frozen Falls' bands (S3, W's FALLS scene: 1280 wide, world y -1800..360, a vertical climb). A band at scroll f covers cam_top in [-1800, 0]: its picture sits at y = -1800 f
(its row r is the screen row at the TOP of the climb; at the foot every band reads 1800 f rows lower in its picture) and is 360 + 1800 f rows tall, 640 + 640 f wide.
  sky  static: dusk (warm) -> night (cool) by ALTITUDE (SnowLook sky_axis "y");  far  the mountains + the waystation hut's lit window high on a ridge (seen from the last climb stage);
  mid  the basalt-column wall with ice (3 PixelLab 640x360 wall pictures, Bayer-dissolved seams);  near  sparse dark spires/icicle clusters at the shaft's sides;  front  icicle fringes at the top.
  python tools/r37a/falls_bands.py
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
import trail_bands as T  # noqa: E402
import ridge_bands as R  # noqa: E402
from snowkit import OUT, ROOT, Pal, Strip, _names, grade, hx, load, stats, trim  # noqa: E402

DIR = OUT / "falls"
SC = {"sky": 0.0117, "far": 0.12, "mid": 0.30, "near": 0.50, "front": 1.4}
RANGE = 1800
FEATHER = 36  # R38 (tools/r38w/falls_r38.py): 110 + a wobble, so the waterfall's edges are not ruler lines
WOBBLE = 0
LOG: list[dict] = []
BL = (1.5, -8.0)
WALL_PAL = Pal(_names("belltower", 1, 8) + _names("dream", 3, 5))


def dims(f: float) -> tuple[int, int]:
    return int(math.ceil(640 + f * 640)), int(360 + RANGE * f) + 8


def layer_y(f: float) -> int:
    return -int(round(RANGE * f))


def note(strip: str, pieces: list[str], what: str) -> None:
    LOG.append({"asset": "falls/" + strip, "pieces": pieces, "tool": "create_image_pixen (PixelLab, 1 generation each), snapped by tools/r37a/snowkit.py", "note": what})


def blend_y(a: np.ndarray, b: np.ndarray, y0: int, rows: int) -> None:
    """Paste b (RGBA) over a with its first `rows` rows Bayer-dissolved into what is there (a in place)."""
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    h, w = b.shape[:2]
    for y in range(h):
        yy = y0 + y
        if not 0 <= yy < a.shape[0]:
            continue
        k = 1.0 if y >= rows else (y + 1) / float(rows)
        thr = bay[yy % 4, np.arange(w) % 4]
        m = (thr < k) & (b[y, :, 3] > 0)
        a[yy, :w][m] = b[y][m]


def wall(w: int, h: int, f: float) -> Image.Image:
    """The shaft's back wall: ONE basalt-column picture tiled with alternating mirrors (a mirrored edge always matches, so there is no seam), hazed hard so it stays a calm backdrop: darker and
    cooler at the foot, a paler violet-blue near the top (a hint of the lit sky above)."""
    base = grade(load("wall_a"), fog="222b54", haze=0.62, lscale=0.5, loff=2, chroma=0.6, push_ab=BL, pal=WALL_PAL)
    lit = grade(load("wall_a"), fog="2c3764", haze=0.55, lscale=0.55, loff=6, chroma=0.6, push_ab=BL, pal=WALL_PAL)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    ty = 0
    j = 0
    while ty < h:
        tx = 0
        i = 0
        while tx < w:
            t = lit.copy()
            tb = base.copy()
            if i % 2:
                t = t.transpose(Image.FLIP_LEFT_RIGHT)
                tb = tb.transpose(Image.FLIP_LEFT_RIGHT)
            if j % 2:
                t = t.transpose(Image.FLIP_TOP_BOTTOM)
                tb = tb.transpose(Image.FLIP_TOP_BOTTOM)
            ta, tba = np.array(t), np.array(tb)
            for y in range(min(360, h - ty)):
                k = 1.0 - (ty + y) / float(h)  # 1 at the top of the picture: the lit tone creeps in toward the top by a stepped Bayer mix
                m = bay[(ty + y) % 4, (np.arange(640)) % 4] < max(0.0, (k - 0.35) / 0.5)
                row = np.where(m[:, None], ta[y], tba[y])
                x1 = min(640, w - tx)
                out[ty + y, tx:tx + x1] = row[:x1]
            tx += 640
            i += 1
        ty += 360
        j += 1
    # variation: bigger shapes, fewer repeats (the lead 03:20): a darker cracked-rock picture at the foot and THE FROZEN WATERFALL (two huge ice curtains, a rock gap between) behind stages 2-4, each laid over the
    # mirror-tiled basalt with a 36 px Bayer feather on every side (hazed to sit behind the play plane, the waterfall less so: it is the wall you climb)
    def overlay(pic: Image.Image, x0: int, y0: int, feather: int = -1) -> None:
        feather = FEATHER if feather < 0 else feather
        a = np.array(pic.convert("RGBA"))
        ph, pw = a.shape[:2]
        for yy in range(ph):
            Y = y0 + yy
            if not 0 <= Y < out.shape[0]:
                continue
            dy = min(yy, ph - 1 - yy)
            for xx in range(pw):
                X = x0 + xx
                if not 0 <= X < out.shape[1]:
                    continue
                d = min(dy, xx, pw - 1 - xx)
                if WOBBLE:
                    d += int(WOBBLE * math.sin(X / 17.0 + Y / 41.0) + WOBBLE * 0.5 * math.sin(X / 7.0))
                k = 1.0 if d >= feather else (d + 1) / float(feather)
                if bay[Y % 4, X % 4] < k:
                    out[Y, X] = a[yy, xx]
    rock = grade(load("wall_c"), fog="1a2142", haze=0.55, lscale=0.55, loff=3, chroma=0.6, push_ab=BL, pal=WALL_PAL)
    overlay(rock, (w - 640) // 2, int(h * 0.68))
    fall = grade(load("wall_b").crop((0, 44, 640, 360)), fog="2c3764", haze=0.3, lscale=0.72, loff=6, chroma=0.9, push_ab=(0.0, -4.0), pal=Pal(_names("belltower", 1, 9) + _names("dream", 3, 5) + ["hollow_04", "hollow_05", "hollow_06", "hollow_07"]))
    overlay(fall, (w - 640) // 2, int(h * 0.40))
    note("mid", ["wall_a", "wall_b", "wall_c"], "one basalt-column picture mirror-tiled + a cracked-rock picture at the foot + the frozen waterfall behind stages 2-4, Bayer feathered")
    return Image.fromarray(out)


def sky(warm: bool) -> Image.Image:
    w, h = 768, 372
    if warm:  # the Trail's dusk, as the climb starts
        g = grade(load("sky_t5"), haze=0.22, lscale=0.5, loff=6, chroma=0.75, push_ab=T.BL, pal=T.SKY_PAL, warm_keep=0.3)
        name = "sky_t5"
    else:
        g = grade(R.thin_stars(load("nightsky_a"), 0.32), haze=0.1, lscale=0.42, loff=2, chroma=0.7, push_ab=R.BL, pal=R.NIGHT, warm_keep=0.2)
        name = "nightsky_a"
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    i = np.array(g.convert("RGB"))
    arr[:340] = i
    arr[340:] = i[339:340]
    note("sky_warm" if warm else "sky_cool", [name], "one sky picture, graded")
    return Image.fromarray(arr).convert("RGBA")


def far_band() -> Image.Image:
    f = SC["far"]
    w, h = dims(f)
    rnd = random.Random(3902)
    kw = dict(haze=0.5, lscale=0.55, loff=8, chroma=0.7, push_ab=BL, pal=R.FAR_N)
    mtn = [T.soft_edges(grade(load("nightmtn_a"), **kw), 40, 0.5), T.soft_edges(grade(load("nightmtn_a"), **kw).transpose(Image.FLIP_LEFT_RIGHT), 40, 0.5)]
    st = Strip(w, h)
    x = -60
    k = 0
    while x < w:
        p = mtn[k % 2]
        st.paste(p, x, 430 - p.height)  # the horizon at design row ~330 (screen at the top of the climb)
        x += p.width - rnd.randint(50, 120)
        k += 1
    st.im = T.solidify(st.im, 60, [(30, "2c3764"), (-1, "222b54")])
    # the waystation: a far ridge with the hut's lit window (the lead's beat: the window seen from the last climb stage); the hut is cut from its picture by an ellipse
    hut = grade(load("hut_a"), haze=0.0, lscale=0.9, loff=-4, chroma=1.0, push_ab=(0.0, -2.0), pal=Pal(_names("belltower", 1, 9) + ["gate_08", "gate_09", "gate_10", "ichor_1", "ichor_2", "belltower_12", "belltower_13", "dream_03", "dream_04"]), warm_keep=1.0).crop((24, 6, 152, 110))
    hut = R.vignette(hut, 12)
    st.paste(hut, 470, 330 - hut.height)
    note("far", ["nightmtn_a", "hut_a"], "night peaks + the waystation hut with its lit window high on the ridge")
    return st.im


def near_band() -> Image.Image:
    f = SC["near"]
    w, h = dims(f)
    rnd = random.Random(3903)
    kw = dict(haze=0.1, lscale=0.42, loff=0, chroma=0.55, push_ab=BL, pal=R.NEAR_N)
    ice = trim(grade(load("icicles_a"), **dict(kw, lscale=0.7, loff=4)))
    spires = [T.rim(grade(load(n), **kw), "767f9e") for n in ("spire_t1", "boulder_c")]
    st = Strip(w, h)
    y = 240
    while y < h - 200:  # a few dark things at the shaft's sides, never in the middle (W's pillars and the hero's line)
        side_left = rnd.random() < 0.5
        p = rnd.choice(spires)
        x = rnd.randint(0, 60) if side_left else w - p.width - rnd.randint(0, 60)
        st.paste(p, x, y, flip=not side_left)
        if rnd.random() < 0.6:
            st.paste(ice, (x + 10) if side_left else (x - 10), y - ice.height + 20)
        y += rnd.randint(260, 420)
    note("near", ["spire_t1", "boulder_c", "icicles_a"], "sparse dark spires + icicle clusters at the sides")
    return st.im


def build() -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    layers = []
    for name, im, f in [("sky_warm", sky(True), SC["sky"]), ("sky_cool", sky(False), SC["sky"]), ("far", far_band(), SC["far"])]:
        st = Strip(*im.size)
        st.im = im
        st.save(DIR / (name + ".png"))
        layers.append({"id": name, "path": "res://art/arenas/snow/falls/%s.png" % name, "scroll": f, "x": 0, "y": -4 if name.startswith("sky") else layer_y(f)})
        print(name, im.size, stats(im, name))
    fm = SC["mid"]
    mw, mh = dims(fm)
    mid = wall(mw, mh, fm)
    st = Strip(*mid.size)
    st.im = mid
    st.save(DIR / "mid.png")
    layers.append({"id": "mid", "path": "res://art/arenas/snow/falls/mid.png", "scroll": fm, "x": 0, "y": layer_y(fm)})
    print("mid", mid.size, stats(mid, "mid"))
    # (no near band in the Falls: spires standing on nothing floated; the shaft's walls are W's pillars, now painted as frozen waterfalls)
    (DIR / "near.png").unlink(missing_ok=True)
    (DIR / "layers.json").write_text(json.dumps({"_about": "Run 37 A: the Falls' painted bands (S3, vertical). y = -1800 * scroll; row r = the screen row at the top of the climb.", "layers": layers}, indent=1), encoding="utf-8")
    prov = ROOT / "art" / "kit" / "provenance.json"
    try:
        d = json.loads(prov.read_text(encoding="utf-8")) if prov.exists() else {}
    except Exception:
        d = {}
    d["snow_falls"] = LOG
    prov.write_text(json.dumps(d, indent=1), encoding="utf-8")


if __name__ == "__main__":
    build()
