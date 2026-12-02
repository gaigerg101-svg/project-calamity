"""Run 45 lane B (the lead: "held drawings"): the wall cling was ONE drawing (the coil's last, turned -85 deg) held 40-48 ticks on the wall. This makes it TWO: the coil's third and
fourth drawings (the weight shifting on the haunches) turned the same way, the second one placed so its wall-side feet edge and its middle sit where the first's do (the code's CLING_FEET_X / CLING_MID_Y stay true).

python tools/r45b/make_cling_pair.py     -> assets/bosses/rimefang_r45/cling.png (2 drawings of 160 x 224), then tools/r45b/recolour_clip.py cling
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r45b"))
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools" / "rig"))
from bake_rot import rotate  # noqa: E402

DIR = ROOT / "assets/bosses/rimefang_r45"
CELL = (160, 224)


def bounds(a: np.ndarray) -> tuple[int, int, int, int]:
    ys, xs = np.where(a[..., 3] > 0)
    return int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())


def shift(a: np.ndarray, dx: int, dy: int) -> np.ndarray:
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    ys, xs = np.where(a[..., 3] > 0)
    for y, x in zip(ys, xs):
        ny, nx = y + dy, x + dx
        if 0 <= ny < h and 0 <= nx < w:
            out[ny, nx] = a[y, x]
    return out


def main() -> None:
    coil = np.array(Image.open(DIR / "coil.png").convert("RGBA"))
    first = rotate(coil[:, 3 * 224:4 * 224], -85.0, CELL)  # = the shipped cling (verified pixel for pixel)
    second = rotate(coil[:, 2 * 224:3 * 224], -85.0, CELL)
    x0, x1, y0, y1 = bounds(first)
    sx0, sx1, sy0, sy1 = bounds(second)
    # the feet are on the side the old drawing's feet edge is on: the wall side (the larger x here); match that edge and the vertical middle
    feet_first = x1 if (x1 - 80) > (80 - x0) else x0
    feet_second = sx1 if feet_first == x1 else sx0
    second = shift(second, feet_first - feet_second, ((y0 + y1) // 2) - ((sy0 + sy1) // 2))
    strip = Image.new("RGBA", (CELL[0] * 2, CELL[1]), (0, 0, 0, 0))
    strip.alpha_composite(Image.fromarray(first), (0, 0))
    strip.alpha_composite(Image.fromarray(second), (CELL[0], 0))
    strip.save(DIR / "cling.png")
    print("cling.png", strip.size, "feet edge", feet_first, "shift", feet_first - feet_second)


if __name__ == "__main__":
    main()
