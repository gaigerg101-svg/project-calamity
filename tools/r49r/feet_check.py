"""Run 49 R: the feet-line check for every shipped rig clip: the lowest opaque pixel of each drawing against ground_y (a drawing BELOW the line sinks into the floor; a grounded
move's drawings should sit on it). Prints per clip: ground_y, the lowest row range, the drawings below ground_y + 1, the drawings more than 12 px above it (airborne)."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets/bosses/rimefang_r49"


def main() -> int:
    bad = 0
    for j in sorted(D.glob("*.json")):
        if j.stem.endswith(("_red", "_gold")):
            continue
        d = json.loads(j.read_text())
        if d.get("origin") == "wall":
            continue  # the wall clips are not grounded
        cw, ch = d["cell"]
        a = np.array(Image.open(j.with_suffix(".png")).convert("RGBA"))
        g = int(d["ground_y"])
        lows = []
        for i in range(d["frames"]):
            ys = np.where(a[:, i * cw:(i + 1) * cw, 3].any(1))[0]
            lows.append(int(ys.max()) if len(ys) else -1)
        below = [i for i, v in enumerate(lows) if v > g + 1]
        air = [i for i, v in enumerate(lows) if v < g - 12]
        print(f"{j.stem:9s} ground {g:3d} lowest rows {min(lows):3d}..{max(lows):3d}  below the line: {below}  airborne(>12 up): {air}")
        bad += len(below)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
