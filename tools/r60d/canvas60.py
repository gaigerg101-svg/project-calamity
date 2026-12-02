"""Run 60 lane D: the in-context canvas for the final boss's look (X2): our kept art (the hero's idle drawing, Seren's idle drawing) standing
on one feet line at the canvas's left, and an EMPTY masked box on the right where PixelLab draws the figure at the hero's own scale.
No mock-up, no conversion: the canvas holds only kept, shipped drawings (style = our own kept art).
python tools/r60d/canvas60.py [out_dir]   -> look_canvas.png (256 x 192, transparent), look_mask.png (white = draw), look_canvas_4x.png"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
W, H = 256, 192
FEET = 186  # the feet line (y of the lowest opaque row)
# round 3 (00:52): PixelLab draws a full figure at about 56 % of the CANVAS height whatever the mask (round 1: 108 px in 192; round 2's
# 86 px mask cut the heads off): a 192 x 144 canvas gives ~80 px, and costs 6 generations a seed instead of 9.
MASK = (148, 40, 252, 190)  # x0, y0, x1, y1 (exclusive): 104 x 150, room for a ~76 px figure + a crook above his head


def feet_crop(img: Image.Image) -> Image.Image:
    bb = img.getbbox()
    return img.crop(bb) if bb else img


def hero() -> Image.Image:
    return feet_crop(Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64)))


def seren() -> Image.Image:
    d = json.loads((ROOT / "assets/npc/seren56/seren56.json").read_text())
    cw, ch = d["cell"]
    row = int(d["clips"]["idle"].get("row", 0))
    sheet = Image.open(ROOT / "assets/npc/seren56/seren56.png").convert("RGBA")
    return feet_crop(sheet.crop((0, row * ch, cw, row * ch + ch)))


def build(out: Path, mask: tuple[int, int, int, int] = MASK, size: tuple[int, int] = (W, H), feet: int = FEET, tag: str = "") -> tuple[Path, Path]:
    out.mkdir(parents=True, exist_ok=True)
    cv = Image.new("RGBA", size, (0, 0, 0, 0))
    h = hero()
    s = seren()
    cv.alpha_composite(h, (6, feet - h.height + 1))
    cv.alpha_composite(s, (40, feet - s.height + 1))
    m = Image.new("RGB", size, (0, 0, 0))
    m.paste((255, 255, 255), mask)
    pc = out / f"look_canvas{tag}.png"
    pm = out / f"look_mask{tag}_{mask[3] - mask[1]}.png"
    cv.save(pc)
    m.save(pm)
    view = Image.new("RGBA", size, (44, 40, 52, 255))
    view.alpha_composite(cv)
    view.resize((size[0] * 4, size[1] * 4), Image.NEAREST).save(out / f"look_canvas{tag}_4x.png")
    print(pc, pm, "hero", h.size, "seren", s.size)
    return pc, pm


if __name__ == "__main__":
    # round 2 (00:45): the first round drew him ~100 px tall (2x the hero): the mask's height is the scale, so it is 86 px (feet line 186)
    o = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "proofs/r60/d/look/src"
    build(o, (140, 104, 252, 190))
    build(o, (96, 24, 190, 143), (192, 144), 140, "_s")
