"""Run 48 lane A: score every frame of Run 47's lying takes (assets/wip/r47a/takes/ly_*) as an in-between, after build_lying's own cleanup.

  python tools/r48a/lying_takes.py

For each take k (pins k -> k+1 of desire_lying.png) and each model frame: share of pixels changed vs the left pin and vs the right pin
(build_lying's measure: silhouette or colour), and the local boil (tools/r47/boil_local.local_change) against both. A good in-between sits
near half of the pins' own step on each side and never above the step itself.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
sys.path.insert(0, str(ROOT / "tools/r48a"))
import build_lying as BL  # noqa: E402
import clean_desire as CD  # noqa: E402
import boil_local as BO  # noqa: E402
from lying_mid import share  # noqa: E402

CELL = 160


def cleaned(path: Path, ramp, outline, k: int, pins) -> np.ndarray:
    im = np.array(Image.open(path).convert("RGBA"))
    a = CD.snap_frame(im, ramp)
    a = CD.specks_and_holes(a)
    a, _ = CD.drop_debris(a, 12)
    a = CD.outline_pass(a, outline)
    return BL.align(a, np.maximum(pins[k], pins[k + 1]))


def main() -> int:
    sheet = np.array(Image.open(BL.SRC).convert("RGBA"))
    pins = [sheet[:, k * CELL:(k + 1) * CELL].copy() for k in range(6)]
    ramp = CD.ramp_from(pins[:4], 3)
    outline = CD.outline_colour(ramp)
    for k, t in enumerate(BL.TAKES):
        fs = sorted((CD.TAKES / t).glob("f*.png"), key=lambda p: int(p.stem[1:]))
        print(f"take {t}: pins {k}->{k + 1} step {share(pins[k], pins[k + 1]):.3f} boil {BO.local_change(pins[k], pins[k + 1]):.3f}")
        for f in fs:
            a = cleaned(f, ramp, outline, k, pins)
            print(f"   {f.stem}: vs left {share(pins[k], a):.3f} vs right {share(a, pins[k + 1]):.3f}  boil left {BO.local_change(pins[k], a):.3f} right {BO.local_change(a, pins[k + 1]):.3f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
