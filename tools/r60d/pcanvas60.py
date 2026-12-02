"""Run 60 lane D: in-context canvases for the Headmaster's pose drawings (kneel, plea, fallen) and the in-place canvas for the walk's hem.
The picked body (tools/r60d/src/parts/body.png + the forearm, the stole already taken down) stands at rest beside the hero on one feet line; a
masked box on the right is where PixelLab draws the same man in a new pose at the same scale (192 x 144: 6 generations a seed).
python tools/r60d/pcanvas60.py -> tools/r60d/src/canvas/*.png"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
P = ROOT / "tools/r60d/src/parts"
OUT = ROOT / "tools/r60d/src/canvas"
FEET = 140


def figure() -> Image.Image:
    b = Image.open(P / "body.png").convert("RGBA")
    b.alpha_composite(Image.open(P / "forearm.png").convert("RGBA"))
    return b.crop(b.getbbox())


def hero() -> Image.Image:
    h = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    return h.crop(h.getbbox())


def ctx(name: str, box: tuple[int, int, int, int]) -> None:
    cv = Image.new("RGBA", (192, 144), (0, 0, 0, 0))
    h = hero()
    f = figure()
    cv.alpha_composite(h, (4, FEET - h.height + 1))
    cv.alpha_composite(f, (28, FEET - f.height + 1))
    m = Image.new("RGB", (192, 144), (0, 0, 0))
    m.paste((255, 255, 255), box)
    cv.save(OUT / f"{name}_canvas.png")
    m.save(OUT / f"{name}_mask.png")


def hem() -> None:
    """In place: the body alone on a 96 x 96 canvas (5 generations), the robe's lower part masked (rows 56.. of the body)."""
    cv = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    b = Image.open(P / "body.png").convert("RGBA")
    ox, oy = 26, 92 - 79
    cv.alpha_composite(b, (ox, oy))
    m = Image.new("RGB", (96, 96), (0, 0, 0))
    m.paste((255, 255, 255), (ox + 8, oy + 56, ox + 44, 96))
    cv.save(OUT / "hem_canvas.png")
    m.save(OUT / "hem_mask.png")
    print("hem body origin", ox, oy)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ctx("pose", (84, 30, 190, 143))
    ctx("fallen", (76, 96, 190, 143))
    hem()
    print(sorted(p.name for p in OUT.glob("*.png")))
