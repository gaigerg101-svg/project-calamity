#!/usr/bin/env python3
"""r7b_acc_audit: Run 07 lane B. proofs/r7/b/accessory_audit.png: each accessory's effect sheet next to his idle drawing at 3x, at the offset AccessoryFx / AccessoryEffects spawns it, four moments each.

    python -I tools/r7b_acc_audit.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "assets" / "approved" / "fx"
OUT = ROOT / "proofs" / "r7" / "b" / "accessory_audit.png"
# label, sheet, offset of the sheet's pivot from his feet (right-facing), frames shown, behind him?
ROWS = [
    ("Ember Greaves: acc_ember_boot (pixelfx fire/candle flame) at the heel, every 5 ticks on the run", "acc_ember_boot", (-5, 12), [0, 3, 6, 9], True),
    ("Veil of the Hollow: acc_cloak (shadow/shadow-flames wisps) off the shoulder, every 12 ticks", "acc_cloak", (-8, -34), [0, 3, 6, 9], True),
    ("Seraph Wings: acc_wings (holy/resurrection wings), spread on the double jump", "acc_wings", (0, -28), [3, 7, 15, 21], True),
    ("Storm Choker: lightning_thunderclap (lightning/thunderclap) on a perfect parry", "lightning_thunderclap", (0, -28), [8, 14, 22, 32], False),
    ("Grave Lantern: impacts_ground_slam (impacts/ground-slam) on a hard landing", "impacts_ground_slam", (0, 0), [6, 14, 24, 40], False),
]
S = 3


def main() -> None:
    try:
        f = ImageFont.load_default(size=13)
    except TypeError:
        f = ImageFont.load_default()
    hero = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "idle.png").convert("RGBA").crop((0, 0, 64, 64))
    CW, CH = 330, 330
    img = Image.new("RGBA", (4 * CW + 8, len(ROWS) * (CH + 22) + 6), (44, 42, 60, 255))
    d = ImageDraw.Draw(img)
    for r, (label, sid, off, frames, behind) in enumerate(ROWS):
        sheet = Image.open(APP / sid / f"{sid}.png").convert("RGBA")
        js = json.loads((APP / sid / f"{sid}.json").read_text(encoding="utf-8"))
        piv = js["meta"]["pixelfx"]["pivot"]
        y0 = r * (CH + 22) + 4
        d.text((6, y0), label, fill=(255, 220, 120), font=f)
        for c, fi in enumerate(frames):
            fi = min(fi, len(js["frames"]) - 1)
            fr = js["frames"][fi]["frame"]
            cell = sheet.crop((fr["x"], fr["y"], fr["x"] + fr["w"], fr["y"] + fr["h"]))
            tile = Image.new("RGBA", (CW // S, CH // S), (0, 0, 0, 0))
            fx, fy = 55, 95  # his feet inside the tile
            if behind:
                tile.alpha_composite(cell, (fx + off[0] - piv[0], fy + off[1] - piv[1]))
                tile.alpha_composite(hero, (fx - 32, fy - 59))
            else:
                tile.alpha_composite(hero, (fx - 32, fy - 59))
                tile.alpha_composite(cell, (fx + off[0] - piv[0], fy + off[1] - piv[1]))
            img.alpha_composite(tile.resize((CW // S * S, CH // S * S), Image.NEAREST), (c * CW + 4, y0 + 18))
            d.text((c * CW + 8, y0 + 20), f"frame {fi}", fill=(200, 200, 230), font=f)
    img.convert("RGB").save(OUT)
    print(OUT, img.size)


if __name__ == "__main__":
    main()
