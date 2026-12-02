#!/usr/bin/env python3
"""Run 21 lane A: Run 18 B's rule for the eye socket (tests/r18b_eye_test.gd): where the drawing paints its own eye light (a warm near-white:
every channel >= 170, r >= g >= b) within 3 px, the socket IS that pixel. Snaps the eye of the named clips to the nearest such pixel
(the eye sockets Run 21 wrote: the new bow clips, the up-band and raised-hand fixes). Prints what moved.

    python -I tools/r21/a_eye_snap.py clip [clip ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SOCK = ROOT / "data" / "anim" / "hero_pl" / "sockets"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"


def warm(p: np.ndarray) -> bool:
    r, g, b, a = (int(v) for v in p)
    return a > 127 and min(r, g, b) >= 170 and r >= g >= b


def main() -> int:
    for c in sys.argv[1:]:
        sp = SOCK / f"{c}_sockets.json"
        d = json.loads(sp.read_text(encoding="utf-8"))
        cw0 = d.get("cell_size", [64, 64])
        moved = 0
        for name, st in d["strips"].items():
            im = np.array(Image.open(STRIPS / (st.get("dir") or "") / f"{name}.png").convert("RGBA"))
            cw = int(st.get("cell", cw0)[0])
            for dr in st["drawings"]:
                e = dr.get("eye")
                if not e:
                    continue
                x0 = int(dr["i"]) * cw
                ex, ey = int(e[0]), int(e[1])
                if 0 <= ey < im.shape[0] and warm(im[ey, x0 + ex]):
                    continue
                best = None
                for oy in range(-3, 4):
                    for ox in range(-3, 4):
                        x, y = ex + ox, ey + oy
                        if 0 <= x < cw and 0 <= y < im.shape[0] and warm(im[y, x0 + x]):
                            dd = ox * ox + oy * oy
                            if best is None or dd < best[0]:
                                best = (dd, x, y)
                if best:
                    dr["eye"] = [best[1], best[2]]
                    moved += 1
        print(c, "snapped", moved)
        if moved:
            sp.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
