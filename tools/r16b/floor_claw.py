#!/usr/bin/env python3
"""Run 16 lane B, session 3: the Grasp's hazard, drawn (lane A: "pale claws bursting from the floor, crimson-edged danger, bone claws", in
place of Run 15's column of light). A bone hand on a long forearm comes up out of the stone, opens, flexes while it stands, curls and sinks.

  python -I tools/r16b/floor_claw.py     ->  assets/bosses/desire_r15/floor_claw.png + floor_claw.json, proofs/r16b/s3/floor_claw_4x.png

Drawn by rule, pixel by pixel, at native size: 7 drawings in 48 x 96 cells, its root on the cell's bottom middle (the floor). It is 24 px tall at full
height (the hero's waist), so it can stand behind him. Every drawing is its own pose (how far it is out, how wide the fingers spread, how
far they curl): no drawing is another one moved. Colours: art/palette.json only: bone and ivory, an ink core line, dark claw tips, and a
1 px crimson rim (ferrum_3: danger is crimson, never gold). Alpha 0 or 255.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "bosses" / "desire_r15"
CW, CH = 48, 96
AX, AY = 24, 95
IVORY, BONE_PALE, BONE, INK, TIP, CRIMSON = (244, 238, 224), (217, 203, 176), (184, 165, 138), (11, 9, 18), (74, 65, 102), (224, 49, 74)
# name, px out of the floor, finger spread 0..1, finger curl 0..1, suggested ticks
# Build 2 critic / lead: no taller than the hero's waist (about 24 px), so it can stand behind him without hiding him
POSES = [("burst_a", 6, 0.20, 0.0, 2), ("burst_b", 13, 0.60, 0.0, 2), ("open", 19, 1.00, 0.0, 6), ("flex_a", 19, 0.85, 0.50, 6), ("flex_b", 18, 1.00, 0.20, 6),
         ("sink_a", 12, 0.60, 0.90, 3), ("sink_b", 5, 0.30, 1.00, 3)]  # px of claw; the hook and the rim add about 5


def draw(height: int, spread: float, curl: float) -> Image.Image:
    """Session 4 (lead: "they read as a small bone hand: three hooked claws, sharper"): three talons out of the stone, no palm and no arm. Each
    is a curved spike, 3 px at its root tapering to a 1 px point, that rises and hooks over toward +x; the middle one is the tallest. `spread`
    fans their roots apart and leans the outer two; `curl` hooks the points further over (the flex and the sink)."""
    body = Image.new("L", (CW, CH), 0)
    d = ImageDraw.Draw(body)
    shade = Image.new("L", (CW, CH), 0)
    ds = ImageDraw.Draw(shade)
    tips = []
    for k, (root, lean, tall) in enumerate(((-6.0, -12.0, 0.78), (-1.0, -4.0, 1.0), (4.0, 4.0, 0.84))):
        x, y = AX + root * (0.55 + 0.45 * spread), float(AY)
        n = 6
        seg = (height + 4) * tall / n
        for j in range(n):
            ang = math.radians(lean * spread + (9.0 + 22.0 * curl) * j * (j / n) * 2.0)  # straight at the root, hooking over toward the point
            nx, ny = x + math.sin(ang) * seg, y - math.cos(ang) * seg
            w = 3 if j < 2 else (2 if j < 4 else 1)
            d.line((x, y, nx, ny), fill=255, width=w)
            if w > 1:
                ds.line((x + 1, y, nx + 1, ny), fill=255, width=1)
            x, y = nx, ny
        tips.append((int(round(x)), int(round(y))))
    im = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    px = im.load()
    bp, sp = body.load(), shade.load()
    for y in range(CH):
        for x in range(CW):
            if bp[x, y] > 127 and y <= AY:
                px[x, y] = (BONE if sp[x, y] > 127 else (IVORY if (x + y) % 7 else BONE_PALE)) + (255,)
    for y in range(AY - height + 6, AY, 90):  # (no knuckle lines at this size)
        for x in range(CW):
            if px[x, y][3] and px[x, y][:3] != BONE and (x % 2 == 0):
                px[x, y] = BONE + (255,)
    for (tx_, ty_) in tips:  # dark claw tips
        for dx, dy in ((0, 0), (0, 1)):
            if 0 <= tx_ + dx < CW and 0 <= ty_ + dy < CH and px[tx_ + dx, ty_ + dy][3]:
                px[tx_ + dx, ty_ + dy] = TIP + (255,)
    rim = []
    for y in range(CH):
        for x in range(CW):
            if px[x, y][3] or y > AY:
                continue
            if any(0 <= x + dx < CW and 0 <= y + dy < CH and px[x + dx, y + dy][3] and px[x + dx, y + dy][:3] != CRIMSON for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                rim.append((x, y))
    def body(x: int, y: int) -> bool:
        return 0 <= x < CW and 0 <= y < CH and px[x, y][3] != 0

    for (x, y) in rim:
        # pass 2: only the outside of the hand is crimson. A rim pixel with bone close on both its left and its right is a gap between two
        # fingers or the two forearm bones: ink there (pass 1 filled every gap with crimson: a red-striped hand)
        left = body(x - 1, y) or body(x - 2, y)
        right = body(x + 1, y) or body(x + 2, y)
        px[x, y] = (INK if left and right else CRIMSON) + (255,)
    return im


def main() -> int:
    strip = Image.new("RGBA", (CW * len(POSES), CH), (0, 0, 0, 0))
    frames = []
    for i, (name, h, sp, cu, ticks) in enumerate(POSES):
        im = draw(h, sp, cu)
        strip.paste(im, (i * CW, 0))
        bb = im.getbbox()
        frames.append({"name": name, "ticks": ticks, "box": [bb[0] - AX, bb[1] - AY, bb[2] - bb[0], bb[3] - bb[1]]})
    strip.save(OUT / "floor_claw.png")
    meta = {"about": "Run 16 B (tools/r16b/floor_claw.py): the Grasp's floor claw, 7 drawings; the root sits on `anchor` (the floor). burst = burst_a, burst_b; "
                     "it stands on open, flex_a, flex_b (loop); it goes with sink_a, sink_b. `box` = each drawing's opaque box from the anchor.",
            "sheet": "floor_claw.png", "cell": [CW, CH], "anchor": [AX, AY], "frames": frames,
            "animations": {"burst": [0, 1], "stand": [2, 3, 4, 3], "sink": [5, 6]}, "max_height_px": 24}
    (OUT / "floor_claw.json").write_text(json.dumps(meta, indent=1))
    proof = ROOT / "proofs" / "r16b" / "s3"
    proof.mkdir(parents=True, exist_ok=True)
    bg = Image.new("RGBA", strip.size, (26, 21, 38, 255))
    ImageDraw.Draw(bg).line((0, AY + 1, bg.width, AY + 1), fill=(74, 65, 102, 255))
    bg.alpha_composite(strip)
    bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).convert("RGB").save(proof / "floor_claw_4x.png")
    print("floor claw:", [(f["name"], f["box"]) for f in frames])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
