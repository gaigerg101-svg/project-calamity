#!/usr/bin/env python3
"""Run 62 lane H: the Rot Serpent's head atlas against main's: every one of main's cells (row_angle) byte-identical in pixels and placement,
the rows unchanged but `strike` (+ the new last row). python tools/r62h/verify_serpent62h.py [<ref, default main>]"""
import io
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    ref = sys.argv[1] if len(sys.argv) > 1 else "main"
    g = lambda p: subprocess.run(["git", "-C", str(ROOT), "show", f"{ref}:{p}"], capture_output=True).stdout  # noqa: E731
    oj = json.loads(g("data/bosses/r58_serpent_head.json"))
    oa = np.asarray(Image.open(io.BytesIO(g("assets/bosses/r36_serpent/r58_heads_packed.png"))).convert("RGBA"))
    nj = json.loads((ROOT / "data/bosses/r58_serpent_head.json").read_text())
    na = np.asarray(Image.open(ROOT / "assets/bosses/r36_serpent/r58_heads_packed.png").convert("RGBA"))
    bad = 0
    for k, (x, y, w, h, ox, oy) in oj["packed"].items():
        n = nj["packed"].get(k)
        if n is None or tuple(n[2:]) != (w, h, ox, oy) or not np.array_equal(oa[y:y + h, x:x + w], na[n[1]:n[1] + n[3], n[0]:n[0] + n[2]]):
            bad += 1
            print("DIFF", k)
    changed = {k: v for k, v in nj["rows"].items() if oj["rows"].get(k) != v}
    print(f"cells {len(oj['packed'])} -> {len(nj['packed'])}; rows changed {changed}; atlas {na.shape[1]}x{na.shape[0]}; "
          + ("OLD CELLS IDENTICAL" if bad == 0 else f"{bad} DIFFS"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
