"""Run 50 R: every neighbouring pair of a Run 50 clip's drawings with each part's largest move (px) at or above a threshold (the spacing meter's detail).
  python tools/r50r/pairs.py gallop [--stage] [--min 6]"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import spacing  # noqa: E402


def main() -> None:
    import tracks50  # noqa: E402
    name = sys.argv[1]
    mn = float(next((a.split("=")[1] for a in sys.argv if a.startswith("--min=")), 6))
    fn = tracks50.SPECS[name][0]
    spec = fn()
    poses, rigs, shifts, names = spacing.poses_of(spec, True)
    wp = [spacing.world_points(rigs[i], poses[i], shifts[i]) for i in range(len(poses))]
    n = len(poses)
    loop = bool(spec.get("loop"))
    for i in range(n - (0 if loop else 1)):
        j = (i + 1) % n
        if names[i] != names[j]:
            print(i, ">", j, "crossing")
            continue
        row = []
        for pi, p in enumerate(rigs[i].parts):
            a, b = wp[i][pi], wp[j][pi]
            if a.shape[1] == 0:
                continue
            d = float(np.sqrt(((a - b) ** 2).sum(0)).max())
            if d >= mn:
                row.append(f"{p['name']}:{d:.0f}")
        print(i, ">", j, " ".join(row))


if __name__ == "__main__":
    main()
