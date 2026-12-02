#!/usr/bin/env python3
"""Run 18 lane B: remove the loose specks (opaque clusters of 3 px or fewer, 8-connected, apart from the drawing) from the hand close-up
drawings (assets/approved/cutscenes/hand_catch/hand_<k>.png and _front): at 1x they read as warm dust dots, and gold means parry only.
  python -I tools/r18b/hand_specks.py"""
from pathlib import Path

from PIL import Image

D = Path(__file__).resolve().parents[2] / "assets" / "approved" / "cutscenes" / "hand_catch"


def clean(p: Path) -> int:
    im = Image.open(p).convert("RGBA")
    px = im.load()
    w, h = im.size
    seen = set()
    gone = 0
    for y in range(h):
        for x in range(w):
            if (x, y) in seen or not px[x, y][3]:
                continue
            comp, stack = [], [(x, y)]
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in seen and px[nx, ny][3]:
                            seen.add((nx, ny))
                            stack.append((nx, ny))
            if len(comp) <= 3:
                for q in comp:
                    px[q] = (0, 0, 0, 0)
                gone += len(comp)
    if gone:
        im.save(p)
    return gone


if __name__ == "__main__":
    for k in range(9):
        for suf in ("", "_front"):
            p = D / f"hand_{k}{suf}.png"
            if p.exists():
                print(p.name, clean(p))
