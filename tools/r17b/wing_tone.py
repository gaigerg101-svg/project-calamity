#!/usr/bin/env python3
"""Run 17 lane B (lead, session 2: "the idle's cream rags vs the wind-ups' crimson bat wings read as two creatures"): one wing design.
The base form (the idle, the stalk, the Snatch: most of its time on screen) has a crimson-wine wing-cape over cream rags. Many Run 16 drawings
filled their wing membranes with the near-black `night` (26, 21, 38) instead, so the same wing read as a second, black-winged creature.
This recolours the INSIDE of large night areas (a pixel with 3+ night neighbours: never a 1 px outline) to the cape's own dark wine
(78, 16, 48), and every second such pixel next to a wine pixel to the mid wine (90, 30, 46), so the membranes join the cape's ramp.
Outlines, hair and body shading are untouched (they are other colours, or 1-2 px lines)."""
from PIL import Image

NIGHT, WINE_DK, WINE = (26, 21, 38), (78, 16, 48), (90, 30, 46)


def wine_wings(im: Image.Image) -> tuple[Image.Image, int]:
    out = im.copy()
    src, dst = im.load(), out.load()
    w, h = im.size
    n = 0
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not src[x, y][3] or src[x, y][:3] != NIGHT:
                continue
            k = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if src[x + dx, y + dy][3] and src[x + dx, y + dy][:3] == NIGHT)
            if k < 3:
                continue
            near_wine = any(src[x + dx, y + dy][3] and src[x + dx, y + dy][:3] in (WINE, WINE_DK) for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2)
                            if 0 <= x + dx < w and 0 <= y + dy < h)
            dst[x, y] = (WINE if near_wine and (x + y) % 2 else WINE_DK) + (255,)
            n += 1
    return out, n
