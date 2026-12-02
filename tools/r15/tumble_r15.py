#!/usr/bin/env python3
"""Run 15 lane C: the hero's fall_tumble redrawn through the same chain as Run 13 (lead: "same chain, keep the rim light").

  python -I tools/r15/tumble_r15.py

Chain: PixelLab create_character_state on Morcant (8c417f07, "R15 tumble sprawl A" 34a40283) -> transfer_outfit (the Run 13 costume, ref
fall_idle_costume) -> assets/wip/hero_pixellab/r15/keys/tumble0_costume.png -> tools/pixellab/r13_tumble_lag.lagged (RotSprite, 8 drawings of
45 degrees, rigid: see main) -> tools/r15/fall_polish.polish (the rim light) -> assets/hero_fall_r15/fall_tumble.png (8 x 64x64, the
same cell, anchor and holds as data/anim/hero_pl/fall_tumble.json). The old key was curled into a ball (the coat a round disc); this one is
sprawled: arms flung, legs apart, so a person reads in every turn.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
sys.path.insert(0, str(ROOT / "tools" / "r15"))
from r13_tumble_lag import lagged  # noqa: E402
from fall_polish import polish  # noqa: E402

KEY = ROOT / "assets" / "wip" / "hero_pixellab" / "r15" / "keys" / "tumble0_costume.png"
OUT = ROOT / "assets" / "hero_fall_r15" / "fall_tumble.png"
PAD = 96


def main() -> int:
    key = np.array(Image.open(KEY).convert("RGBA"))
    big = np.zeros((PAD, PAD, 4), np.uint8)
    o = (PAD - 64) // 2
    big[o:o + 64, o:o + 64] = key
    frames = lagged(big, 8, 45.0, lag=0.0)  # pass 2: a lag tears a sprawled body apart (its limbs ARE the outer part): the turn is rigid
    info = json.loads((ROOT / "data" / "anim" / "hero_pl" / "fall_tumble.json").read_text())
    cw, ch = info["cell"]
    strip = Image.new("RGBA", (cw * len(frames), ch), (0, 0, 0, 0))
    clipped = []
    for k, f in enumerate(frames):
        im = Image.fromarray(f, "RGBA")
        b = im.getbbox()
        # centre the drawing's mass where the old tumble's was (the cell centre, a little above the anchor's foot line)
        cx, cy = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2
        x0, y0 = cx - cw // 2, cy - ch // 2 - 2
        cell = im.crop((x0, y0, x0 + cw, y0 + ch))
        lost = int((np.array(im)[..., 3] > 0).sum() - (np.array(cell)[..., 3] > 0).sum())
        clipped.append(lost)
        strip.paste(polish(cell), (k * cw, 0))
    strip.save(OUT)
    sheet = strip.resize((strip.width * 3, strip.height * 3), Image.NEAREST)
    bg = Image.new("RGBA", sheet.size, (26, 21, 38, 255))
    bg.alpha_composite(sheet)
    ImageDraw.Draw(bg).text((3, 3), f"fall_tumble R15 (sprawl key, 8 x 45 deg, rim light), px clipped per drawing {clipped}", fill=(255, 201, 52))
    bg.convert("RGB").save(ROOT / "proofs" / "r15" / "c_fall" / "fall_tumble_r15_3x.png")
    print("clipped px per drawing:", clipped)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
