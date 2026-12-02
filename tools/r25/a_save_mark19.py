#!/usr/bin/env python3
"""Run 25 lane A (the Build 2 critic: the glint is small): the checkpoint mark redrawn at 19 x 19, about 1.5x the Run 24 one, at native size (no scaling in Godot): arms 8 px, two rings of rose sparkles. Was: Run 24 lane A (item 2): the checkpoint mark's LOOK (the lead draws it on the HUD, game/ui/**). His eye's opal glint (game/fx/eye_trail.gd
OPAL: silver-white, cyan, violet, rose; never gold) drawing in to a small four-point star, holding, and thinning out by ordered dither:
the game kept your place, said in his own light. 6 drawings of 13 x 13, alpha 0 / 255.
  frame 0 a dot, 1 a small plus, 2 the star opening, 3 the star (HOLD this one ~1 s), 4 the star thinned, 5 the plus thinned.
  durations in the .json (ms): 50, 50, 50, 1000, 83, 83 (about 1.3 s in all).
  python tools/r25/a_save_mark19.py   -> assets/hero_fx/r25/save_mark_19.png + .json
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "hero_fx" / "r25" / "save_mark_19.png"
S, C = 19, 9
WHITE, SILVER, STEEL = (255, 255, 255), (248, 242, 224), (181, 180, 208)
CYAN_L, CYAN = (154, 245, 220), (46, 208, 190)
VIOLET_L, VIOLET = (208, 200, 255), (143, 128, 240)
ROSE = (255, 184, 212)
INK = (11, 9, 18)
DURS = [50, 50, 50, 1000, 83, 83]


def star(px: dict, r: int, thin: int = 0) -> None:
    """A four-point star of arm length r: white core, the arms cyan (left/right) and violet (up/down) going pale to dark, rose diagonal
    sparkles at r >= 4; `thin` 1 = every 2nd pixel (checker), 2 = every 4th."""
    px[(C, C)] = WHITE
    for k in range(1, r + 1):
        t = k / r
        h = CYAN_L if t < 0.5 else CYAN
        v = VIOLET_L if t < 0.5 else VIOLET
        for (dx, dy, col) in ((k, 0, h), (-k, 0, h), (0, k, v), (0, -k, v)):
            px[(C + dx, C + dy)] = SILVER if k == 1 else col
    if r >= 6:
        for (dx, dy) in ((2, 2), (-2, 2), (2, -2), (-2, -2), (3, 3), (-3, 3), (3, -3), (-3, -3)):
            px[(C + dx, C + dy)] = ROSE
    if thin:
        for (x, y) in list(px):
            if (x + y) % (2 if thin == 1 else 4) != 0 and (x, y) != (C, C):
                del px[(x, y)]


def frame(i: int) -> Image.Image:
    px: dict = {}
    if i == 0:
        px[(C, C)] = WHITE
    elif i == 1:
        star(px, 3)
    elif i == 2:
        star(px, 6)
    elif i == 3:
        star(px, 8)
    elif i == 4:
        star(px, 8, thin=1)
    else:
        star(px, 3, thin=1)
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # a 1 px ink outline round the drawn-in star, so it reads on the HUD plate and on a bright room
    for (x, y) in (list(px) if i in (1, 2, 3) else []):  # the thinned frames go without it (an outlined checker reads as noise)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in px and 0 <= q[0] < S and 0 <= q[1] < S:
                im.putpixel(q, INK + (255,))
    for (x, y), col in px.items():
        im.putpixel((x, y), col + (255,))
    return im


def main() -> int:
    sheet = Image.new("RGBA", (S * len(DURS), S), (0, 0, 0, 0))
    for i in range(len(DURS)):
        sheet.alpha_composite(frame(i), (i * S, 0))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT)
    frames = [{"filename": f"save_mark {i}", "frame": {"x": i * S, "y": 0, "w": S, "h": S}, "rotated": False, "trimmed": False,
               "spriteSourceSize": {"x": 0, "y": 0, "w": S, "h": S}, "sourceSize": {"w": S, "h": S}, "duration": d} for i, d in enumerate(DURS)]
    OUT.with_suffix(".json").write_text(json.dumps({"frames": frames, "meta": {"image": OUT.name, "size": {"w": sheet.width, "h": S},
        "note": "Run 24 A: the checkpoint mark (his eye's opal glint); hold frame 3; tools/r24/a_save_mark.py"}}, indent=1) + "\n", encoding="utf-8")
    print("wrote", OUT, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
