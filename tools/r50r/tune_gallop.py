"""Run 50 R: try gallop foot columns and report the worst part jump between neighbouring drawings and the worst plant error (a scratch tuner).
  python tools/r50r/tune_gallop.py fh=114 ff=206 ..."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import spacing  # noqa: E402
import tracks50 as T  # noqa: E402


def worst() -> list:
    spec = T.gallop_spec()
    poses, rigs, shifts, names = spacing.poses_of(spec, True)
    wp = [spacing.world_points(rigs[i], poses[i], shifts[i]) for i in range(len(poses))]
    n = len(poses)
    out = []
    for i in range(n):
        j = (i + 1) % n
        for pi, p in enumerate(rigs[i].parts):
            a, b = wp[i][pi], wp[j][pi]
            if a.shape[1]:
                out.append((round(float(np.sqrt(((a - b) ** 2).sum(0)).max()), 1), f"{i}>{j} {p['name']}"))
    out.sort(reverse=True)
    return out[:4] + [("shift", max(abs(s) for s in shifts))]


def main() -> None:
    f = dict(T.GALLOP["feet"])
    for a in sys.argv[1:]:
        k, v = a.split("=")
        if k in f:
            td, lo, x0, lift, tuck = f[k]
            f[k] = (td, lo, float(v), lift, tuck)
        else:
            T.GALLOP[k] = float(v)
    T.GALLOP["feet"] = f
    print(sys.argv[1:], worst())


if __name__ == "__main__":
    main()
