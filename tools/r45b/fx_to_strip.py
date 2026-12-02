"""Run 45 lane B: a pixelfx effect's sprite sheet -> a game strip (whole pixels: alpha 0 or 255, snapped to art/palette.json, never rotated or scaled in Godot).

python tools/r45b/fx_to_strip.py lance <records_dir_of_the_effect> <out_png> [--frames 0,2,4,...] [--angles -75,-60,...,75]
python tools/r45b/fx_to_strip.py wave  <records_dir_of_the_effect> <out_png>

  lance: each chosen frame is put on a 160x160 cell with the lance's POINT (the effect's origin) on the cell's middle, its soft pixels dithered to 0/255 (4x4 Bayer on the cell), then baked at every
         angle (the same RotSprite-style sampler as tools/r45b/bake_rot.py, about the point). Layout: one row per frame, one cell per angle: 11 angles x N frames.
  wave:  every frame of the effect, the origin at (pivot x, pivot y) of its cell, dithered and snapped; one row.
A <out>.json sidecar says cell, frames, angles and the pivot (what the game reads).
"""
from __future__ import annotations

import json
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

BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def frames_of(d: Path):
    js = next(d.glob("*.json"))
    meta = json.loads(js.read_text())
    sheet = Image.open(js.with_suffix(".png")).convert("RGBA")
    fr = meta["frames"]
    items = list(fr.values()) if isinstance(fr, dict) else fr
    out = []
    for f in items:
        r = f["frame"]
        out.append(sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"])))
    return out, meta["meta"]["pixelfx"]


def to_binary(im: Image.Image, ox: int = 0, oy: int = 0) -> np.ndarray:
    """Soft pixels -> ordered dither: the colour is un-premultiplied (a translucent pixel keeps its own colour), the alpha thresholded against the Bayer matrix on a FIXED grid."""
    a = np.array(im).astype(np.float64)
    al = a[..., 3] / 255.0
    rgb = np.where(al[..., None] > 0.02, a[..., :3] / np.maximum(al[..., None], 0.02), 0.0)
    rgb = np.clip(rgb, 0, 255)
    h, w = al.shape
    thr = np.tile(BAYER, (h // 4 + 2, w // 4 + 2))[(oy % 4):(oy % 4) + h, (ox % 4):(ox % 4) + w]
    keep = al > thr
    out = np.zeros((h, w, 4), np.uint8)
    out[keep, :3] = rgb[keep].astype(np.uint8)
    out[keep, 3] = 255
    return out


def rotate_about_centre(rgba: np.ndarray, deg: float) -> np.ndarray:
    h, w = rgba.shape[:2]
    big = pack(rgba)
    for _ in range(3):
        big = scale2x(big)
    out = np.zeros((h, w, 4), np.uint8)
    a = math.radians(deg)
    c, s = math.cos(-a), math.sin(-a)
    yy, xx = np.mgrid[0:h, 0:w]
    dx = xx + 0.5 - w / 2.0
    dy = yy + 0.5 - h / 2.0
    sx = dx * c - dy * s + w / 2.0
    sy = dx * s + dy * c + h / 2.0
    bx = np.floor(sx * 8.0).astype(int)
    by = np.floor(sy * 8.0).astype(int)
    ok = (bx >= 0) & (by >= 0) & (bx < w * 8) & (by < h * 8)
    vals = np.zeros((h, w), dtype=np.uint32)
    vals[ok] = big[by[ok], bx[ok]]
    px = unpack(vals)
    m = px[..., 3] > 127
    out[m] = px[m]
    out[m, 3] = 255
    return out


def main(a: list[str]) -> None:
    kind, d, out = a[0], Path(a[1]), Path(a[2])
    opt = {a[i]: a[i + 1] for i in range(3, len(a) - 1) if a[i].startswith("--")}
    frames, px = frames_of(d)
    ox, oy = px["pivot"]
    meta: dict = {"source": str(d.name), "fps": px.get("fps", 30)}
    if kind == "lance":
        idx = [int(v) for v in opt["--frames"].split(",")] if "--frames" in opt else list(range(0, len(frames), 2))
        angles = [float(v) for v in opt["--angles"].split(",")] if "--angles" in opt else [float(v) for v in range(-75, 76, 15)]
        CELL = 160
        strip = Image.new("RGBA", (CELL * len(angles), CELL * len(idx)), (0, 0, 0, 0))
        for r_i, fi in enumerate(idx):
            im = frames[fi]
            canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
            canvas.alpha_composite(im, (CELL // 2 - ox, CELL // 2 - oy))
            base = to_binary(canvas)
            for c_i, deg in enumerate(angles):
                cell = rotate_about_centre(base, deg)
                cell = ship(Image.fromarray(cell))[0]
                strip.alpha_composite(Image.fromarray(cell), (c_i * CELL, r_i * CELL))
        meta.update({"cell": [CELL, CELL], "frames": len(idx), "angles": angles, "pivot": [CELL // 2, CELL // 2], "layout": "row per frame, one cell per angle"})
    else:
        w, h = frames[0].size
        strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
        for i, im in enumerate(frames):
            cell = ship(Image.fromarray(to_binary(im, i * w, 0)))[0]
            strip.alpha_composite(Image.fromarray(cell), (i * w, 0))
        meta.update({"cell": [w, h], "frames": len(frames), "pivot": [ox, oy], "layout": "one row"})
    out.parent.mkdir(parents=True, exist_ok=True)
    strip.save(out)
    out.with_suffix(".json").write_text(json.dumps(meta))
    print(out, strip.size, meta["frames"], "frames")


if __name__ == "__main__":
    main(sys.argv[1:])
