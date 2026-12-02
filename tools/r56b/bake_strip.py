#!/usr/bin/env python3
"""Run 56 lane B: compose a place at 1x the way the game draws it (StorySpace + R56Bands), at several camera positions.

    python tools/r56b/bake_strip.py <spec.json> <out.png> [--lefts=0,160,320,480,640] [--grey]

spec.json: {"room_w": 1600, "floor_y": 320, "hero_x": 200,
            "layers": [{"png": "art/...png", "rate": 0.25, "x": 0, "y": 0, "wrap": true, "z": -16}, ...]}
A layer's screen x = x - round(left * rate) (rate 1 = the world, 0 = fixed to the screen), wrapped across the screen when "wrap".
"rate": "plate" = StorySpace's rule for a plate of that width ((w - 640) / (room_w - 640)). Layers are drawn in z order; the hero stand-in
(assets/approved/hero_pl/idle.png frame 0) stands at world x hero_x + left, on floor_y, between z -10 (play) and 30 (fg).
--grey writes the greyscale version (the B7 test). Frames are stacked top to bottom, one per camera left.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def frame(spec: dict, left: int, cache: dict) -> Image.Image:
    out = Image.new("RGBA", (640, 360), tuple(spec.get("clear", [20, 16, 30, 255])))
    room_w = int(spec.get("room_w", 640))
    hero = cache.setdefault("hero", Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64)))
    layers = sorted(spec["layers"], key=lambda l: l.get("z", 0))
    drawn_hero = False
    for l in layers:
        if not drawn_hero and l.get("z", 0) > -10:
            out.alpha_composite(hero, (int(spec.get("hero_x", 200)) - 32, int(spec.get("floor_y", 320)) - 64))
            drawn_hero = True
        im = cache.get(l["png"])
        if im is None:
            im = Image.open(ROOT / l["png"]).convert("RGBA")
            cache[l["png"]] = im
        w = im.size[0]
        rate = l.get("rate", 1.0)
        if rate == "plate":
            rate = 0.0 if room_w <= 640 else (w - 640) / (room_w - 640)
        sx = int(l.get("x", 0)) - round(left * float(rate))
        y = int(l.get("y", 0))
        if l.get("wrap"):
            sx = sx % w - w
            while sx < 640:
                out.alpha_composite(im, (sx, y)) if sx >= 0 else out.alpha_composite(im.crop((-sx, 0, w, im.size[1])), (0, y))
                sx += w
        else:
            if sx >= 0:
                out.alpha_composite(im, (sx, y))
            elif sx + w > 0:
                out.alpha_composite(im.crop((-sx, 0, w, im.size[1])), (0, y))
    if not drawn_hero:
        out.alpha_composite(hero, (int(spec.get("hero_x", 200)) - 32, int(spec.get("floor_y", 320)) - 64))
    return out


def main() -> int:
    spec = json.loads(Path(sys.argv[1]).read_text())
    out_p = Path(sys.argv[2])
    lefts = [0, 160, 320, 480, 640]
    grey = False
    for a in sys.argv[3:]:
        if a.startswith("--lefts="):
            lefts = [int(v) for v in a.split("=", 1)[1].split(",")]
        elif a == "--grey":
            grey = True
    cache: dict = {}
    sheet = Image.new("RGBA", (640, 360 * len(lefts)), (0, 0, 0, 255))
    for i, left in enumerate(lefts):
        f = frame(spec, left, cache)
        if grey:
            f = f.convert("L").convert("RGBA")
        sheet.paste(f, (0, 360 * i))
        d = ImageDraw.Draw(sheet)
        d.text((4, 360 * i + 348), f"cam {left}", fill=(255, 255, 255, 255))
    out_p.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_p)
    print(out_p, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
