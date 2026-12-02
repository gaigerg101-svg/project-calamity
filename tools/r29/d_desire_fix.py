"""Lane D: the critic's three fixes on a Desire drawing (Run 29, 0 generations), by hand in code, whole pixels only.

1. the halo: the ring (its own component above the head) recoloured to dark antique brass (#9c6a42, top pixels #b08d57) and
   opened into an arc: every ring pixel below `--halo_cut` rows from its top is removed (a gap on both sides).
2. the face: two brass eye pixels, a one-pixel upturned smile, a few dim amber vein pixels (#8a4410) on the face, neck and hands;
   positions are per drawing (FACE below, keyed by the file's stem).
3. a 1 px cool rim (#4a4166 / #5e6a90) on the dark robe's inner edge on the right side and along the hem.

usage: python tools/r29/d_desire_fix.py <in.png> <out.png> [--face=<key>] [--halo_cut=9]
"""
from __future__ import annotations

import math
import sys

from PIL import Image

BRASS = (0x9C, 0x6A, 0x42)
BRASS_LIT = (0xB0, 0x8D, 0x57)
VEIN = (0x8A, 0x44, 0x10)
VEIN_LIT = (0xE0, 0x8A, 0x14)
SMILE = (0x6B, 0x42, 0x30)
RIM = (0x4A, 0x41, 0x66)
RIM_LIT = (0x5E, 0x6A, 0x90)
ARC_FROM = -165.0  # the halo arc's ends (degrees; -90 = straight up)
ARC_TO = -15.0

# per drawing: eyes, smile (dark), smile corners (soft), skin fill (reset the old mouth), veins
FACE: dict[str, dict] = {
    "b0": {
        "eyes": [(65, 19), (68, 19)],
        "reset": [((65, 23), (0xCC, 0xB4, 0x9A)), ((66, 23), (0xCC, 0xB4, 0x9A)), ((67, 23), (0xCC, 0xB4, 0x9A))],
        "smile": [(66, 23), (67, 23)],
        "corners": [(65, 22), (68, 22)],
        "veins": [(67, 25), (66, 26), (51, 69), (52, 70), (77, 69), (77, 70)],
    },
}


def lum(c: tuple) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def component(im: Image.Image, seed: tuple[int, int]) -> set[tuple[int, int]]:
    px = im.load()
    w, h = im.size
    seen: set[tuple[int, int]] = set()
    todo = [seed]
    while todo:
        x, y = todo.pop()
        if (x, y) in seen or not (0 <= x < w and 0 <= y < h) or px[x, y][3] == 0:
            continue
        seen.add((x, y))
        todo += [(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy]
    return seen


def fix_halo(im: Image.Image, cut: int) -> int:
    """Every opaque pixel outside the body's 8-connected component (the largest) and above the shoulders is the halo."""
    px = im.load()
    w, h = im.size
    left = {(x, y) for y in range(h) for x in range(w) if px[x, y][3]}
    comps: list[set[tuple[int, int]]] = []
    while left:
        seed = next(iter(left))
        c = component(im, seed)
        comps.append(c)
        left -= c
    comps.sort(key=len, reverse=True)
    body_top = min(y for _, y in comps[0])
    ring: set[tuple[int, int]] = set()
    for c in comps[1:]:
        if max(y for _, y in c) < body_top + 30:
            ring |= c
    if not ring:
        return 0
    xs = [x for x, _ in ring]
    ys = [y for _, y in ring]
    for (x, y) in ring:
        px[x, y] = (0, 0, 0, 0)
    # redraw it as one clean 1 px arc (the critic: a thin open arc, a gap on both sides; never dotted)
    cx = (min(xs) + max(xs)) / 2.0
    cy = (min(ys) + max(ys)) / 2.0
    rx = (max(xs) - min(xs)) / 2.0
    ry = (max(ys) - min(ys)) / 2.0
    pts: list[tuple[int, int]] = []
    steps = 720
    for i in range(steps + 1):
        t = math.radians(ARC_FROM + (ARC_TO - ARC_FROM) * i / steps)
        q = (int(round(cx + rx * math.cos(t))), int(round(cy + ry * math.sin(t))))
        if not pts or pts[-1] != q:
            pts.append(q)
    thin: list[tuple[int, int]] = []
    for q in pts:  # drop an L-corner pixel so the line is 1 px (8-connected)
        if len(thin) >= 2 and abs(q[0] - thin[-2][0]) <= 1 and abs(q[1] - thin[-2][1]) <= 1:
            thin[-1] = q
        else:
            thin.append(q)
    for (x, y) in thin:
        if 0 <= x < w and 0 <= y < h and px[x, y][3] == 0:
            lit = abs(x - cx) < rx * 0.35 and y < cy
            px[x, y] = (*(BRASS_LIT if lit else BRASS), 255)
    return len(ring)


def fix_face(im: Image.Image, key: str) -> None:
    spec = FACE.get(key)
    if spec is None:
        return
    px = im.load()
    for (x, y), c in spec.get("reset", []):
        px[x, y] = (*c, 255)
    for x, y in spec.get("eyes", []):
        px[x, y] = (*BRASS_LIT, 255)
    for x, y in spec.get("smile", []):
        px[x, y] = (*SMILE, 255)
    for x, y in spec.get("corners", []):
        px[x, y] = (*SMILE, 255)
    for x, y in spec.get("veins", []):
        px[x, y] = (*VEIN, 255)
    for x, y in spec.get("veins_lit", []):
        px[x, y] = (*VEIN_LIT, 255)


def fix_rim(im: Image.Image) -> int:
    src = im.copy()
    s = src.load()
    px = im.load()
    w, h = im.size

    def outer(x: int, y: int) -> bool:  # transparent or near-black outline
        if not (0 <= x < w and 0 <= y < h):
            return True
        p = s[x, y]
        return p[3] == 0 or lum(p[:3]) < 12

    n = 0
    for y in range(h):
        for x in range(w):
            p = s[x, y]
            if p[3] == 0:
                continue
            L = lum(p[:3])
            if L < 12 or L > 60:
                continue  # the outline itself and anything not dark robe stays
            right = outer(x + 1, y) and (x + 1 >= w or s[x + 1, y][3] == 0 or outer(x + 2, y))
            below = outer(x, y + 1) and (y + 1 >= h or s[x, y + 1][3] == 0 or outer(x, y + 2))
            if right or below:
                px[x, y] = (*(RIM_LIT if L > 35 else RIM), 255)
                n += 1
    return n


def main() -> int:
    src, dst = sys.argv[1], sys.argv[2]
    key = None
    cut = 9
    for a in sys.argv[3:]:
        if a.startswith("--face="):
            key = a.split("=", 1)[1]
        if a.startswith("--halo_cut="):
            cut = int(a.split("=", 1)[1])
    im = Image.open(src).convert("RGBA")
    nh = fix_halo(im, cut)
    if key:
        fix_face(im, key)
    nr = fix_rim(im)
    im.save(dst)
    print(f"{dst}: halo {nh} px recoloured/opened, rim {nr} px")
    return 0


if __name__ == "__main__":
    sys.exit(main())
