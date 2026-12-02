"""Run 47 lane A: per take, the difference (% of the union silhouette's pixels) between successive raw frames, f0->f1 ... : a take whose frames repeat (the model held a pose
then jumped) shows 0.0 runs.  python tools/r47/take_diffs.py take [take ...]"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TAKES = ROOT / "assets/wip/r47a/takes"


def diff(a: np.ndarray, b: np.ndarray) -> float:
    m = (a[..., 3] > 127) | (b[..., 3] > 127)
    return 100.0 * float(((np.abs(a.astype(int) - b.astype(int)).sum(-1) > 12) & m).sum()) / max(1, int(m.sum()))


def main(argv: list[str]) -> int:
    for t in argv[1:]:
        fs = sorted((TAKES / t).glob("f*.png"), key=lambda p: int(p.stem[1:]))
        ims = [np.array(Image.open(f).convert("RGBA")) for f in fs]
        print(t, " ".join("%.0f" % diff(ims[i], ims[i + 1]) for i in range(len(ims) - 1)), "| f0->last %.0f" % diff(ims[0], ims[-1]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
