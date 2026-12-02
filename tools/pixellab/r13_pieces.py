#!/usr/bin/env python3
"""r13_pieces: Desire's broken halo shards and wing pieces as separate sprites, every angle baked offline (never rotated in Godot). Run 13 lane B.

    python -I tools/pixellab/r13_pieces.py        then an import

Writes assets/approved/bosses/desire/pieces.png (one row per piece, one column per angle, cell CELL x CELL, pivot at the cell's centre) and pieces.json:
{cell, angles, step_deg, pieces: {name: row}}. Column k = the piece turned k * step_deg clockwise. Candidates: assets/wip/desire_r13/keys/{wing_cand,halo_cand} (create_image_pro, ivory and wine only).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sword_layer import rotsprite  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
K = ROOT / "assets" / "wip" / "desire_r13" / "keys"
OUT = ROOT / "assets" / "approved" / "bosses" / "desire"
ANGLES = 16
STEP = 360.0 / ANGLES
CELL = 96
PIECES = {"halo_a": "halo_cand/f06.png", "halo_b": "halo_cand/f21.png", "halo_c": "halo_cand/f36.png",
          "wing_a": "wing_cand/f04.png", "wing_b": "wing_cand/f08.png", "wing_c": "wing_cand/f13.png"}


def prep(path: Path) -> np.ndarray:
    """The candidate, hard alpha, largest blob only, centred on a CELL x CELL canvas."""
    a = np.array(Image.open(path).convert("RGBA"))
    solid = a[..., 3] >= 128
    lbl, n = ndimage.label(solid, structure=np.ones((3, 3)))
    if n > 1:
        keep = 1 + int(np.argmax(ndimage.sum(solid, lbl, range(1, n + 1))))
        solid = lbl == keep
    a[..., 3] = np.where(solid, 255, 0)
    a[~solid] = 0
    ys, xs = np.nonzero(solid)
    crop = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    c = np.zeros((CELL, CELL, 4), np.uint8)
    y0, x0 = (CELL - crop.shape[0]) // 2, (CELL - crop.shape[1]) // 2
    c[y0:y0 + crop.shape[0], x0:x0 + crop.shape[1]] = crop
    return c


def main() -> int:
    sheet = np.zeros((CELL * len(PIECES), CELL * ANGLES, 4), np.uint8)
    rows: dict[str, int] = {}
    for r, (name, rel) in enumerate(PIECES.items()):
        base = prep(K / rel)
        rows[name] = r
        for k in range(ANGLES):
            cell = base if k == 0 else rotsprite(base, k * STEP, (CELL // 2, CELL // 2))
            sheet[r * CELL:(r + 1) * CELL, k * CELL:(k + 1) * CELL] = cell
    sheet[sheet[..., 3] < 128] = 0
    sheet[sheet[..., 3] >= 128, 3] = 255
    Image.fromarray(sheet, "RGBA").save(OUT / "pieces.png")
    frames = [{"name": f"{n}_{k:02d}", "frame": {"x": k * CELL, "y": r * CELL, "w": CELL, "h": CELL}} for n, r in rows.items() for k in range(ANGLES)]  # tools/pixel_lint.py reads the frame list
    (OUT / "pieces.json").write_text(json.dumps({"cell": CELL, "angles": ANGLES, "step_deg": STEP, "pivot": [CELL // 2, CELL // 2], "pieces": rows, "frames": frames, "exempt": "pixel-ok: baked rotations of loose pieces (halo shards, wing pieces), not a body strip: no feet, so the feet-baseline check does not apply; alpha is 0/255 and every angle is pre-rotated offline",
                                                 "about": "Run 13 lane B: tools/pixellab/r13_pieces.py. Column k = the piece turned k * step_deg clockwise; no runtime rotation."}, indent=1), encoding="utf-8")
    print("pieces:", sheet.shape, list(rows))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
