"""Run 57 lane D: the watch tower's canvas for an in-context inpaint (W's tower: posts at world x 1080 / 1160, one-way planks x 1068..1172 with their
tops at y 208 and 128, floor y 296). The two PLANKS are our kept Eye gantry plank (art/arenas/wasteland/eye42/play_01.png, its top ink row on y 183
over its collision top 184), cut 104 px wide and pasted so each plank's top sits exactly on W's plank top: they stay OUTSIDE the mask (kept to the
pixel); the model draws the posts, braces, ladder and the roof around them. Canvas 256 x 256: world (x, y) -> canvas (x - 990, y - 56).
python tools/r57d/tower57.py  -> proofs/r57/d/work/tower_src.png + tower_mask.png"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
W = ROOT / "proofs/r57/d/work"
DX, DY = -990, -56


def main() -> None:
    c = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    floor = Image.open(W / "floor_piece0.png").convert("RGBA")  # its walk line at y 150
    c.alpha_composite(floor.crop((100, 150, 356, 166)), (0, 296 + DY))
    plank = Image.open(ROOT / "art/arenas/wasteland/eye42/play_01.png").convert("RGBA").crop((100, 183, 204, 194))
    for top in (208, 128):
        c.alpha_composite(plank, (1068 + DX, top - 1 + DY))
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    c.alpha_composite(hero, (30 - 32, 296 + DY - 60))
    c.save(W / "tower_src.png")
    m = np.zeros((256, 256, 3), np.uint8)
    m[296 + DY - 214: 296 + DY, 1060 + DX: 1182 + DX] = 255  # the tower's box: x 1060..1182, y 82..296
    a = np.array(c)
    m[a[..., 3] > 0] = 0  # the planks (and the floor) stay as given
    Image.fromarray(m).save(W / "tower_mask.png")
    print("tower canvas", c.size)


if __name__ == "__main__":
    main()
