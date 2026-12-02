#!/usr/bin/env python3
"""Run 17 lane C: the torn cloud masses that stream past in the Fall (mock-ups 05, 18), three layers (back to front 0, 1, 2) x three
variants, each a 1280 x 240 tile with clear sky between the masses. Pixel art in palette colours (alpha 0/255): lumpy masses built from
overlapping round lobes, a lit rim on top (the storm light from above), a shadowed belly, a ragged dithered edge, torn streaks trailing
off the sides (the wind). Behind the fighters, so nothing over lavender's value. FallTimeline draws them (`art/arenas/fall/clouds/`).

    python tools/r17c/fall_clouds.py [out_dir]
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art/arenas/fall/clouds"
W, H = 1280, 240
LAYERS = [  # body, rim, belly, lobe radius range, masses per tile
    ("#2a2450", "#3b3368", "#1c1838", (16, 30), 2),  # the dream ramp: violet like the sky (16, 18), never grey smoke
    ("#3b3368", "#50467f", "#2a2450", (22, 40), 2),
    ("#50467f", "#685b94", "#3b3368", (24, 44), 1),
]


def hexrgb(h: str) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def _noise1(rng: random.Random, n: int, step: int) -> list[float]:
    """Smooth 1D value noise, n samples, a random key every `step`."""
    keys = [rng.random() for _ in range(n // step + 3)]
    out = []
    for x in range(n):
        k, t = divmod(x, step)
        t = t / step
        t = t * t * (3 - 2 * t)
        out.append(keys[k] * (1 - t) + keys[k + 1] * t)
    return out


def tile(layer: int, variant: int) -> Image.Image:
    """Session 5 (the lead: "rows of round, flat purple puffs"; mock-ups 05/18: torn, streaked cloud): each mass is a soft envelope (an
    ellipse, flatter underneath) multiplied by value noise that is fine across and long up and down, so its edges tear into vertical
    streaks (the fall streaming them past him); thresholded with a 4x4 ordered dither (ragged, never a smooth or round edge); shaded in three
    tones by density; the topmost pixel of every column lit."""
    body, rim, belly, (r0, r1), n = LAYERS[layer]
    rng = random.Random(layer * 13 + variant * 7 + 3)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if layer == 2 and variant == 1:
        return im
    p = im.load()
    cb, cr, cl = hexrgb(body), hexrgb(rim), hexrgb(belly)
    nz = Image.effect_noise((W // 8 + 2, H // 30 + 2), 64).resize((W, H), Image.BICUBIC)
    nz2 = Image.effect_noise((W // 40 + 2, H // 40 + 2), 64).resize((W, H), Image.BICUBIC)
    npx, npx2 = nz.load(), nz2.load()
    dens = [[0.0] * H for _ in range(W)]
    for m in range(n):
        width = rng.randint(360, 600)
        cx = rng.randint(width // 2 + 10, W - width // 2 - 10) if n == 1 else (m * W // n + W // (2 * n) + rng.randint(-60, 60))
        hh = rng.randint(r1 + 34, r1 + 62)
        cy = rng.randint(hh + 20, H - hh // 2 - 30)
        for x in range(max(0, cx - width // 2), min(W, cx + width // 2)):
            for y in range(max(0, cy - hh - 30), min(H, cy + hh // 2 + 40)):
                dx = (x - cx) / (width / 2.0)
                dy = (y - cy) / (hh if y < cy else hh * 0.45)
                env = 1.0 - (dx * dx + dy * dy)
                if env <= -0.3:
                    continue
                v = env + (npx[x, y] - 128) / 128.0 * 0.55 + (npx2[x, y] - 128) / 128.0 * 0.35
                dens[x][y] = max(dens[x][y], v)
    for x in range(W):
        for y in range(H):
            v = dens[x][y]
            d = BAYER[(y % 4) * 4 + (x % 4)] / 16.0
            if v < 0.05 + d * 0.25:
                continue
            below = dens[x][min(H - 1, y + 5)]
            above = dens[x][max(0, y - 7)]
            if below < 0.1 + d * 0.15:
                c = cl  # the frayed underside
            elif above < 0.1 + d * 0.2:
                c = cr if d < 0.5 else cb  # near the lit top, dithered into the body
            else:
                c = cb
            p[x, y] = c
    # the lit top of every column and of every tear (a pixel with clear air above it), the storm light from above
    for x in range(W):
        for y in range(1, H):
            if p[x, y][3] and not p[x, y - 1][3]:
                p[x, y] = cr
                if y + 1 < H and p[x, y + 1][3] and (x + y) % 2 == 0:
                    p[x, y + 1] = cr
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for layer in range(3):
        for v in range(3):
            tile(layer, v).save(OUT / f"c{layer}_{v}.png")
    print("clouds ->", OUT)


if __name__ == "__main__":
    main()
