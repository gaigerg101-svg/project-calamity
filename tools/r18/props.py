#!/usr/bin/env python3
"""Run 18 lane C: small original props drawn in code (no source picture), palette colours, 1 px = 1 game px, alpha 0/255.

  art/props/opening_drum.png  36 x 42: a broken fluted column drum with a carved gargoyle head, the thing that falls with him in the
                              opening's ATTACK lesson (replaces the purple placeholder box, GG's 03_sky_opening.png). The gargoyle's
                              mouth sits on TurretDummy's muzzle (-14, -26) so the tell glows in its mouth.

    python tools/r18/props.py
"""
import random
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
INK, NIGHT, DUSK, MID, LAV, STEEL = "#0b0912", "#1a1526", "#2e2742", "#4a4166", "#766c98", "#b5b4d0"


def rgb(h: str) -> tuple:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def drum() -> Image.Image:
    W, H = 36, 42
    ox = 18  # image x of the dummy's local x 0 (bottom centre)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    rng = random.Random(18)
    x0, x1 = ox - 11, ox + 11  # the drum: local -11..11
    top = [3 + rng.choice([0, 0, 1, 2, 3, 5]) for _ in range(x1 - x0)]
    for i in range(1, len(top) - 1):  # a broken top: chunky steps, never single-pixel spikes
        if abs(top[i] - top[i - 1]) > 2 and abs(top[i] - top[i + 1]) > 2:
            top[i] = top[i - 1]
    bot = [H - 1 - rng.choice([0, 0, 0, 1, 2]) for _ in range(x1 - x0)]
    for i, x in enumerate(range(x0, x1)):
        u = i / (x1 - x0 - 1)  # 0 left .. 1 right: the light comes from the upper left
        col = LAV if u < 0.28 else (MID if u < 0.7 else DUSK)
        for y in range(top[i], bot[i] + 1):
            c = col
            if (i % 5) == 2 and 0.1 < u < 0.92:  # the flutes
                c = MID if col == LAV else (DUSK if col == MID else NIGHT)
            if y == top[i] or y == top[i] + 1:
                c = STEEL if u < 0.5 and y == top[i] else (LAV if u < 0.7 else MID)  # the broken face catches the light
            if y in (H - 9, H - 8):  # a carved ring near the foot
                c = DUSK if y == H - 9 else (LAV if u < 0.5 else MID)
            px[x, y] = rgb(c)
    # cracks
    for (cx, cy, n) in ((x0 + 6, top[6] + 3, 7), (x0 + 15, top[15] + 2, 5)):
        for k in range(n):
            if 0 <= cy + k < H and px[cx + (k // 3) % 2, cy + k][3]:
                px[cx + (k // 3) % 2, cy + k] = rgb(NIGHT)
    # the gargoyle head on the left (its mouth at local (-14, -26) = image (4, 16))
    head = [
        "....KKKK....",
        "..KKDLLDK...",
        ".KDLLSLLDK..",
        "KDLLLLLCCDK.",
        "KLSKLLLCCDDK",
        "KLKKLCCCDDDK",
        ".KK.KCCDDDK.",
        "KK...KDDDK..",
        "KLK.KDDDK...",
        ".KKKDDK.....",
        "...KKK......",
    ]
    cmap = {"K": INK, "D": DUSK, "C": MID, "L": LAV, "S": STEEL}
    hx, hy = 1, 11
    for j, row in enumerate(head):
        for i, ch in enumerate(row):
            if ch in cmap:
                px[hx + i, hy + j] = rgb(cmap[ch])
    # one-pixel ink outline round everything
    out = im.copy()
    op = out.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < W and 0 <= yy < H and px[xx, yy][3] and px[xx, yy][:3] != rgb(INK)[:3]:
                    op[x, y] = rgb(INK)
                    break
    return out


def main() -> None:
    d = ROOT / "art/props"
    d.mkdir(parents=True, exist_ok=True)
    drum().save(d / "opening_drum.png")
    print("wrote", d / "opening_drum.png")


if __name__ == "__main__":
    main()
