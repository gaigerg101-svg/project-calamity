#!/usr/bin/env python3
"""Run 38 lane E: the Rime Stump's sheet (the Mawroot recoloured for the Snow: GG 20 Nov, "YOU CAN RECOLOR LIKE TREESTUMP ONE FOR SNOW").
A palette swap of assets/enemies/forest/mawroot (the Forest's grey-brown bark -> the Snow's dusk-blue slate) + frost on the lit upward faces (pale ice, a few white glints). The parry's gold throat,
the mauve rear band and the outline stay exactly as drawn: the lesson reads the same in the Snow.
  python tools/r38/e_stump_art.py   # -> assets/enemies/snow/stump/stump.png + .json + proofs/r38/e/en_stump_x3.png
"""
from __future__ import annotations

import json
import os
import shutil

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "assets", "enemies", "forest", "mawroot")
OUT = os.path.join(ROOT, "assets", "enemies", "snow", "stump")
PROOF = os.path.join(ROOT, "proofs", "r38", "e")


def rgb(h: str) -> tuple[int, int, int]:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16))


SWAP = {rgb("#a58983"): rgb("#7a8cb8"), rgb("#8d7578"): rgb("#5e6a90"), rgb("#75646f"): rgb("#4a577f"), rgb("#5f5465"): rgb("#394572"), rgb("#4b4357"): rgb("#2c3764"),
        rgb("#383345"): rgb("#222b54"), rgb("#292636"): rgb("#1a2142"), rgb("#b8a58a"): rgb("#a8bcd8")}
LIGHT = {rgb("#a58983"), rgb("#8d7578"), rgb("#b8a58a")}
OUTLINE = rgb("#0b0912")
FROST = [rgb("#7aa0c8"), rgb("#b8d8ee"), rgb("#e8f4fa")]


def main() -> None:
    a = np.array(Image.open(os.path.join(SRC, "mawroot.png")).convert("RGBA"))
    src = a.copy()
    h, w = a.shape[:2]
    for y in range(h):
        for x in range(w):
            if a[y, x, 3] == 0:
                continue
            c = (int(a[y, x, 0]), int(a[y, x, 1]), int(a[y, x, 2]))
            if c in SWAP:
                a[y, x, :3] = SWAP[c]
    # frost on lit faces that look up: the pixel above is empty or the outline (cells are 64 px tall: a frame's first row never frosts)
    for y in range(1, h):
        if y % 64 == 0:
            continue
        for x in range(w):
            if src[y, x, 3] == 0:
                continue
            c = (int(src[y, x, 0]), int(src[y, x, 1]), int(src[y, x, 2]))
            if c not in LIGHT:
                continue
            up = (src[y - 1, x, 3] == 0) or (tuple(int(v) for v in src[y - 1, x, :3]) == OUTLINE)
            if up:
                a[y, x, :3] = FROST[2] if (x * 7 + y * 3) % 5 == 0 else FROST[1]
            elif y >= 2 and y % 64 != 1:
                up2 = (src[y - 2, x, 3] == 0) or (tuple(int(v) for v in src[y - 2, x, :3]) == OUTLINE)
                if up2 and (x + y) % 2 == 0:
                    a[y, x, :3] = FROST[0] if (x % 3) else FROST[1]
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(a, "RGBA").save(os.path.join(OUT, "stump.png"))
    meta = json.load(open(os.path.join(SRC, "mawroot.json")))
    meta["_about"] = "Run 38 lane E: snow_stump = the Mawroot's sheet recoloured for the Snow by tools/r38/e_stump_art.py (bark -> dusk slate, frost on the lit faces; gold throat and mauve band untouched)"
    with open(os.path.join(OUT, "stump.json"), "w", newline="\n") as fh:
        json.dump(meta, fh, indent=1)
    os.makedirs(PROOF, exist_ok=True)
    im = Image.fromarray(a, "RGBA")
    big = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
    bg = Image.new("RGBA", big.size, (28, 36, 64, 255))
    bg.alpha_composite(big)
    bg.save(os.path.join(PROOF, "en_stump_x3.png"))
    print("wrote", OUT, im.size)


if __name__ == "__main__":
    main()
