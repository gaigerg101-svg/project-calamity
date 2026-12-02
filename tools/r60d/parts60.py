"""Run 60 lane D: the Headmaster's rigid parts, cut ONCE from the picked look (the lead, 00:59: look A, seed 6015, drawn in context) and from
look B's crook (seed 6025: the lead asked for B's curled wooden crook as one rigid part). Coordinates of the cut drawing 6015: 44 x 80, his feet
on row 79, facing LEFT as drawn (the rig mirrors it to face right, its convention: flip_h in game).
Parts (facing left, as drawn; tools/r60d/rig60.py mirrors and places them):
  * body    = 6015 without the crook, the lantern and the near forearm + fist (x <= 16, rows 26..37); the robe's front edge closed with ink;
              the stole taken down two value steps (bone-grey with a violet shadow: the lead's change 1);
  * forearm = 6015's near sleeve end + fist (x 8..16, rows 26..37), the pivot at the elbow (17, 32) in 6015 coords;
  * crook   = 6025's curled wooden crook, the hand's rows filled from the pole above, the lantern cut off it;
  * lantern = 6015's caged lantern (rows 9..25, x 0..7) with its hook; its panes are the light (unlit / gold / crimson recolours).
python tools/r60d/parts60.py -> tools/r60d/src/parts/*.png (+ parts_3x.png)"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools/r60d/src"
OUT = SRC / "parts"
A = SRC / "look/cut_A_gown_6015.png"
BH = SRC / "look/cut_B_hood_6025.png"
INK = (18, 8, 26, 255)


def arr(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def save(a: np.ndarray, name: str) -> Image.Image:
    a = a.copy()
    a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
    im = Image.fromarray(a)
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / f"{name}.png")
    return im


def stole_down(a: np.ndarray) -> np.ndarray:
    """The bone-white stole two value steps down: bone-grey, its shadow violet (nothing on him out-shines the crimson)."""
    out = a.copy()
    rgb = a[..., :3].astype(int)
    v = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    m = (a[..., 3] > 0) & (v > 150) & (sat < 60)
    hi = m & (v > 205)
    out[hi, :3] = (176, 170, 184)
    out[m & ~hi, :3] = (138, 128, 156)
    return out


def body() -> np.ndarray:
    a = arr(A)
    b = a.copy()
    b[:, :16] = 0           # the crook, its curl, the lantern, the fist (all left of the robe's front edge)
    b[:, 16][(np.arange(80) >= 26) & (np.arange(80) <= 37)] = 0
    # the robe's front edge where the forearm was: close with ink at the first opaque pixel of each row 26..37
    for y in range(26, 38):
        xs = np.nonzero(b[y, :, 3] > 0)[0]
        if xs.size:
            b[y, xs[0]] = INK
    b[:, :13] = 0
    # the far rows of the hem keep the robe (x >= 13 at rows 76..78)
    b[76:80, 13:16] = a[76:80, 13:16]
    b[76:80, 11:13] = 0
    return stole_down(b)


def forearm() -> np.ndarray:
    a = arr(A)
    f = np.zeros_like(a)
    f[26:38, 8:17] = a[26:38, 8:17]
    f[:, 11:13][np.all(f[:, 11:13, :3] < 60, axis=2)] = 0  # the pole's own pixels inside the fist box (dark ink) go to the crook part
    return f


def crook() -> np.ndarray:
    b = arr(BH)
    c = np.zeros_like(b)
    c[:, :19] = b[:, :19]
    c[12:27, 0:10] = 0     # the lantern and its chain
    c[34:41, :] = 0       # the hand and the sleeve
    for y in range(34, 41):  # the pole through the hand: the row above, shifted with the slant
        c[y, 13:18] = b[33, 13:18]
    c[:, 18:] = 0
    return c


def lantern() -> np.ndarray:
    a = arr(A)
    l = np.zeros((18, 9, 4), np.uint8)
    l[:, 1:9] = a[8:26, 0:8]
    return l


def main() -> None:
    parts = {"body": body(), "forearm": forearm(), "crook": crook(), "lantern": lantern()}
    ims = {k: save(v, k) for k, v in parts.items()}
    w = sum(i.width for i in ims.values()) + 8 * 5
    h = max(i.height for i in ims.values()) + 8
    g = Image.new("RGBA", (w, h), (30, 26, 40, 255))
    x = 8
    for i in ims.values():
        g.alpha_composite(i, (x, 4))
        x += i.width + 8
    g.resize((w * 4, h * 4), Image.NEAREST).save(OUT / "parts_4x.png")
    print({k: v.size for k, v in ims.items()}, OUT / "parts_4x.png")


if __name__ == "__main__":
    main()
