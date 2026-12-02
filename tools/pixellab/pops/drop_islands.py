#!/usr/bin/env python3
"""drop_islands (Run 11 A7, critic b2): every drawing of a clip keeps only its body: opaque pixel islands (8-connected, no growing) smaller
than MAX_PX that are not the largest island are erased (baked sparks and arc specks PixelLab left near the head or the boots).

    python -I tools/pixellab/pops/drop_islands.py sword_cleave_hit_run [--max=12]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]


def main() -> int:
    clip = sys.argv[1]
    mx = 12
    for a in sys.argv[2:]:
        if a.startswith("--max="):
            mx = int(a[6:])
    info = json.loads((ROOT / "data" / "anim" / "hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    p = ROOT / "assets" / "approved" / "hero_pl" / f"{clip}.png"
    a = np.array(Image.open(p).convert("RGBA"))
    total = 0
    for i in range(a.shape[1] // w):
        c = a[:, i * w:(i + 1) * w]
        lab, n = ndimage.label(c[..., 3] > 127, structure=np.ones((3, 3)))
        if n < 2:
            continue
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        big = int(np.argmax(sizes)) + 1
        for k in range(1, n + 1):
            if k != big and sizes[k - 1] < mx:
                c[lab == k] = 0
                total += int(sizes[k - 1])
                print(f"{clip} d{i}: erased {int(sizes[k - 1])} px island")
    Image.fromarray(a).save(p)
    print(f"{clip}: {total} px erased")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
