"""Run 45 lane B: bake rotations of ONE drawing (the animation method's "baked arc": never rotate in Godot) with the rig's RotSprite-style sampler: EPX x2 three times (8x), inverse-map every
target pixel centre, snap to art/palette.json. Writes ONE strip, one cell per angle.

python tools/r45b/bake_rot.py <still.png> <out.png> --angles -75,-60,...,75 --cell 256x192 [--ground-y 0]
  Angles turn clockwise on screen (y down); 0 = the drawing as it is. The drawing's bounding box is centred in the cell (the anchor is the cell centre).
Used for: Rimefang's leap (the pounce and the wall leap: 11 angles, -75..75, the old bake's bins) and the curled ball (8 spin frames, 45 deg apart).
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
from rig_bake import pack, scale2x, unpack  # noqa: E402


def rotate(rgba: np.ndarray, deg: float, cell: tuple[int, int]) -> np.ndarray:
    ys, xs = np.where(rgba[..., 3] > 0)
    box = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = box.shape[:2]
    big = pack(box)
    for _ in range(3):
        big = scale2x(big)
    cw, ch = cell
    out = np.zeros((ch, cw, 4), np.uint8)
    a = math.radians(deg)
    c, s = math.cos(-a), math.sin(-a)
    yy, xx = np.mgrid[0:ch, 0:cw]
    # target pixel centre, relative to the cell centre, rotated back into the source (in source px)
    dx = xx + 0.5 - cw / 2.0
    dy = yy + 0.5 - ch / 2.0
    sx = dx * c - dy * s + w / 2.0
    sy = dx * s + dy * c + h / 2.0
    bx = np.floor(sx * 8.0).astype(int)
    by = np.floor(sy * 8.0).astype(int)
    ok = (bx >= 0) & (by >= 0) & (bx < w * 8) & (by < h * 8)
    vals = np.zeros((ch, cw), dtype=np.uint32)
    vals[ok] = big[by[ok], bx[ok]]
    px = unpack(vals)
    m = px[..., 3] > 127
    out[m] = px[m]
    out[m, 3] = 255
    return out


def main(a: list[str]) -> None:
    src, dst = Path(a[0]), Path(a[1])
    opt = {a[i]: a[i + 1] for i in range(2, len(a) - 1) if a[i].startswith("--")}
    angles = [float(v) for v in opt["--angles"].split(",")]
    cw, ch = (int(v) for v in opt.get("--cell", "256x192").split("x"))
    rgba = np.array(Image.open(src).convert("RGBA"))
    strip = Image.new("RGBA", (cw * len(angles), ch), (0, 0, 0, 0))
    for i, deg in enumerate(angles):
        cell = rotate(rgba, deg, (cw, ch))
        strip.alpha_composite(Image.fromarray(ship(Image.fromarray(cell))[0]), (i * cw, 0))
    dst.parent.mkdir(parents=True, exist_ok=True)
    strip.save(dst)
    print(dst, len(angles), "angles", (cw, ch))


if __name__ == "__main__":
    main(sys.argv[1:])
