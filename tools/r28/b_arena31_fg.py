"""Run 31 B (GG screenshot 19, the leftover): the wide arena's front layer carried two cut silhouettes (a flat slab with arches over it, at
both screen edges, y ~290-365 of the 540 picture) that read as a platform cut off at the edge, with no collider. This writes
art/arenas/forest/sapheart_wide/arena_fg31.png = arena_fg.png without them (each removed as the connected opaque shape grown from a
seed pixel on its slab, kept inside its side's box). The room uses it with R31 SAPHEART REBUILT ON; OFF = the Run 30 file.
  python tools/r28/b_arena31_fg.py
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, "art", "arenas", "forest", "sapheart_wide")
SEEDS = [((60, 350), (0, 270, 160, 372)), ((1240, 350), (1120, 270, 1280, 372))]


def main():
    im = Image.open(os.path.join(D, "arena_fg.png")).convert("RGBA")
    px = im.load()
    total = 0
    for (sx, sy), (x0, y0, x1, y1) in SEEDS:
        assert px[sx, sy][3] == 255, (sx, sy)
        q = deque([(sx, sy)])
        seen = {(sx, sy)}
        while q:
            x, y = q.popleft()
            px[x, y] = (0, 0, 0, 0)
            total += 1
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if x0 <= nx < x1 and y0 <= ny < y1 and (nx, ny) not in seen and px[nx, ny][3] == 255:
                    seen.add((nx, ny))
                    q.append((nx, ny))
    im.save(os.path.join(D, "arena_fg31.png"))
    print("cleared %d px -> arena_fg31.png" % total)


if __name__ == "__main__":
    main()
