"""Run 60 lane D: the look sheets for the lead's pick (X2): each candidate cut from its in-context canvas (the masked box's opaque pixels, specks
under 6 px dropped) and stood on ONE feet line beside the hero (idle) and the stand-in (the Rime Cantor's idle, what plays today), at 1x and 3x,
on the hall's dark. python tools/r60d/looksheet60.py  -> proofs/r60/d/look/look_<A|B|C>_1x.png / _3x.png, looks_all_1x.png / _3x.png"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
B = ROOT / "proofs/r60/d/batches"
OUT = ROOT / "proofs/r60/d/look"
BG = (30, 26, 40, 255)
LOOKS = {"A_gown": [("L1c_gown", 6015), ("L1c_gown", 6016)], "B_hood": [("L2c_hood", 6025), ("L2c_hood", 6026)],
         "C_dean": [("L3c_dean", 6035), ("L3c_dean", 6036)]}
BOX = (96, 0, 192, 144)  # the round-3 canvas's masked box (192 x 144)


def cut(batch: str, seed: int) -> Image.Image:
    im = Image.open(B / batch / f"cand_{seed}.png").convert("RGBA").crop(BOX)
    a = np.array(im)
    m = a[..., 3] > 0
    lab, n = ndimage.label(m, structure=np.ones((3, 3)))
    for i in range(1, n + 1):
        if (lab == i).sum() < 6:
            a[lab == i] = 0
    a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
    out = Image.fromarray(a)
    return out.crop(out.getbbox())


def kin() -> tuple[Image.Image, Image.Image]:
    h = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    c = Image.open(ROOT / "assets/enemies/cantor_r55/cantor_r55.png").convert("RGBA").crop((0, 0, 58, 64))
    return h.crop(h.getbbox()), c.crop(c.getbbox())


def row(figs: list[Image.Image], gap: int = 14) -> Image.Image:
    w = sum(f.width for f in figs) + gap * (len(figs) + 1)
    h = max(f.height for f in figs) + 16
    g = Image.new("RGBA", (w, h), BG)
    x = gap
    for f in figs:
        g.alpha_composite(f, (x, h - 6 - f.height))
        x += f.width + gap
    return g


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    hero, cantor = kin()
    allfigs = [hero, cantor]
    for name, seeds in LOOKS.items():
        figs = [cut(b, s) for b, s in seeds]
        for (b, s), f in zip(seeds, figs):
            f.save(OUT / f"cut_{name}_{s}.png")
            print(name, s, "drawn", f.size)
        g = row([hero, cantor] + figs)
        g.save(OUT / f"look_{name}_1x.png")
        g.resize((g.width * 3, g.height * 3), Image.NEAREST).save(OUT / f"look_{name}_3x.png")
        allfigs.append(figs[0])
    g = row(allfigs)
    g.save(OUT / "looks_all_1x.png")
    g.resize((g.width * 3, g.height * 3), Image.NEAREST).save(OUT / "looks_all_3x.png")
    print(OUT / "looks_all_3x.png")


if __name__ == "__main__":
    main()
