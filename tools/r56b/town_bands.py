#!/usr/bin/env python3
"""Run 56 lane B: the town's depth (WORLD > R56 BACKGROUNDS, data/world_r56/bands/town.json). The audit: one purple sky, every band the
same hue and value, the far roof row and the mid houses on flat fills. What this adds, with no new drawing:
  - the sky: the Mill Yard's far picture (the dead god's face across the river, lit from the left: the same world, a warm-cool sky) in place
    of the flat purple sky and its straight-cut mountain wedge (StorySpace's "sky" hidden), at 1/16;
  - (tried, dropped 17:55: dithered haze strips over the rows' feet read as a dotted screen at 1x; haze() is kept for a later try)

    python tools/r56b/town_bands.py
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/arenas/town56"
RES = "res://art/arenas/town56/"
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def haze(w: int, h: int, color: str, top: float, bottom: float) -> Image.Image:
    """A strip whose dither density runs from `top` (its first row) to `bottom` (its last row)."""
    rgb = tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))
    a = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        d = top + (bottom - top) * (y / max(1, h - 1))
        row = BAYER[y % 4][np.arange(w) % 4] < d
        a[y, row, :3] = rgb
        a[y, row, 3] = 255
    return Image.fromarray(a, "RGBA")


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    far = Image.open(ROOT / "art/arenas/training56/far.png").convert("RGBA")
    far.save(OUT / "sky_r56.png")
    entry = {"hide": ["sky"], "bands": [
        {"name": "sky", "png": RES + "sky_r56.png", "rate": 0.0625, "x": -60, "y": -20, "z": -24}]}
    # the dithered haze strips (haze_*_r56.png) were tried and dropped (17:55): at 1x they read as a dotted screen with a straight top edge
    data = {"_about": "Run 56 lane B: the town's depth (R56Bands; WORLD > R56 BACKGROUNDS). Built by tools/r56b/town_bands.py; do not edit by hand.",
            "_rule": "the sky = the Mill Yard's far (the same world, warm-cool) at 1/16, in place of the flat purple sky",
            "spaces": {"town": entry}}
    (ROOT / "data/world_r56/bands/town.json").write_text(json.dumps(data, indent=1) + "\n", newline="\n")
    print("ok")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
