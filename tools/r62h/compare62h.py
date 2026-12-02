#!/usr/bin/env python3
"""Run 62 lane H: old (Run 60 rig60) vs new (rig62h) drawings of the named clips, row pairs on the hall's dark, cropped, at --scale (default 2).
python tools/r62h/compare62h.py <out.png> clip [clip ...] [--scale=2]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r62h"))
import rig62h  # noqa: E402


def main() -> int:
    out = Path(sys.argv[1])
    names = [a for a in sys.argv[2:] if not a.startswith("--")]
    sc = int(next((a.split("=")[1] for a in sys.argv if a.startswith("--scale=")), "2"))
    new_f, new_m, old_m = rig62h.bake_all()
    old_f, _ = rig62h.R.bake_all()
    x0, x1, y0 = 20, 190, 60
    rows = []
    for nm in names:
        for fr, mt, tag in ((old_f, old_m, "old"), (new_f, new_m, "new")):
            ims = [fr[i][y0:, x0:x1] for i in mt["clips"][nm]["frames"]]
            w = sum(i.shape[1] + 2 for i in ims)
            r = np.zeros((rig62h.CH - y0, w, 4), np.uint8)
            r[...] = (34, 32, 52, 255) if tag == "old" else (40, 38, 60, 255)
            x = 0
            for i in ims:
                m = i[..., 3] > 0
                r[:, x:x + i.shape[1]][m] = i[m]
                x += i.shape[1] + 2
            rows.append(r)
    W = max(r.shape[1] for r in rows)
    H = sum(r.shape[0] + 3 for r in rows)
    g = np.zeros((H, W, 4), np.uint8)
    g[...] = (255, 255, 255, 255)
    y = 0
    for r in rows:
        g[y:y + r.shape[0], :r.shape[1]] = r
        y += r.shape[0] + 3
    im = Image.fromarray(g)
    im.resize((im.width * sc, im.height * sc), Image.NEAREST).save(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
