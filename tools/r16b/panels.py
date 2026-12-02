#!/usr/bin/env python3
"""Run 16 lane B, last session: the T5 choice panels and the gold rule (gold means parry only).

  python -I tools/r16b/panels.py        (then a Godot import)

assets/panels_r15/her_eye.png and her_hand.png (Run 15, PixelLab Pixen): every bright gold pixel (the halo arc behind its head, the cracks
on its face and hand, the drips on its claws) goes to bone, in place. Nothing else changes.
assets/panels_r15/both_hands.png (new; the overlay loads it in place of assets/approved/panels/both_hands.png while look C is on): the
approved panel with the pale hand made the true form's: its two upper fingers are 7 px longer, thin, with dark claw tips, drawn by hand
from a printed grid of the panel. The approved file is not touched (it is hook-guarded and GG's).
"""
from __future__ import annotations

import colorsys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
R15 = ROOT / "assets" / "panels_r15"
INK, IVORY, BONE, BONE_PALE, CLAW = (11, 9, 18), (244, 238, 224), (184, 165, 138), (217, 203, 176), (74, 65, 102)


def gold_to_bone(path: Path) -> int:
    im = Image.open(path).convert("RGBA")
    px = im.load()
    n = 0
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.05 <= h <= 0.17 and s >= 0.55 and v >= 0.78:  # the bright golds only: skin, leather and the hero's glove are duller
                px[x, y] = (BONE_PALE if v > 0.93 else BONE) + (255,)
                n += 1
    im.save(path)
    return n


def both_hands() -> None:
    im = Image.open(ROOT / "assets" / "approved" / "panels" / "both_hands.png").convert("RGBA")
    px = im.load()
    # finger 1: its shaft is x 103..104 with ink at 102 and 105, its old tip at y 36; finger 2: shaft x 108..109, ink at 107 and 110, old tip at y 38
    for (x0, y_tip, y_top) in ((102, 36, 29), (107, 38, 31)):
        for y in range(y_top + 1, y_tip + 1):
            px[x0, y] = INK + (255,)
            px[x0 + 3, y] = INK + (255,)
            fill = CLAW if y <= y_top + 3 else (IVORY if y % 3 else BONE)
            px[x0 + 1, y] = fill + (255,)
            px[x0 + 2, y] = (CLAW if y <= y_top + 3 else BONE) + (255,)
        px[x0 + 1, y_top] = INK + (255,)  # the point
        px[x0 + 2, y_top] = INK + (255,)
        px[x0 + 1, y_top + 1] = CLAW + (255,)
        px[x0 + 2, y_top + 1] = INK + (255,)
    im.save(R15 / "both_hands.png")


def main() -> int:
    for n in ("her_eye.png", "her_hand.png"):
        print(n, "gold pixels to bone:", gold_to_bone(R15 / n))
    both_hands()
    sheet = Image.new("RGBA", (254, 96 * 3 + 4), (26, 21, 38, 255))
    for i, n in enumerate(("her_eye.png", "her_hand.png", "both_hands.png")):
        sheet.alpha_composite(Image.open(R15 / n).convert("RGBA"), (0, i * 97))
    out = ROOT / "proofs" / "r16b" / "s5"
    out.mkdir(parents=True, exist_ok=True)
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).convert("RGB").save(out / "panels_after_3x.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
