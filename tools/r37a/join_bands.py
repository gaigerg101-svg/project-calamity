"""Run 37 lane A (Block B item 6): THE RIB GATE join's bands (W's scene `join`: 1280 x 360, cam_top 0, camera travel 640): the last snow at night on the left, the dead god's rib arching over the pass, the snow thins to
ash and the Wasteland's dusk takes over on the right (its own pictures: the Fortress on its mesa, the pylons, the trenches: art/arenas/wasteland/*, graded into the Snow's value range). Every picture is cross-faded
by x with a Bayer dissolve, so the far side of the gate is the Wasteland's `join_snow` first screen (same sky, same mid, same near).
  sky_warm  the Ridge's night sky; sky_cool  the Wasteland's dusk sky (the SnowLook dissolve turns one into the other by the camera's x, config r37a_look.sky_dissolve.join)
  far (0.12)  night mountains (the Ridge's) fading out to the right + the rib arch;  mid (0.3)  the Ridge's mountain stretch -> the Wasteland's pylons and the dozer;  near (0.55)  trenches and posts (right half)
  python tools/r37a/join_bands.py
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
from snowkit import OUT, ROOT, Pal, Strip, _names, grade, hx, stats  # noqa: E402

DIR = OUT / "join"
WL = ROOT / "art" / "arenas" / "wasteland"
SC = {"sky": 0.0117, "far": 0.12, "mid": 0.30, "near": 0.55}
BAY = B.BAY
LOG: list[dict] = []
WASTE_PAL = Pal(_names("gate", 2, 10) + _names("yard", 3, 8) + _names("belltower", 2, 8))


def dims(f: float) -> tuple[int, int]:
    return int(math.ceil(640 + f * 640)), 360


def note(strip: str, pieces: list[str], what: str) -> None:
    LOG.append({"asset": "join/" + strip, "pieces": pieces, "tool": "snowkit grade of the Ridge's and the Wasteland's own pictures (no new generation)", "note": what})


def fade_x(a: np.ndarray, x0: int, x1: int, rising: bool) -> np.ndarray:
    """Alpha of `a` by x: 0 -> 1 (rising) or 1 -> 0 across [x0, x1) as a 4x4 Bayer dissolve (whole pixels); before x0 / after x1 the end value."""
    h, w = a.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    k = np.clip((xs - x0) / float(max(1, x1 - x0)), 0.0, 1.0)
    if not rising:
        k = 1.0 - k
    keep = BAY[ys % 4, xs % 4] < k
    o = a.copy()
    o[..., 3] = np.where(keep & (a[..., 3] > 0), 255, 0)
    return o


def over(dst: np.ndarray, src: np.ndarray, x: int, y: int) -> None:
    h, w = src.shape[:2]
    for yy in range(max(0, -y), min(h, dst.shape[0] - y)):
        xs0, xs1 = max(0, -x), min(w, dst.shape[1] - x)
        if xs1 <= xs0:
            continue
        row = src[yy, xs0:xs1]
        m = row[:, 3] > 0
        seg = dst[y + yy, x + xs0:x + xs1]
        seg[m] = row[m]


def wl(name: str, lscale: float = 0.86, loff: float = 0.0, haze: float = 0.0) -> np.ndarray:
    im = Image.open(WL / (name + ".png")).convert("RGBA")
    return np.array(grade(im, fog="443060", haze=haze, lscale=lscale, loff=loff, chroma=1.0, push_ab=(0.0, 0.0), pal=WASTE_PAL, warm_keep=1.0))


def sky_pair() -> tuple[Image.Image, Image.Image]:
    a = Image.open(OUT / "ridge" / "sky_cool.png").convert("RGBA")  # the night
    w = wl("sky_far", 0.8, 0.0)
    crop = w[:, 12:12 + 768]
    arr = np.zeros((372, 768, 4), dtype=np.uint8)
    arr[:336] = crop
    arr[336:] = crop[335:336]
    arr[..., 3] = 255
    note("sky_cool", ["wasteland/sky_far"], "the Wasteland's dusk sky with the Fortress on its mesa (graded into the Snow's range)")
    return a, Image.fromarray(arr)


def far_band() -> Image.Image:
    w, h = dims(SC["far"])
    out = np.zeros((h, w, 4), dtype=np.uint8)
    rf = np.array(Image.open(OUT / "ridge" / "far.png").convert("RGBA"))
    seg = rf[140:482, 0:w].copy()  # the night mountain stretch (the ranges and the haze above them), bottom aligned to the band's bottom
    seg = fade_x(seg, 380, w, False)
    over(out, seg, 0, h - seg.shape[0])
    # THE RIB ARCHING OVER THE PASS: a full arch (both feet below the ground line), dim, hazed (drawn big)
    tmp = np.zeros((h + 80, w, 4), dtype=np.uint8)
    B.bone_arc(tmp, ((190.0, 430.0), (170.0, -70.0), (700.0, -70.0), (690.0, 430.0)), 27.0, 19.0, 13)
    m = tmp[..., 3] > 0
    px = tmp[..., :3].astype(np.float32) * 0.66
    pal = Pal(_names("gate", 3, 8) + ["belltower_04", "belltower_05"])
    sn = pal.snap(np.clip(px, 0, 255))
    t2 = np.zeros_like(tmp)
    t2[m, :3] = sn[m]
    t2[m, 3] = 255
    over(out, t2[:h], 0, 0)
    note("far", ["ridge/far", "bone arc (drawn)"], "night mountains fading to the right + the rib arching over the pass")
    return Image.fromarray(out)


def mid_band() -> Image.Image:
    w, h = dims(SC["mid"])
    out = np.zeros((h, w, 4), dtype=np.uint8)
    rm = np.array(Image.open(OUT / "ridge" / "mid.png").convert("RGBA"))
    seg = rm[480 - 300:480, rm.shape[1] - w:rm.shape[1]].copy()
    seg = fade_x(seg, 260, 560, False)
    over(out, seg, 0, h - seg.shape[0] - 8)
    wm = wl("mid_a", 0.84, 0.0, 0.1)
    wm = fade_x(wm, 300, 560, True)
    over(out, wm, w - wm.shape[1], h - wm.shape[0] - 6)
    note("mid", ["ridge/mid", "wasteland/mid_a"], "the Ridge's mountain stretch crossfaded into the Wasteland's pylons and the dozer")
    return Image.fromarray(out)


def near_band() -> Image.Image:
    w, h = dims(SC["near"])
    out = np.zeros((h, w, 4), dtype=np.uint8)
    wn = wl("near_a", 0.8, 0.0, 0.0)
    wn = fade_x(wn, 0, 220, True)
    over(out, wn, w - wn.shape[1], h - wn.shape[0] + 8)
    note("near", ["wasteland/near_a"], "trenches and posts in the right half, dissolving in from the left")
    return Image.fromarray(out)


def build() -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    layers = []
    a, b = sky_pair()
    for name, im in (("sky_warm", a), ("sky_cool", b)):
        st = Strip(*im.size)
        st.im = im
        st.save(DIR / (name + ".png"))
        layers.append({"id": name, "path": "res://art/arenas/snow/join/%s.png" % name, "scroll": SC["sky"], "x": 0, "y": -4})
        print(name, im.size, stats(im, name))
    for name, fn in (("far", far_band), ("mid", mid_band), ("near", near_band)):
        im = fn()
        st = Strip(*im.size)
        st.im = im
        st.save(DIR / (name + ".png"))
        layers.append({"id": name, "path": "res://art/arenas/snow/join/%s.png" % name, "scroll": SC[name], "x": 0, "y": 0})
        print(name, im.size, stats(im, name))
    (DIR / "layers.json").write_text(json.dumps({"_about": "Run 37 A: the Rib Gate join's painted bands (cam_top 0, camera travel 640): night snow -> ash + the Wasteland's dusk.", "layers": layers}, indent=1), encoding="utf-8")
    prov = ROOT / "art" / "kit" / "provenance.json"
    try:
        d = json.loads(prov.read_text(encoding="utf-8")) if prov.exists() else {}
    except Exception:
        d = {}
    d["snow_join"] = LOG
    prov.write_text(json.dumps(d, indent=1), encoding="utf-8")


if __name__ == "__main__":
    build()
