"""Run 57 lane D: the context canvases for the death and shed batches (X1-X3), composed by compose57 exactly as the rig player draws the body,
the hero beside it at 1x. Canvas 256 x 192, the origin at (128, 188). Writes tools/r57d/src/work/x<k>_src.png + x<k>_mask.png.
python tools/r57d/xcanvas57.py"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r57d"))
import compose57 as C  # noqa: E402

W = ROOT / "tools/r57d/src/work"
O = (128, 188)


def canvas(pose: str, i: int, broken: tuple[str, ...]) -> tuple[Image.Image, np.ndarray]:
    c = Image.new("RGBA", (256, 192), (0, 0, 0, 0))
    body = C.draw(pose, i, broken=broken)
    c.alpha_composite(body, (O[0] - C.OX, O[1] - C.OY))
    front = C.img("body_front_bare.png" if "armour" in broken else "body_front.png")
    row = C.D["poses"][pose]["row"]
    hull = np.zeros((192, 256), bool)
    fr = np.array(front.crop((i * C.CW, row * C.CH, i * C.CW + C.CW, row * C.CH + C.CH)))[..., 3] > 0
    hull[O[1] - C.OY:O[1] - C.OY + C.CH, O[0] - C.OX:O[0] - C.OX + C.CW] = fr[: 192 - (O[1] - C.OY), :256 - (O[0] - C.OX)] if False else fr[:192 - (O[1] - C.OY)][:, :]  # noqa
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    c.alpha_composite(hero, (14 - 21, O[1] - 60))
    return c, hull


def save(k: str, c: Image.Image, m: np.ndarray) -> None:
    W.mkdir(parents=True, exist_ok=True)
    c.save(W / f"{k}_src.png")
    o = np.zeros((192, 256, 3), np.uint8)
    o[m] = 255
    Image.fromarray(o).save(W / f"{k}_mask.png")


def main() -> None:
    # X1: the bare hull kneeling: its hull redrawn cracked (legs kept)
    c, hull = canvas("kneel", 4, ("armour",))
    save("x1", c, ndimage.binary_dilation(hull, iterations=1))
    # X2: the wreck pose, bare: the hull caved in and burnt (legs kept)
    c, hull = canvas("wreck", 0, ("armour",))
    save("x2", c, ndimage.binary_dilation(hull, iterations=2))
    # X3: the bare stand + four empty boxes in the air above and behind it where torn plates are drawn
    c, _ = canvas("stand", 0, ("armour",))
    m = np.zeros((192, 256), bool)
    for (x0, y0, x1, y1) in ((40, 6, 96, 40), (104, 2, 160, 30), (168, 8, 224, 44), (196, 52, 250, 84)):
        m[y0:y1, x0:x1] = True
    a = np.array(c)[..., 3] > 0
    m &= ~a
    save("x3", c, m)
    print("x canvases written")


if __name__ == "__main__":
    main()
