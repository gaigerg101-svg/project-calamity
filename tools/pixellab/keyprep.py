#!/usr/bin/env python3
"""keyprep: turn chosen take frames into SNAPPED start/end keys for the next PixelLab call (Run 05 lane A, A-s2).

    python -I tools/pixellab/keyprep.py name=takes/H2c/raw/f04.png [name2=src2 ...] [--out assets/wip/hero_pixellab/keys2] [--canvas 128x96 --baseline 91 --pivot-x 48]

Each frame goes through the same steps as assemble.py (snap_hero with the cloth lift, largest blob, rear boot on the pivot, lowest row on the
baseline) and is written as <out>/<name>.png on the canvas, so the take that starts from it keeps the final palette and the final place.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import assemble  # noqa: E402
import pl_common as pc  # noqa: E402
from PIL import Image  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("items", nargs="+")
    ap.add_argument("--out", default=str(assemble.HP / "keys2"))
    ap.add_argument("--canvas", default="128x96")
    ap.add_argument("--baseline", type=int, default=pc.BASELINE_Y)
    ap.add_argument("--pivot-x", type=int, default=pc.PIVOT_X)
    ap.add_argument("--align", default="rear")
    a = ap.parse_args()
    cw, ch = (int(v) for v in a.canvas.split("x"))
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    for it in a.items:
        name, src = it.split("=", 1)
        frames, _ = assemble.build({"canvas": [cw, ch], "baseline": a.baseline, "pivot_x": a.pivot_x, "align": a.align,
                                    "drawings": [{"src": src, "hold": 1}]})
        Image.fromarray(frames[0], "RGBA").save(out / f"{name}.png")
        print("wrote", out / f"{name}.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
