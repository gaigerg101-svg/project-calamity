"""Lane D: the gorge's near band from the painted near wall (Run 29). The pro wall was opaque to the canvas edge on many rows (a straight
cut showed against the far band): its inner edge is carved ragged (a slow random walk, whole px, x 132-156, so it always covers the
far band's edge at 128), the new edge gets a 1 px cool rim (#4a4166), the rock is graded 12% darker than the far band (nearer = darker),
and the right wall is the left one mirrored (offset ~180 rows in the scene so a different stretch of rock is in view) and shifted
cooler and 7% darker (the lead: the sides must not read as a mirror).
usage: python tools/r29/d_gorge_near.py   (reads art/wip/r29d/r29_near_raw.png, writes art/arenas/gorge/r29_near_l.png / _r.png)
"""
from __future__ import annotations

import random
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "art/wip/r29d/r29_near_raw.png"
OUT = ROOT / "art/arenas/gorge"
RIM = (0x4A, 0x41, 0x66)


def main() -> int:
    im = Image.open(RAW).convert("RGBA")
    w, h = im.size
    px = im.load()
    rng = random.Random(2917)
    e = 146.0
    v = 0.0
    for y in range(h):
        v = max(-1.2, min(1.2, v + rng.uniform(-0.45, 0.45)))
        e = max(132.0, min(156.0, e + v))
        if e in (132.0, 156.0):
            v = -v * 0.5
        cut = int(round(e))
        for x in range(cut, w):
            px[x, y] = (0, 0, 0, 0)
    for y in range(h):  # grade: nearer = darker (12%); the rim on the new inner edge
        last = -1
        for x in range(w):
            p = px[x, y]
            if p[3]:
                px[x, y] = (int(p[0] * 0.88), int(p[1] * 0.88), int(p[2] * 0.88), 255)
                last = x
        if last >= 0 and last >= 128:
            px[last, y] = (*RIM, 255)
    tmp = ROOT / "art/wip/r29d/r29_near_carved.png"
    im.save(tmp)
    subprocess.run([sys.executable, str(ROOT / "tools/r29/d_grain.py"), str(tmp), str(OUT / "r29_near_l.png")], check=True)
    r = ImageOps.mirror(Image.open(OUT / "r29_near_l.png").convert("RGBA"))
    rp = r.load()
    for y in range(r.size[1]):  # the lead: a small value/hue shift so the two sides never read as a mirror (cooler, 7% darker)
        for x in range(r.size[0]):
            p = rp[x, y]
            if p[3]:
                rp[x, y] = (int(p[0] * 0.90), int(p[1] * 0.93), min(255, int(p[2] * 0.98)), 255)
    r.save(OUT / "r29_near_r.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
