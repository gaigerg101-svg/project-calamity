"""Run 40 lane B: S4 the Waystation's props, painted INTO the ridge's play pictures after tools/r37a/snow_play.py (lane A's painter, read only here):
  - the half-buried supply cart on the dip's floor (PixelLab pixflux, art/wip/r40b/cart_raw.png), its lamp still lit (the data's 'lantern' light sits on it);
  - the ruin on the mound behind the watch-post's timber frame (pixflux, art/wip/r40b/ruin_raw.png), drawn only where the play picture is empty (behind posts and planks);
  - a leopard's tracks in the snow from the cart toward the hut (code: pressed prints on the surface's top rows).
Both pieces are graded like the hut (snow_play.hut_piece: the Snow's dusk ramp, never white; lit snow luma <= 150) and snapped to the palette.
  python tools/r40b/s4_props.py            (after: SNOW_DATA_NAME=ridge_r38 python tools/r37a/snow_play.py ridge)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
from snowkit import Pal, _names, grade  # noqa: E402

PLAY = ROOT / "art" / "arenas" / "snow" / "ridge" / "play"
WIP = ROOT / "art" / "wip" / "r40b"
TOP = -360
CW = 640
PAL = Pal(_names("belltower", 1, 9) + ["gate_08", "gate_09", "gate_10", "ichor_1", "ichor_2", "belltower_12", "belltower_13", "dream_03", "dream_04"])  # the hut's palette


def piece(name: str, lscale: float, loff: float) -> np.ndarray:
    im = Image.open(WIP / f"{name}_raw.png").convert("RGBA")
    g = grade(im, haze=0.0, lscale=lscale, loff=loff, chroma=1.0, push_ab=(0.0, -3.0), pal=PAL, warm_keep=1.0)
    a = np.array(g.convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] > 127, 255, 0).astype(np.uint8)
    return a


def luma(px: np.ndarray) -> np.ndarray:
    return 0.299 * px[..., 0] + 0.587 * px[..., 1] + 0.114 * px[..., 2]


def place(out: np.ndarray, a: np.ndarray, x: int, y: int, behind: bool) -> None:
    """Paste piece `a` with its top-left at chunk-local (x, y): over everything, or only where the play picture is empty (behind)."""
    h, w = a.shape[:2]
    for yy in range(h):
        oy = y + yy
        if not 0 <= oy < out.shape[0]:
            continue
        for xx in range(w):
            ox = x + xx
            if not 0 <= ox < out.shape[1] or a[yy, xx, 3] == 0:
                continue
            if behind and out[oy, ox, 3] > 0:
                continue
            out[oy, ox] = a[yy, xx]


def surface(out: np.ndarray, x: int, y_hint: int) -> int:
    """The first opaque row at/under y_hint - 40 in column x (the snow's top)."""
    col = out[:, x, 3]
    for yy in range(max(0, y_hint - 40), out.shape[0]):
        if col[yy] > 0:
            return yy
    return y_hint


def tracks(out: np.ndarray, x0: int, x1: int, wx0: int, y_hint: int) -> int:
    """Paired pressed prints (a pad and two toes, 3 x 2 px) every ~21 px, alternating a step up / down the slope's top rows, in the snow's shadow tones."""
    dark = np.array([0x39, 0x45, 0x72, 255], dtype=np.uint8)   # belltower 05 (the snow's shadow)
    deep = np.array([0x2c, 0x37, 0x64, 255], dtype=np.uint8)   # belltower 04
    n = 0
    k = 0
    x = x0
    while x < x1:
        lx = x - wx0
        if 2 <= lx < CW - 3:
            s = surface(out, lx, y_hint)
            r = s + (2 if k % 2 == 0 else 4)
            if out[r, lx, 3] > 0 and out[r + 1, lx + 2, 3] > 0:
                out[r, lx:lx + 3] = dark
                out[r + 1, lx + 1] = deep
                out[r - 1, lx] = dark if out[r - 1, lx, 3] > 0 else out[r - 1, lx]
                out[r - 1, lx + 2] = dark if out[r - 1, lx + 2, 3] > 0 else out[r - 1, lx + 2]
                n += 1
        x += 19 + (k * 7) % 5
        k += 1
    return n


def main() -> int:
    d = json.loads((ROOT / "data" / "snow" / "ridge_r38.json").read_text(encoding="utf-8"))
    chunks = {c["id"]: int(c["x0"]) for c in d["chunks"]}
    cart = piece("cart", 0.80, -2.0)
    ruin = piece("ruin", 0.78, -4.0)
    for name, a in (("cart", cart), ("ruin", ruin)):
        m = a[..., 3] > 0
        print(name, a.shape[1], "x", a.shape[0], "max luma %.0f" % float(luma(a[m].astype(np.float32)).max()))
    c0 = np.array(Image.open(PLAY / "ridge_r38_0.png").convert("RGBA"))
    c1 = np.array(Image.open(PLAY / "ridge_r38_1.png").convert("RGBA"))
    # the cart: centred at world x 404, sunk 6 px into the dip's floor (y 342)
    cx, floor = 404, 342
    place(c0, cart, cx - cart.shape[1] // 2 - chunks["ridge_r38_0"], floor + 6 - cart.shape[0] - TOP, behind=False)
    nt = tracks(c0, cx + 44, 640, chunks["ridge_r38_0"], 320 - TOP) + tracks(c1, 640, 850, chunks["ridge_r38_1"], 320 - TOP)
    # the ruin: the watch-post's fallen stone base, behind the timber frame (drawn only where the picture is empty)
    rx, rfloor = 1066, 312  # on the mound's left flank (its slope 1040..1110), in front of the frame's first posts' bays, sunk into the slope
    place(c1, ruin, rx - ruin.shape[1] // 2 - chunks["ridge_r38_1"], rfloor + 5 - ruin.shape[0] - TOP, behind=True)
    Image.fromarray(c0).save(PLAY / "ridge_r38_0.png", optimize=True)
    Image.fromarray(c1).save(PLAY / "ridge_r38_1.png", optimize=True)
    print("s4 props: cart, ruin, %d prints" % nt)
    return 0


if __name__ == "__main__":
    sys.exit(main())
