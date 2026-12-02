"""Run 52 R: the far-legs pose, step 1: a GUIDE for the PixelLab inpaint. The leap drawing (Run 46 pounce f16) + the near legs' own pixels rotated a few
degrees and shifted lower / outward, darkened, painted BEHIND it, so the model refines a real leg shape (a first try with an empty mask drew two dark blobs).
  python tools/r52r/far/make_guide.py [fore_rot fore_dx fore_dy hind_rot hind_dx hind_dy]  -> src_guide.png, mask_guide.png (in this folder)"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r50r"))
import bake  # noqa: E402
import rig50  # noqa: E402


def main() -> None:
    a = [float(v) for v in sys.argv[1:7]] if len(sys.argv) >= 7 else [10, 6, 6, -10, -5, 7]
    rg = bake.Rig(ROOT / "tools/r50r/rig_leap50")
    src = np.array(Image.open(HERE / "src_leap16.png").convert("RGBA"))
    pose_f = {"nf_up": {"rot": a[0], "dx": a[1], "dy": a[2]}}
    pose_h = {"nh_up": {"rot": a[3], "dx": a[4], "dy": a[5]}}
    gf = rg.render(pose_f, canvas=(256, 176), only=["nf_up", "nf_lo"])
    gh = rg.render(pose_h, canvas=(256, 176), only=["nh_up", "nh_lo"])
    guide = np.zeros_like(src)
    for g in (gf, gh):
        m = g[..., 3] > 0
        for y, x in zip(*np.where(m)):
            guide[y, x, :3] = rig50.darken(tuple(int(v) for v in g[y, x, :3]), 5)
            guide[y, x, 3] = 255
    solid = src[..., 3] > 0
    gmask = (guide[..., 3] > 0) & ~solid
    out = src.copy()
    out[gmask] = guide[gmask]
    reg = ndimage.binary_dilation(gmask, iterations=3) & ~solid
    Image.fromarray(out).save(HERE / "src_guide.png")
    Image.fromarray(np.where(reg[..., None], 255, 0).astype(np.uint8).repeat(3, axis=2), "RGB").save(HERE / "mask_guide.png")
    print("guide px", int(gmask.sum()), "mask px", int(reg.sum()))
    sp = Path(sys.argv[7]) if len(sys.argv) > 7 else None
    if sp:
        bg = Image.new("RGBA", (256, 176), (60, 64, 80, 255))
        bg.alpha_composite(Image.fromarray(out))
        bg.resize((768, 528), Image.NEAREST).save(sp)


if __name__ == "__main__":
    main()
