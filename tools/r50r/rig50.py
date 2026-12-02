"""Run 50 R: the LEAP drawing's gallop rig (tools/r50r/rig_leap50/). The approved leap drawing (Run 46 pounce frame 16, the full flat stretch: the
gallop's extended suspension) cut into jointed legs on its own pivots (tools/r49r/cut.py, tools/r50r/parts_leap50.json):

  near fore = nf_up (shoulder -> elbow) + nf_lo (forearm + paw); near hind = nh_up (thigh) + nh_lo (hock + paw); head, jaw, crest, chest, hips, t1, t5.
  far fore / far hind = ff_up + ff_lo / fh_up + fh_lo: the near leg's OWN pixels shifted to the far shoulder / hip and darkened down the drawing's own
  blue ramp (4 steps; the warm cracks to the dark warm pair), painted BEHIND the body. The drawing's far legs are mostly hidden under the jaw and the
  belly (118 and 96 visible px) and cannot swing on their own: the copies keep the same leg shape at every angle. Rejected: cutting the drawn far legs
  (the far fore lies under the jaw; a swing would tear the jaw), a PixelLab inpaint of a far leg (a new drawing of a limb = boil at the cut).
  The body behind the near thigh and the near shoulder is filled by cloning the drawing's own flank / chest fur from beside it (cut.apply_fills
  "offset" fills, 0 generations), outline redrawn.

  python tools/r50r/rig50.py        -> tools/r50r/rig_leap50/*.png + rig.json, scratch overlay
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
import cut  # noqa: E402

OUT = HERE / "rig_leap50"
BLUE = [(11, 9, 18), (13, 16, 36), (19, 24, 51), (26, 33, 66), (34, 43, 84), (44, 55, 100), (57, 69, 114), (74, 87, 127), (94, 106, 144),
        (118, 127, 158), (154, 140, 184), (181, 180, 208), (208, 200, 255)]
WARM_DARK = [(59, 34, 31), (90, 30, 46)]
FAR = {  # synthetic far legs: (near part, shift dx, dy, pivot of the far part = near pivot + shift, parent, z)
    "ff_up": ("nf_up", 7, -1, "chest", -4),
    "ff_lo": ("nf_lo", 7, -1, "ff_up", -3),
    "fh_up": ("nh_up", 8, -1, "hips", -5),
    "fh_lo": ("nh_lo", 8, -1, "fh_up", -4),
}
FILLS = {"fills": [
    {"name": "flank_under_thigh", "into": "hips", "poly": [[54, 73], [90, 73], [90, 95], [82, 97], [64, 92], [54, 86]], "offset": [-40, 0], "inpaint": False},
    {"name": "chest_under_shoulder", "into": "chest", "poly": [[160, 97], [200, 97], [202, 107], [160, 107]], "offset": [30, 0], "inpaint": False},
]}


def darken(rgb: tuple[int, int, int], steps: int = 4) -> tuple[int, int, int]:
    if rgb in BLUE:
        return BLUE[max(1, BLUE.index(rgb) - steps)] if BLUE.index(rgb) > 0 else BLUE[0]
    s = sum(rgb)
    if s < 160:
        return BLUE[1]
    return WARM_DARK[0] if s < 400 else WARM_DARK[1]


def build() -> dict:
    spec = json.loads((HERE / "parts_leap50.json").read_text(encoding="utf-8"))
    layers, owner, meta = cut.cut(spec, FILLS)
    OUT.mkdir(parents=True, exist_ok=True)
    by = {m["name"]: m for m in meta}
    # the drawn far-leg remnants (under the jaw / the belly) are dropped: the synthetic legs replace them; specks of the far paw that the jaw / head
    # polygons claimed (islands under 8 px, cut off from the head) would float beside the jaw once it turns: dropped too
    from scipy import ndimage
    for nm in list(layers):
        lab, n = ndimage.label(layers[nm][..., 3] > 0)
        for k in range(1, n + 1):
            if int((lab == k).sum()) < 6:
                layers[nm][lab == k] = 0
    for nm in ("ff_lo", "fh_lo"):
        layers.pop(nm, None)
    meta = [m for m in meta if m["name"] not in ("ff_lo", "fh_lo")]
    for far, (near, dx, dy, parent, z) in FAR.items():
        src = layers[near]
        H, W = src.shape[:2]
        lay = np.zeros_like(src)
        ys, xs = np.where(src[..., 3] > 0)
        ty, tx = ys + dy, xs + dx
        ok = (ty >= 0) & (ty < H) & (tx >= 0) & (tx < W)
        for y0, x0, y1, x1 in zip(ys[ok], xs[ok], ty[ok], tx[ok]):
            c = tuple(int(v) for v in src[y0, x0, :3])
            lay[y1, x1, :3] = darken(c)
            lay[y1, x1, 3] = 255
        layers[far] = lay
        pv = by[near]["pivot"]
        meta.append({"name": far, "z": z, "pivot": [pv[0] + dx, pv[1] + dy], "parent": parent, "joint": None, "bone": None})
    # the plate stays last (bake order is by z, list order only breaks ties)
    plate = [m for m in meta if m["name"] in ("chest", "hips")]
    meta = [m for m in meta if m["name"] not in ("chest", "hips")] + plate
    for m in meta:
        Image.fromarray(layers[m["name"]]).save(OUT / f"{m['name']}.png")
    (OUT / "rig.json").write_text(json.dumps({"cell": spec["cell"], "source": spec["source"], "frame": spec["frame"], "parts": meta}, indent=1), encoding="utf-8")
    for old in OUT.glob("*.png"):
        if old.stem not in [m["name"] for m in meta]:
            old.unlink()
    return {"parts": [m["name"] for m in meta]}


if __name__ == "__main__":
    print(build())
