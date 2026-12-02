#!/usr/bin/env python3
"""Run 17 lane C, the background bake-off: the Hall's `far` (768 x 400) and `mid_near` (1024 x 504) by three methods.
Writes proofs/r17/bakeoff/<method>/chamber/s0/{far,mid_near}.png; the shot tool then shows each in the game (ArenaStack.art_dir).

  m1  convert GG's mock-ups (02 for the far nave, 15 for the near columns) with tools/r17c/bg_convert.py
  m2  PixelLab image_to_pixelart (faithful) of mock-up 02's two halves at the far layer's scale, snapped to the palette;
      the near columns from PixelLab's 512 px pass of mock-up 15
  m3  the CC0 Gothicvania Church pack (ansimuz), its wall pieces and column recoloured to the palette (the pack is NOT in git:
      pass its ENVIRONMENT folder with --cc0)
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bg_convert as bc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")
SRC = ROOT / "proofs/r17/bakeoff/src"
OUT = ROOT / "proofs/r17/bakeoff"
FAR = (768, 400)
MIDN = (1024, 504)
FLOOR_FROM_BOTTOM = 60


def save(img: Image.Image, method: str, layer: str) -> None:
    d = OUT / method / "chamber" / "s0"
    d.mkdir(parents=True, exist_ok=True)
    img.save(d / f"{layer}.png")


def column_from(piece: Image.Image, top_h: int, base_h: int, height: int) -> Image.Image:
    """A column `height` px tall from a piece: its top `top_h` rows, then its shaft repeated, then its base `base_h` rows."""
    w, h = piece.size
    shaft = piece.crop((0, top_h, w, h - base_h))
    out = Image.new("RGBA", (w, height))
    out.paste(piece.crop((0, 0, w, top_h)), (0, 0))
    y = top_h
    while y < height - base_h:
        out.paste(shaft, (0, y))
        y += shaft.height
    out.paste(piece.crop((0, h - base_h, w, h)), (0, height - base_h))
    return out


def columns_plate(col: Image.Image, xs: list[int]) -> Image.Image:
    plate = Image.new("RGBA", MIDN, (0, 0, 0, 0))
    for x in xs:
        plate.alpha_composite(col, (x - col.width // 2, MIDN[1] - FLOOR_FROM_BOTTOM - col.height + 6))
    return plate


def m1() -> None:
    src = Image.open(MOCK / "02_phase1_hall_100.png").convert("RGB").crop((0, 0, 1335, 620))
    far = bc.convert(src, (861, 400), gain=0.72, sat=0.9, dither=14)
    save(far.crop((861 - 768, 0, 861, 400)), "m1", "far")
    m15 = Image.open(MOCK / "15_ingame_hall.png").convert("RGB")
    # the big pale column left of centre in 15 (x 205..275), floor at y 360; at game scale 0.8
    piece = bc.convert(m15.crop((214, 0, 266, 356)), (42, 285), gain=0.62, sat=0.85, dither=10)
    col = column_from(piece, 70, 33, MIDN[1] - FLOOR_FROM_BOTTOM + 6)
    save(columns_plate(col, [96, 352, 608, 864]), "m1", "mid_near")


def m2() -> None:
    l = Image.open(SRC / "pl_m02_L.png").convert("RGBA")
    r = Image.open(SRC / "pl_m02_R.png").convert("RGBA")
    both = Image.new("RGBA", (l.width + r.width, 400))
    both.paste(l, (0, 0))
    both.paste(r, (l.width, 0))
    snapped = bc.convert(both, both.size, gain=0.72, sat=0.9, dither=0, clean=False)  # 1:1, only the colours change
    save(snapped.crop((both.width - 768, 0, both.width, 400)), "m2", "far")
    p15 = Image.open(SRC / "pl_m15.png").convert("RGBA")  # 512 x 249 = 15 at 0.638: its column x 205..275 is x 131..175
    # 15's column (x 214..266, y 0..356) at PixelLab's 0.638: x 137..170, y 0..227; shown 1:1 (a smaller, further column)
    piece = bc.convert(p15.crop((137, 0, 170, 227)), (33, 227), gain=0.62, sat=0.85, dither=0, clean=False)
    col = column_from(piece, 52, 22, MIDN[1] - FLOOR_FROM_BOTTOM + 6)
    save(columns_plate(col, [96, 352, 608, 864]), "m2", "mid_near")


def m3(cc0: Path) -> None:
    bgs = Image.open(cc0 / "backgrounds.png").convert("RGBA")
    pal = bc.bg_palette(bc.luma(bc.LAVENDER) + 1.0)
    win = bgs.crop((0, 0, 160, 192))
    pil = bgs.crop((176, 0, 304, 192))
    altar = bgs.crop((320, 0, 448, 192))
    base = (39, 38, 56, 255)
    far = Image.new("RGBA", FAR, base)
    fy = FAR[1] - FLOOR_FROM_BOTTOM
    x = 0
    i = 0
    while x < FAR[0]:
        piece = altar if x >= FAR[0] - 160 else (win if i % 2 == 0 else pil)
        far.alpha_composite(piece, (x, fy - 192 + 8))
        x += piece.width
        i += 1
    far = bc.convert(far, FAR, gain=1.0, dither=0, pal=pal, clean=False)
    save(far, "m3", "far")
    colp = Image.open(cc0 / "column.png").convert("RGBA")
    col = column_from(colp, 132, 30, MIDN[1] - FLOOR_FROM_BOTTOM + 6)
    col = bc.convert(col, col.size, gain=0.9, dither=0, pal=pal, clean=False)
    save(columns_plate(col, [96, 352, 608, 864]), "m3", "mid_near")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cc0", default="C:/Users/gaige/AppData/Local/Temp/r17c_cc0/x/gothicvania church files/ENVIRONMENT")
    ap.add_argument("--only", default="m1,m2,m3")
    a = ap.parse_args()
    for m in a.only.split(","):
        if m == "m1":
            m1()
        elif m == "m2":
            m2()
        elif m == "m3":
            m3(Path(a.cc0))
        print("done", m)


if __name__ == "__main__":
    main()
