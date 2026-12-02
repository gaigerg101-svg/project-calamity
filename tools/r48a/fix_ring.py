"""Run 48 lane A: a dark halo RING the cleaner left on a hop drawing whose two pins have no stamped arc (p1_hurt: r15 114 / 582 have none on the
glow sheet, so the cleaner stamps nothing and erases nothing; the model drew a 1 px ring, which the outline pass turned all dark).

  python tools/r48a/fix_ring.py <seg> <cell> [--x0=95 --x1=128]

Erases the 8-connected component of outline-coloured pixels that holds the topmost opaque pixel within x0..x1 (the ring's top), keeping every
pixel of it that touches (4-neighbour) a non-outline opaque pixel (the head's own outline), then re-outlines around what was erased.
Prints how many pixels went; re-makes the segment's sheet and strip.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
import clean_desire as CD  # noqa: E402


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    seg, k = pos[0], int(pos[1])
    x0, x1 = int(o.get("x0", "95")), int(o.get("x1", "128"))
    d = CD.DEFAULT_OUT / "hall" / seg
    meta = json.loads((d / "seg.json").read_text(encoding="utf-8"))
    outline = tuple(int(v) for v in CD.outline_colour(np.array(meta["source"]["ramp"])))
    f = np.array(Image.open(d / "frames.png").convert("RGBA"))
    c = f[:, k * 160:(k + 1) * 160].copy()
    m = c[..., 3] > 0
    dark = m & np.all(c[..., :3] == np.array(outline), -1)
    ys, xs = np.where(m[:, x0:x1])
    top = int(ys.min())
    tx = int(xs[ys == top][0]) + x0
    lab, n = CD.components(dark)
    ring = lab == lab[top, tx]
    if not dark[top, tx]:
        print("the topmost pixel is not outline-coloured: nothing done")
        return 1
    other = m & ~dark
    p = np.pad(other, 1)
    touch = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    box = np.zeros_like(m)
    box[top:top + 12, x0:x1] = True  # only round the head's top: a thin dark claw or wing tip elsewhere is part of the same outline component
    erase = ring & ~touch & box
    c[erase] = 0
    fl = CD.floating_pixels(c) & CD._dil8(CD._dil8(box))  # crumbs the ring left (an ivory pixel of it with its own outline)
    lab2, n2 = CD.components(fl)
    for i in range(1, n2 + 1):
        if int((lab2 == i).sum()) < 10:
            c[lab2 == i] = 0
            erase |= lab2 == i
    near = CD._dil8(CD._dil8(erase))
    ol = CD.outline_pass(c, outline)
    c[near] = ol[near]
    f[:, k * 160:(k + 1) * 160] = c
    Image.fromarray(f).save(d / "frames.png")
    CD.sheet(d)
    CD.strip_png(d)
    print(f"{seg} cell {k}: erased {int(erase.sum())} ring pixels (ring {int(ring.sum())}, kept {int((ring & touch).sum())} on the head)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
