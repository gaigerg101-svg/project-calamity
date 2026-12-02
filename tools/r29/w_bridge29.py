"""Run 29 W item 3: the old bridge's deck redrawn to match the painting (GG's 03_bridge: "a 1 px code line" rope, flat plank stripe, posts
as plain bars). Same geometry as Run 28's deck (posts every 96 px from x 524, the walk line at y 320, the break cut by road.gd), drawn
as pixel art in the dusk's light: a 2 px twisted handrail rope sagging between posts (lit top, shadowed underside), hangers every 12 px
with a lit knot, bark-shaded posts with moss caps and rope lashings, and single boards of uneven width with gaps, each lit on its top
edge by the lavender sky and dark below. Writes art/arenas/road/deck_r29.png (1280 x 360).
  python tools/r29/w_bridge29.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "arenas" / "road" / "deck_r29.png"
W, H = 1280, 360
X0, X1 = 520, 1280
POSTS = list(range(524, 1280, 96))
FLOOR = 320
ROPE_TOP = 293
SAG = 7
C = {
    "rope_lit": (132, 118, 126), "rope": (104, 90, 98), "rope_dk": (88, 76, 84),  # the twist kept low-contrast (never a dotted line)
    "hang": (70, 58, 66), "knot": (130, 116, 124),
    "bark_dk": (30, 22, 26), "bark": (58, 40, 40), "bark_md": (78, 56, 52), "bark_lit": (104, 82, 82),
    "moss": (58, 72, 58), "moss_lit": (84, 98, 78),
    "gap": (22, 16, 22), "board": [(70, 50, 50), (62, 45, 47), (80, 58, 54), (66, 50, 46)], "board_lit": (120, 100, 106),
    "board_dk": (38, 28, 32), "beam": (28, 21, 26),
}


def put(a: np.ndarray, x: int, y: int, c: tuple) -> None:
    if X0 <= x < W and 0 <= y < H:
        a[y, x, :3] = c
        a[y, x, 3] = 255


def main() -> None:
    rng = np.random.default_rng(29)
    a = np.zeros((H, W, 4), dtype=np.uint8)
    # boards: rows 320-326, the top row lit, the bottom row dark; a beam under them
    x = X0
    while x < W:
        w = int(rng.integers(5, 9))
        base = C["board"][int(rng.integers(0, 4))]
        for xx in range(x, min(W, x + w)):
            for yy in range(FLOOR, FLOOR + 7):
                c = base
                if yy == FLOOR:
                    c = C["board_lit"] if (xx - x) not in (0,) else base
                elif yy >= FLOOR + 5:
                    c = C["board_dk"]
                elif (xx * 7 + yy * 3) % 11 == 0:
                    c = C["board_dk"]  # a grain fleck
                put(a, xx, yy, c)
        if x + w < W:
            for yy in range(FLOOR + 1, FLOOR + 7):
                put(a, x + w, yy, C["gap"])
        x += w + 1
    for xx in range(X0, W):
        put(a, xx, FLOOR + 7, C["beam"])
    # the handrail rope between each pair of posts (and on past the last post to the right edge)
    spans = list(zip(POSTS, POSTS[1:] + [W + 40]))
    for p0, p1 in spans:
        half = (p1 - p0) / 2.0
        mid = p0 + half
        for xx in range(p0 + 3, min(W, p1)):
            t = (xx - mid) / half
            y = int(round(ROPE_TOP + SAG * (1.0 - t * t)))
            put(a, xx, y, C["rope_dk"] if xx % 3 == 0 else C["rope_lit"])  # the twist: every third strand in shadow
            put(a, xx, y + 1, C["rope"] if xx % 3 != 1 else C["rope_dk"])
            if (xx - p0) % 12 == 6 and xx < p1 - 3:  # a hanger down to the boards, a lit knot where it meets the rope
                put(a, xx, y + 2, C["knot"])
                for yy in range(y + 3, FLOOR):
                    put(a, xx, yy, C["hang"])
    # posts: 6 px of bark, lit on the sky side, a moss cap, a rope lashing at the rail
    for p in POSTS:
        ramp = [C["bark_dk"], C["bark_lit"], C["bark_md"], C["bark"], C["bark"], C["bark_dk"]]
        for i, xx in enumerate(range(p - 1, p + 5)):
            for yy in range(ROPE_TOP - 4, FLOOR + 9):
                c = ramp[i]
                if (yy * 5 + xx) % 9 == 0 and 0 < i < 5:
                    c = C["bark_dk"]
                put(a, xx, yy, c)
        for i, xx in enumerate(range(p - 2, p + 6)):  # the moss cap, ragged
            put(a, xx, ROPE_TOP - 5, C["moss_lit"] if i in (2, 3, 4) else C["moss"])
            if i in (1, 3, 5, 6):
                put(a, xx, ROPE_TOP - 4, C["moss"])
        for xx in range(p - 1, p + 5):  # the lashing
            put(a, xx, ROPE_TOP + 1, C["rope_lit"] if xx % 2 else C["rope_dk"])
            put(a, xx, ROPE_TOP + 3, C["rope"] if xx % 2 else C["rope_dk"])
    Image.fromarray(a).save(OUT)
    print("W BRIDGE29", OUT)


if __name__ == "__main__":
    main()
