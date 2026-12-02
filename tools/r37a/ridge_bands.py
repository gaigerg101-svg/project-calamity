"""Run 37 lane A: the Ridge's bands (S4 the Waystation x 0..1279 + S5 the Aurora Ridge x 1280..7679, one scene 7680 x 720, W's RIDGE scene): NIGHT. Same method as trail_bands.py (PixelLab pieces,
palette-snapped per band, composed by script): a dusk sky (S4's: the sun has just gone) that the game dissolves into the night sky by x, the aurora is code (SnowAurora, between the sky and
the far wall), far = black-blue night peaks with the mountain's MOUTH (S6's entrance, seen from S5 screen 8), mid = dark ridges + firs, near = dark rock spires standing in the chasm under the
ribbon + stalactite fringes hanging from the top, front = a few stalactite silhouettes. The space under the ridge is left dark and open (W: a thin ribbon over a lower Ichor path).
  python tools/r37a/ridge_bands.py   -> art/arenas/snow/ridge/{sky_warm,sky_cool,far,mid,near}.png + front/*.png + layers.json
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
from snowkit import OUT, ROOT, Pal, Strip, _names, extend_down, grade, hx, load, stats, trim  # noqa: E402

PLACE_W = 7680
DIR = OUT / "ridge"
SCROLL = {"sky": 0.0117, "far": 0.125, "mid": 0.30, "near": 0.55, "front": 1.4}
LAYER_Y = {"sky": -4, "far": -115, "mid": -110, "near": -150}
LOG: list[dict] = []
BL = (1.0, -9.0)  # night: bluer, a little violet
NIGHT = Pal(_names("belltower", 1, 8) + _names("dream", 2, 5) + ["hollow_03", "hollow_04", "hollow_05"])
FAR_N = Pal(_names("belltower", 1, 7) + _names("dream", 2, 4))
MID_N = Pal(_names("belltower", 1, 6) + _names("dream", 2, 3))
NEAR_N = Pal(_names("belltower", 1, 5) + ["dream_02", "dream_03"])
S4_FLOOR = 320.0


def bw(f: float) -> int:
    return int(math.ceil(640 + f * (PLACE_W - 640)))


def bh(f: float) -> int:
    return {0.0117: 372, 0.125: 482, 0.30: 480, 0.55: 566}[f]


def note(strip: str, pieces: list[str], what: str) -> None:
    LOG.append({"asset": "ridge/" + strip, "pieces": pieces, "tool": "create_image_pixen (PixelLab, 1 generation each), snapped by tools/r37a/snowkit.py", "note": what})


def thin_stars(im: Image.Image, keep: float = 0.3, seed: int = 5) -> Image.Image:
    """The PixelLab night sky is wall-to-wall stars: keep `keep` of the star clusters (connected bright pieces), the milky band's glow untouched."""
    from scipy import ndimage
    a = np.array(im.convert("RGB"))
    lum = 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]
    star = lum > 170
    lab, n = ndimage.label(star, structure=np.ones((3, 3)))
    rnd = random.Random(seed)
    drop = np.array([False] + [rnd.random() > keep for _ in range(n)])
    kill = drop[lab]
    # a killed star becomes the median of its surroundings (the sky behind it)
    med = ndimage.median_filter(lum, size=7)
    out = a.copy()
    for c in range(3):
        ch = ndimage.median_filter(a[..., c], size=9)
        out[..., c] = np.where(kill, ch, a[..., c])
    return Image.fromarray(out).convert("RGBA")


def sky(warm: bool) -> Image.Image:
    w, h = 768, 372
    if warm:  # S4's dusk: the sun has just gone (the Trail's sky_t7: a band of dull rose over cold blue)
        g = grade(load("sky_t7"), haze=0.1, lscale=0.5, loff=5, chroma=0.75, push_ab=BL, pal=T.SKY_PAL, warm_keep=0.55)
        names = ["sky_t7"]
    else:
        g = grade(thin_stars(load("nightsky_a"), 0.32), haze=0.1, lscale=0.42, loff=2, chroma=0.7, push_ab=BL, pal=NIGHT, warm_keep=0.2)
        names = ["nightsky_a"]
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    i = np.array(g.convert("RGB"))
    arr[:340] = i
    arr[340:] = i[339:340]
    note("sky_warm" if warm else "sky_cool", names, "one sky picture, graded (night: stars thinned)")
    return Image.fromarray(arr).convert("RGBA")


def vignette(p: Image.Image, edge: int = 22) -> Image.Image:
    """Keep an ellipse of the piece, its last `edge` px dissolved by a 4x4 Bayer (whole pixels), so a rectangular PixelLab picture becomes a hole in the mountain behind it."""
    a = np.array(p)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xx - w / 2.0) / (w / 2.0)) ** 2 + ((yy - h / 2.0) / (h / 2.0)) ** 2)
    k = np.clip((1.0 - d) / (edge / (min(w, h) / 2.0)), 0.0, 1.0)
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    thr = bay[yy.astype(int) % 4, xx.astype(int) % 4]
    keep = (k > 0) & (thr < k + (k >= 1.0))
    a[~keep, 3] = 0
    return Image.fromarray(a)


def far_band() -> Image.Image:
    f = SCROLL["far"]
    w, h = bw(f), bh(f)
    rnd = random.Random(3801)
    kw = dict(haze=0.5, lscale=0.55, loff=8, chroma=0.7, push_ab=BL, pal=FAR_N)
    mtn = [T.soft_edges(grade(load("nightmtn_a"), **kw), 40, 0.5), T.soft_edges(grade(load("nightmtn_a"), **kw).transpose(Image.FLIP_LEFT_RIGHT), 40, 0.5)]
    back = Strip(w, h)
    x = -60
    k = 0
    while x < w:
        p = mtn[k % 2]
        back.paste(p, x, 300 - p.height)
        x += p.width - rnd.randint(30, 110)
        k += 1
    back.im = T.solidify(back.im, 60, [(30, "2c3764"), (-1, "222b54")])
    # the mountain's MOUTH (S6's entrance): huge, a dark hole ringed by ice fangs in a snowy rock face, only a dim amber deep inside; it stands on the horizon between the peaks
    from mouth import make as mouth_make  # the mouth is drawn in code (tools/r37a/mouth.py)
    mouth = trim(mouth_make())
    mass = Strip(w, h)
    mass.paste(mouth, 1250 - mouth.width // 2, 330 - mouth.height)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(back.im)
    out.alpha_composite(mass.im)
    st = Strip(w, h)
    st.im = out
    T.fill_below(st, 345, "222b54")
    note("far", ["nightmtn_a", "mouth.py (drawn)"], "night peaks (haze 0.5) + the mountain's mouth at col 1250 (seen from S5 screen 8)")
    return st.im


def mid_band() -> Image.Image:
    f = SCROLL["mid"]
    w, h = bw(f), bh(f)
    rnd = random.Random(3802)
    kw = dict(haze=0.3, lscale=0.5, loff=2, chroma=0.65, push_ab=BL, pal=MID_N)
    ridge = [T.soft_edges(grade(load("nightmtn_a"), **kw), 56, 0.8), T.soft_edges(grade(load("farmtn_t4"), **dict(kw, haze=0.4)), 56, 0.8), T.soft_edges(grade(load("hills_t1"), **dict(kw, haze=0.45)), 56, 0.8)]
    firs = T.soft_edges(grade(load("firdense_t2"), **dict(kw, haze=0.35, lscale=0.5)), 28, 0.6)
    st = Strip(w, h)
    x = -60
    prev = -1
    while x < w:
        k = rnd.choice([i for i in range(3) if i != prev])
        prev = k
        p = ridge[k]
        base = 395 + rnd.randint(-6, 6)
        st.paste(p, x, base - p.height, flip=(rnd.random() < 0.5))
        x += p.width - rnd.randint(70, 150)
    st.im = T.solidify(st.im, 60, [(34, "1a2142"), (60, "131833"), (-1, "0d1024")])
    note("mid", ["nightmtn_a", "farmtn_t4", "hills_t1", "firdense_t2"], "dark ridges")
    return st.im


def near_band() -> Image.Image:
    """Under the ribbon the chasm stays OPEN and dark: only a few rock spires standing up out of the depth (their tops reach the ribbon's underside), stalactites hanging from the top."""
    f = SCROLL["near"]
    w, h = bw(f), bh(f)
    rnd = random.Random(3803)
    kw = dict(haze=0.1, lscale=0.42, loff=0, chroma=0.55, push_ab=BL, pal=NEAR_N)
    spires = [T.rim(grade(load(n), **kw), "767f9e") for n in ("spire_t1", "rocks_t2", "boulder_c")]
    stal = grade(load("stalac_a"), **dict(kw, lscale=0.5, loff=4))
    st = Strip(w, h)
    x = 80
    prev = -1
    while x < w:
        k = rnd.choice([i for i in range(3) if i != prev])
        prev = k
        p = spires[k]
        st.paste(p, x, 520 - p.height, flip=(rnd.random() < 0.5))  # feet deep in the chasm
        x += rnd.randint(520, 980)
    note("near", ["spire_t1", "rocks_t2", "boulder_c", "stalac_a"], "night near band: spires in the chasm + stalactites")
    return st.im


FRONT_X = [1500, 2700, 3900, 5100, 6300]  # hero x where a stalactite fringe crosses the top of the view


def front_pieces() -> list[dict]:
    f = SCROLL["front"]
    out = []
    pal = Pal(_names("belltower", 1, 4))
    stal = trim(grade(load("stalac_a"), haze=0.0, lscale=0.34, loff=0, chroma=0.4, push_ab=BL, pal=pal)).crop((0, 0, 256, 100))
    (DIR / "front").mkdir(parents=True, exist_ok=True)
    for i, xh in enumerate(FRONT_X):
        im = stal.transpose(Image.FLIP_LEFT_RIGHT) if i % 2 else stal
        a = np.array(im)
        a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
        Image.fromarray(a).save(DIR / "front" / ("stal_%d.png" % i), optimize=True)
        sx = [90, 380, 140, 360, 100][i]
        t = -182.0  # the ribbon's mean cam_top in S5
        out.append({"id": "front_stal_%d" % i, "path": "res://art/arenas/snow/ridge/front/stal_%d.png" % i, "scroll": f, "x": int(round(320 + f * (xh - 320) + sx - 320)), "y": int(round(f * t))})
    note("front", ["stalac_a"], "dark stalactite fringes (top 100 rows)")
    return out


def build() -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    layers = []
    for name, im, f in [("sky_warm", sky(True), SCROLL["sky"]), ("sky_cool", sky(False), SCROLL["sky"]), ("far", far_band(), SCROLL["far"]), ("mid", mid_band(), SCROLL["mid"]), ("near", near_band(), SCROLL["near"])]:
        st = Strip(*im.size)
        st.im = im
        st.save(DIR / (name + ".png"))
        layers.append({"id": name, "path": "res://art/arenas/snow/ridge/%s.png" % name, "scroll": f, "x": 0, "y": LAYER_Y["sky" if name.startswith("sky") else name]})
        print(name, im.size, stats(im, name))
    # (the stalactite fringes are dropped this head: the PixelLab piece carries a rectangular rock mass)
    (DIR / "layers.json").write_text(json.dumps({"_about": "Run 37 A: the Ridge's painted bands (night). Row r of a band = the S2-like screen row; y = per band (LAYER_Y).", "layers": layers}, indent=1), encoding="utf-8")
    prov = ROOT / "art" / "kit" / "provenance.json"
    try:
        d = json.loads(prov.read_text(encoding="utf-8")) if prov.exists() else {}
    except Exception:
        d = {}
    d["snow_ridge"] = LOG
    prov.write_text(json.dumps(d, indent=1), encoding="utf-8")


if __name__ == "__main__":
    build()
