#!/usr/bin/env python3
"""Run 56 lane B: home's play picture (art/arenas/home31/play.png, 688x384, opaque: the cut-away cottage AND its flat purple sky in one
picture) with its sky and its window glass cut out (alpha 0), so bands behind it show: the sky (flood-filled from the picture's border over
the sky's own colours only) and the window's glass (its blue, inside the window's box).

    python tools/r56b/home_cut.py [--out=art/arenas/home56/play_r56.png]
"""
from __future__ import annotations

import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SKY = {(69, 46, 99), (95, 61, 112), (86, 53, 107), (119, 73, 106), (62, 46, 79)}  # + the far hills at the two edges
GLASS = {(135, 157, 216)}
WINDOW_BOX = (215, 248, 270, 298)


def main() -> int:
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[1:] if a.startswith("--"))}
    out = ROOT / opts.get("out", "art/arenas/home56/play_r56.png")
    im = np.asarray(Image.open(ROOT / "art/arenas/home31/play.png").convert("RGBA")).copy()
    h, w = im.shape[:2]
    rgb = [tuple(int(v) for v in im[y, x, :3]) for y in range(h) for x in range(w)]
    sky = np.array([c in SKY for c in rgb]).reshape(h, w)
    seen = np.zeros((h, w), bool)
    q: deque = deque()
    for x in range(w):
        for y in (0,):
            if sky[y, x]:
                q.append((y, x))
                seen[y, x] = True
    for y in range(h):
        for x in (0, w - 1):
            if sky[y, x] and not seen[y, x]:
                q.append((y, x))
                seen[y, x] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not seen[ny, nx] and sky[ny, nx]:
                seen[ny, nx] = True
                q.append((ny, nx))
    im[..., 3][seen] = 0
    x0, y0, x1, y1 = WINDOW_BOX
    if "--window=1" in sys.argv:  # the window's glass stays by default: a light pane reads as a window (a dark view read as night)
        for y in range(y0, y1):
            for x in range(x0, x1):
                if tuple(int(v) for v in im[y, x, :3]) in GLASS:
                    im[y, x, 3] = 0
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(im, "RGBA").save(out)
    print(out, "sky px", int(seen.sum()), "glass px", int(((im[y0:y1, x0:x1, 3] == 0)).sum()))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
