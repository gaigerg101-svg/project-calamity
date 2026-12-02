"""Run 37 lane A (Block B item 5): S6 THE HOLLOW MOUNTAIN's bands (W's scene `mountain`: 2560 x 1440, world y -1080..360, a descent from the mouth, a cavern floor, a climb up the god's rib).
A band at scroll f covers cam_top in [-1080, 0]: its picture sits at y = -1080 f (row r = the screen row at the top of the climb) and is 360 + 1080 f tall, 640 + 1920 f wide.
  far  (0.12)  a deep void: the shaft picture (rock walls with a far pale slit of light) twice, mirrored, fading to black, a cold glow where the mouth is (top left);
  mid  (0.30)  carved cliffs / prison cells / frozen seeps from the shaft's PixelLab pictures, hazed dark, with THE GOD'S RIB embedded across the climb (the shaft's bone arc, dim);
  no sky, no snowfall, no aurora indoors.   python tools/r37a/mountain_bands.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import boss_art as B  # noqa: E402
from snowkit import OUT, ROOT, Pal, Strip, _names, grade, hx, load, stats  # noqa: E402

DIR = OUT / "mountain"
RANGE = 1080
SC = {"far": 0.12, "mid": 0.30}
BAY = B.BAY
BL = B.BL
LOG: list[dict] = []
FAR_PAL = Pal(_names("belltower", 1, 5) + ["dream_02", "ichor_1"])
MID_PAL = Pal(_names("belltower", 1, 6) + ["leather_dark", "leather_mid", "ichor_1"])


def dims(f: float) -> tuple[int, int]:
    return int(math.ceil(640 + f * 1920)), int(360 + RANGE * f) + 8


def note(strip: str, pieces: list[str], what: str) -> None:
    LOG.append({"asset": "mountain/" + strip, "pieces": pieces, "tool": "create_image_pixen (PixelLab, 1 generation each), snapped by tools/r37a/snowkit.py", "note": what})


def far_band() -> Image.Image:
    f = SC["far"]
    w, h = dims(f)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., :3] = hx("0d1024").astype(np.uint8)
    out[..., 3] = 255
    sh = np.array(grade(load("shaft_a"), fog="131833", haze=0.35, lscale=0.85, loff=4, chroma=0.6, push_ab=BL, pal=FAR_PAL, warm_keep=0.6))
    for i, x in enumerate(range(0, w, 400)):
        t = sh if i % 2 == 0 else sh[:, ::-1]
        ww = min(400, w - x)
        hh = min(h, t.shape[0])
        out[:hh, x:x + ww] = t[:hh, :ww]
    # darker toward the bottom (the cavern floor is the deepest point) and a little at the very top
    ys = np.arange(h)[:, None]
    fac = np.clip(1.0 - (ys / float(h)) * 0.35, 0.55, 1.0) * np.ones((1, w))
    out[..., :3] = B.fade_down(out, fac, FAR_PAL)
    # the mouth: the dusk outside seen from the dark: a hazy cold light high on the left, no rings: a Bayer density that falls off smoothly (2 tones mixed by a second noise), never a disc
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot((xx - 60) / 260.0, (yy - 6) / 170.0)
    dens = np.clip(1.0 - d, 0.0, 1.0) ** 1.4 * 0.85
    lit = BAY[yy % 4, xx % 4] < dens
    two = BAY[(yy // 2 + 1) % 4, (xx // 2 + 2) % 4] < dens * 0.9
    out[lit, :3] = hx("2c3764").astype(np.uint8)
    out[lit & two, :3] = hx("394572").astype(np.uint8)
    out[lit & (dens > 0.55) & two, :3] = hx("4a577f").astype(np.uint8)
    note("far", ["shaft_a"], "the dark void: the shaft picture twice (mirrored), darker to the floor, a cold glow at the mouth")
    return Image.fromarray(out)


def mid_band() -> Image.Image:
    f = SC["mid"]
    w, h = dims(f)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., :3] = hx("131833").astype(np.uint8)
    out[..., 3] = 255
    kw = dict(fog="131833", haze=0.4, lscale=0.74, loff=2, chroma=0.7, push_ab=BL, pal=MID_PAL, warm_keep=1.0)
    pics = [np.array(grade(load(n), **kw)) for n in ("cliff_a", "prison_a", "cliff_b", "shaft_a")]
    # pictures side by side along the band, each with a 56 px Bayer dissolve into the previous one; rows alternate in y by a stagger so no horizontal seam repeats
    x = -80
    k = 0
    order = [0, 2, 1, 3, 0, 2]
    bay = BAY
    while x < w:
        p = pics[order[k % len(order)]]
        if k % 2:
            p = p[:, ::-1]
        ph, pw = p.shape[:2]
        for y0 in range(-(k % 3) * 120, h, ph):
            for yy in range(ph):
                Y = y0 + yy
                if not 0 <= Y < h:
                    continue
                cols = np.arange(pw)
                X = x + cols
                ok = (X >= 0) & (X < w)
                kk = np.minimum(1.0, (cols + 1) / 56.0) if k else np.ones(pw)
                keep = ok & (bay[Y % 4, np.where(ok, X, 0) % 4] < kk)
                out[Y, X[keep]] = p[yy][keep]
        x += pw - 56
        k += 1
    # the vertical fade: the descent goes into the dark: the lower the camera the darker (rows below 60% dim)
    ys = np.arange(h)[:, None]
    fac = np.clip(1.15 - (ys / float(h)) * 0.7, 0.35, 1.0) * np.ones((1, w))
    out[..., :3] = B.fade_down(out, fac, MID_PAL)
    # THE GOD'S RIB across the climb: the bone arc drawn big, dim, hazed into the wall (drawn onto a temp picture, darkened, then laid over)
    tmp = np.zeros((h, w, 4), dtype=np.uint8)
    B.bone_arc(tmp, ((int(w * 0.55), h - 30), (int(w * 0.48), int(h * 0.2)), (int(w * 0.95), int(h * 0.04)), (int(w * 0.93), int(h * 0.5))), 34.0, 20.0, 9)
    m = tmp[..., 3] > 0
    px = tmp[..., :3].astype(np.float32) * 0.6
    sn = Pal(_names("gate", 3, 8) + ["belltower_04", "belltower_05"]).snap(np.clip(px, 0, 255))
    out[m, :3] = sn[m]
    note("mid", ["cliff_a", "cliff_b", "prison_a", "shaft_a", "bone arc (drawn)"], "carved cliffs + prison cells + seeps, hazed, darker to the floor, with the god's rib embedded across the climb")
    return Image.fromarray(out)


def build() -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    layers = []
    for name, fn in (("far", far_band), ("mid", mid_band)):
        f = SC[name]
        im = fn()
        st = Strip(*im.size)
        st.im = im
        st.save(DIR / (name + ".png"))
        layers.append({"id": name, "path": "res://art/arenas/snow/mountain/%s.png" % name, "scroll": f, "x": 0, "y": -int(round(RANGE * f))})
        print(name, im.size, stats(im, name))
    (DIR / "layers.json").write_text(json.dumps({"_about": "Run 37 A: S6 the Hollow Mountain's painted bands. y = -1080 * scroll; row r = the screen row at the top of the climb.", "layers": layers}, indent=1), encoding="utf-8")
    prov = ROOT / "art" / "kit" / "provenance.json"
    try:
        d = json.loads(prov.read_text(encoding="utf-8")) if prov.exists() else {}
    except Exception:
        d = {}
    d["snow_mountain"] = LOG
    prov.write_text(json.dumps(d, indent=1), encoding="utf-8")


if __name__ == "__main__":
    build()
