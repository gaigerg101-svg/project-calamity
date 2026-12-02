#!/usr/bin/env python3
"""Run 21 lead (UI: "the logo over the drawn academy, not bare text on a picture"): the title's cartouche, drawn at native size.

A dark gothic plaque behind the title lockup (the steel rule with its wine lozenges, the title, the drawn rule, DEMO 3): a pointed
gable on top like the academy's windows, a 1 px ink line, a steel inner frame (gold means parry only), two steel studs, and a
2 px ordered-dither halo so its edge sits soft on the storm without alpha (0/255 only).
  python tools/r21/lead_title_plate.py  -> assets/ui/title/r21_cartouche.png (+ 3x preview in proofs/r21/lead/)
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
W, H = 268, 92          # drawn at (186, 84) on the 640x360 card: the lockup spans x 208..432, y 108..170
GABLE = 14              # the pointed gable's rise over the top edge
NIGHT = (0x10, 0x0D, 0x18, 255)   # the title's own NIGHT
INK = (0x0B, 0x09, 0x12, 255)
DUSK = (0x1A, 0x15, 0x26, 255)
STEEL = (0x76, 0x6C, 0x98, 255)
STEEL_D = (0x4A, 0x41, 0x66, 255)
HALO = 2


def top_at(x: int) -> int:
    """The plaque's top edge at column x (plate-local, before the halo inset)."""
    cx = W // 2
    d = abs(x - cx)
    span = 70  # the gable's half-width
    rise = 0 if d >= span else round(GABLE * (1.0 - d / span) ** 1.15)
    return GABLE - rise


def body(x: int, y: int, inset: int) -> bool:
    if x < HALO + inset or x >= W - HALO - inset or y >= H - HALO - inset:
        return False
    return y >= top_at(x) + HALO + inset


def build() -> Image.Image:
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if body(x, y, 0):
                if not body(x, y, 1):
                    px[x, y] = INK
                elif not body(x, y, 3) and body(x, y, 2):
                    px[x, y] = STEEL if (y < H // 2 or x < W // 2) else STEEL_D  # the frame: lit upper-left, shaded lower-right
                elif not body(x, y, 4):
                    px[x, y] = INK
                else:
                    px[x, y] = DUSK if (not body(x, y, 7) and (x + y) % 2 == 0) else NIGHT  # a faint inner bevel, then flat night
            else:
                # the halo: a 2 px checker of night outside the ink line (soft edge on the storm, alpha stays 0/255)
                near = any(body(x + dx, y + dy, 0) for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2))
                if near and (x + y) % 2 == 0:
                    px[x, y] = NIGHT
    # studs at the gable's foot and the base's middle
    for cx, cy in ((W // 2 - 71, GABLE + HALO + 6), (W // 2 + 70, GABLE + HALO + 6)):
        for dx, dy, c in ((0, -1, STEEL), (-1, 0, STEEL), (1, 0, STEEL_D), (0, 1, STEEL_D), (0, 0, STEEL)):
            px[cx + dx, cy + dy] = c
    return im


def main() -> None:
    im = build()
    out = ROOT / "assets" / "ui" / "title" / "r21_cartouche.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)
    prev = ROOT / "proofs" / "r21" / "lead"
    prev.mkdir(parents=True, exist_ok=True)
    im.resize((W * 3, H * 3), Image.NEAREST).save(prev / "title_cartouche_3x.png")
    print(f"wrote {out.relative_to(ROOT)} {im.size}")


if __name__ == "__main__":
    main()
