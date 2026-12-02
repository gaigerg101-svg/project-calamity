"""Run 45 lane B: the Rot Serpent's three DEATH faces, from GG's face (the kept drawing), 26 angles each.

  row 0 BEATEN  the plea / the spared exit: the shut jaw (the `closed` row) with the eye and the wounds dimmed to dying coals: mouth shut, no grin, no bright eye
  row 1 SLACK   the first collapse: the `hurt` row (eye shut, jaw loose) with the wounds nearly out
  row 2 DEAD    the last collapse: the `hurt` row with every glow gone to ash and bark (no light left in it)
The face is not redrawn: only its glow pixels (hot orange / cream) are re-coloured, then everything is snapped to art/palette.json (0 % off-palette, alpha 0/255).

  python tools/r45b/serpent_death_heads.py   ->  assets/bosses/r36_serpent/heads_death.png (26 cols x 3 rows of 192 px cells)
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools" / "rig"))
from anim_compare import ship  # noqa: E402

CELL = 192
COLS = 26
SRC = ROOT / "assets/bosses/r36_serpent/heads.png"
OUT = ROOT / "assets/bosses/r36_serpent/heads_death.png"


def glow_mask(a: np.ndarray) -> np.ndarray:
    r, g, b, al = (a[..., i].astype(int) for i in range(4))
    return (al > 0) & (r > 108) & (r - b > 52)  # hot orange, cream teeth and the rust tongue; the bark's own violet greys are not caught


def recolour(cell: np.ndarray, mode: str) -> np.ndarray:
    out = cell.copy()
    m = glow_mask(cell)
    r = cell[..., 0].astype(float)
    g = cell[..., 1].astype(float)
    b = cell[..., 2].astype(float)
    lum = (r + g + b) / 3.0
    if mode == "beaten":  # dying coals: a dark red-brown ember, a quarter of the light
        out[m, 0] = np.clip(r[m] * 0.50, 0, 255)
        out[m, 1] = np.clip(g[m] * 0.28, 0, 255)
        out[m, 2] = np.clip(b[m] * 0.25, 0, 255)
    elif mode == "slack":  # almost out
        out[m, 0] = np.clip(r[m] * 0.34, 0, 255)
        out[m, 1] = np.clip(g[m] * 0.22, 0, 255)
        out[m, 2] = np.clip(b[m] * 0.22, 0, 255)
    else:  # dead: ash, the bark's own grey-violet
        v = np.clip(lum[m] * 0.36, 30, 90)
        out[m, 0] = v * 1.05
        out[m, 1] = v * 0.92
        out[m, 2] = v * 1.0
    return out


NECK_CUT = 12.0  # px along the head axis from the cell centre: everything behind it is the neck disc (the head drawing carries a round, vertically grained cross-section of the neck)


def cut_neck(cell: np.ndarray, col: int) -> np.ndarray:
    """Remove the neck disc (lead, 22 Nov: it read as a banded, clipped box when the head rears): every pixel behind a line across the head axis. The bead behind the head covers the join."""
    k = col % 13
    left = col >= 13
    ang = math.radians(k * 15 - 90)
    d = np.array([math.cos(ang) * (-1.0 if left else 1.0), math.sin(ang)])
    ys, xs = np.mgrid[0:CELL, 0:CELL]
    proj = (xs - 96.0) * d[0] + (ys - 96.0) * d[1]
    # the first bead (48 px, 10 px behind the pivot along the axis) is drawn under the head: cut the head where the bead is, so the join is the bead's own curve, not a straight edge
    cx, cy = 96.0 - 10.0 * d[0], 96.0 - 10.0 * d[1]
    in_bead = (xs - cx) ** 2 + (ys - cy) ** 2 < 24.5 ** 2
    out = cell.copy()
    out[(proj < -6.0) | (in_bead & (proj < NECK_CUT + 14.0)), 3] = 0
    return out


def main() -> None:
    src = np.array(Image.open(SRC).convert("RGBA"))
    sheet = np.zeros((CELL * 4, CELL * COLS, 4), np.uint8)
    plan = [("beaten", 0), ("slack", 2), ("dead", 2), ("hurt", 2)]  # (mode, source row); row 3 = the hurt face unchanged (the recoil), its neck disc cut like the others
    for row, (mode, srow) in enumerate(plan):
        for c in range(COLS):
            cell = src[srow * CELL:(srow + 1) * CELL, c * CELL:(c + 1) * CELL]
            sheet[row * CELL:(row + 1) * CELL, c * CELL:(c + 1) * CELL] = cut_neck(recolour(cell, mode) if mode != "hurt" else cell, c)
    img, stats = ship(Image.fromarray(sheet))[0], ship(Image.fromarray(sheet))[1]
    Image.fromarray(img).save(OUT)
    print(OUT, "off-palette before snap %.2f%%" % (100 * stats["off_palette"]), "semi-alpha %.2f%%" % (100 * stats["semi_alpha"]), "colours", stats["colours"])


if __name__ == "__main__":
    main()
