"""Run 52 R: the leap drawing's rig with REAL far legs (tools/r52r/rig_leap52/). Run 50's rig (tools/r50r/rig_leap50) paints the far legs as the near legs' own pixels
shifted 7 px and darkened (a pair that reads as one leg doubled). Here the far legs are their OWN drawing: ONE PixelLab inpaint (inpaint_image_pro_flash, 256x176,
seed 52002, tools/r52r/far/gen2.png) that refined a GUIDE (tools/r52r/far/make_guide.py: the near legs' pixels turned a few degrees, lower / outward, darkened,
behind the drawing) into dark far-side legs with their own paws. Only pixels under the guide's footprint (outside the near legs) were redrawn; the rest of the
drawing is Run 46's pounce frame 16, untouched.

  far layer L = the generated pixels (snapped to the leap drawing's own colours)  +  the guide's pixels where a near leg hides them (they lie beneath the near
  leg at rest and show only when a far leg swings away)
  owner of each pixel = the guide's part (upper / lower leg; the nearest guide pixel for new ones); joint pads of 3 px copied between the two parts of a leg.
  pivots = the near pivots carried through the guide's own pose (rot, dx, dy about the near upper's pivot), so a part at rest sits exactly on its pixels; then the whole far
  leg (pixels + pivots) moves by one whole-pixel vector so its shoulder / hip is where Run 50's copy had it (the gallop's tuned reach to the floor).

  python tools/r52r/rig52.py [gen.png]  -> tools/r52r/rig_leap52/*.png + rig.json
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r50r"))
import bake  # noqa: E402
import rig50  # noqa: E402
import tracks50  # noqa: E402

FAR = HERE / "far"
OUT = HERE / "rig_leap52"
SRC = ROOT / "tools/r50r/rig_leap50"
# the guide's pose (make_guide.py defaults: rot, dx, dy for the fore, then the hind)
# The guide drew the far legs 6-7 px LOWER than the near ones so they would show; in the flight drawings that left the far paws up to 6 px under the near paws (mean 3.9 px over the
# flight clip). The person bot reads the drawing's lowest row (precision_bot._drawn_tip_distance) and R51 FIXES places the dive head's box on it, so a lower silhouette changed fights
# (ON 61 % vs OFF 46 % on 60 paired seeds, the split test: only the redrawn sheets). EXTRA_UP lifts every far leg (pixels + pivots, one whole-pixel vector, the gallop's IK is unchanged)
# so the far paws end at the near paws' level.
EXTRA_UP = 4
GUIDE = {"nf_up": (10.0, 6.0, 6.0), "nh_up": (-10.0, -5.0, 7.0)}
LEGS = {"ff": ("nf_up", "nf_lo", "ff_up", "ff_lo", "chest", -4, -3), "fh": ("nh_up", "nh_lo", "fh_up", "fh_lo", "hips", -5, -4)}


def main() -> None:
    gen_name = sys.argv[1] if len(sys.argv) > 1 else "gen2.png"
    rg = bake.Rig(SRC)
    src = np.array(Image.open(FAR / "src_leap16.png").convert("RGBA"))
    gen = np.array(Image.open(FAR / gen_name).convert("RGBA"))
    solid = src[..., 3] > 0
    pal = np.unique(src[solid][:, :3], axis=0).astype(np.int32)
    H, W = solid.shape
    meta = json.loads((SRC / "rig.json").read_text(encoding="utf-8"))
    by = {m["name"]: m for m in meta["parts"]}
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()
    for p in meta["parts"]:
        if p["name"] not in ("ff_up", "ff_lo", "fh_up", "fh_lo"):
            shutil.copy(SRC / f"{p['name']}.png", OUT / f"{p['name']}.png")
    new_meta = [m for m in meta["parts"] if m["name"] not in ("ff_up", "ff_lo", "fh_up", "fh_lo")]
    for far, (nu, nl, fu, fl, parent, zu, zl) in LEGS.items():
        rot, dx, dy = GUIDE[nu]
        pose = {nu: {"rot": rot, "dx": dx, "dy": dy}}
        g, own = rg.render(pose, canvas=(W, H), only=[nu, nl], owner=True)
        gm = g[..., 3] > 0
        gown = np.where(own == rg.ix[nl], 1, 0)  # 1 = lower part, 0 = upper
        # the generated pixels near this leg (under the guide's footprint: the mask was its 3 px dilation) and the guide pixels a near leg hides
        reg = ndimage.binary_dilation(gm, iterations=3) & ~solid
        gl = (gen[..., 3] > 0) & reg
        hidden = gm & solid
        L = np.zeros((H, W, 4), np.uint8)
        L[gl] = gen[gl]
        for y, x in zip(*np.where(hidden & ~gl)):
            L[y, x, :3] = rig50.darken(tuple(int(v) for v in g[y, x, :3]), 5)
            L[y, x, 3] = 255
        has = L[..., 3] > 0
        # snap to the drawing's own colours
        idx = np.where(has)
        rgb = L[idx][:, :3].astype(np.int32)
        d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
        L[idx[0], idx[1], :3] = pal[d.argmin(1)].astype(np.uint8)
        # owner: the side of the joint's bisector plane (through the elbow / hock, normal = the sum of the two bones' directions, the guide's own pose), so each
        # leg splits across its bend and not along the near leg's polygons (they overlap at the joint and gave the lower part a lump of thigh)
        S0, E0, P0 = tracks50._rest(tracks50.rig50(), nu, nl)
        Sg, Eg, Pg = (np.array(rg.point(nu, tuple(S0), pose)), np.array(rg.point(nl, tuple(E0), pose)), np.array(rg.point(nl, tuple(P0), pose)))
        u1, u2 = (Eg - Sg) / np.linalg.norm(Eg - Sg), (Pg - Eg) / np.linalg.norm(Pg - Eg)
        nrm = (u1 + u2) / np.linalg.norm(u1 + u2)
        yy, xx = np.mgrid[0:H, 0:W]
        side = (xx + 0.5 - Eg[0]) * nrm[0] + (yy + 0.5 - Eg[1]) * nrm[1]
        lo = has & (side >= 0)
        up = has & (side < 0)
        # islands: each part keeps its biggest island; a smaller island goes to whichever part's biggest island is nearer (a piece of thigh the split put on the
        # lower side is the upper part's, not a floating bit of the lower one); islands under 6 px are dropped
        def biggest(m: np.ndarray) -> np.ndarray:
            lab, nl_ = ndimage.label(m, structure=np.ones((3, 3)))
            if nl_ == 0:
                return m
            sizes = ndimage.sum(m, lab, range(1, nl_ + 1))
            return lab == (1 + int(np.argmax(sizes)))

        main_lo, main_up = biggest(lo), biggest(up)
        d_lo, d_up = ndimage.distance_transform_edt(~main_lo), ndimage.distance_transform_edt(~main_up)
        rest = (lo | up) & ~main_lo & ~main_up
        lab, nl_ = ndimage.label(rest, structure=np.ones((3, 3)))
        lo, up = main_lo.copy(), main_up.copy()
        for k in range(1, nl_ + 1):
            isl = lab == k
            if int(isl.sum()) < 6:
                continue
            if d_lo[isl].min() <= d_up[isl].min():
                lo |= isl
            else:
                up |= isl
        # the far shoulder / hip stays where Run 50's copy had it (the body's own attachment: the leg's reach to the floor is the gallop's tuned geometry): the whole
        # far leg's REST layout (pixels + pivots) moves by the same whole-pixel vector, which changes nothing about how the leg bends
        old_up = by[fu]["pivot"]
        pu0 = rg.point(nu, tuple(by[nu]["pivot"]), pose)
        tx, ty = int(round(old_up[0] - pu0[0])), int(round(old_up[1] - pu0[1])) - EXTRA_UP  # (the whole far leg EXTRA_UP px higher: see EXTRA_UP)
        for nm, m, other in ((fu, up, lo), (fl, lo, up)):
            lay = np.zeros((H, W, 4), np.uint8)
            lay[m] = L[m]
            pad = ndimage.binary_dilation(m, iterations=3) & other
            lay[pad] = L[pad]
            moved = np.zeros_like(lay)
            ys, xs = np.where(lay[..., 3] > 0)
            ok = (ys + ty >= 0) & (ys + ty < H) & (xs + tx >= 0) & (xs + tx < W)
            moved[ys[ok] + ty, xs[ok] + tx] = lay[ys[ok], xs[ok]]
            Image.fromarray(moved).save(OUT / f"{nm}.png")
        pu = rg.point(nu, tuple(by[nu]["pivot"]), pose)
        pl = rg.point(nl, tuple(by[nl]["pivot"]), pose)
        new_meta.append({"name": fu, "z": zu, "pivot": [round(pu[0]) + tx, round(pu[1]) + ty], "parent": parent, "joint": None, "bone": None})
        new_meta.append({"name": fl, "z": zl, "pivot": [round(pl[0]) + tx, round(pl[1]) + ty], "parent": fu, "joint": None, "bone": None})
        print(far, "pixels", int(has.sum()), "generated", int(gl.sum()), "hidden fill", int((hidden & ~gl).sum()), "upper", int(up.sum()), "lower", int(lo.sum()),
              "pivots", new_meta[-2]["pivot"], new_meta[-1]["pivot"])
    plate = [m for m in new_meta if m["name"] in ("chest", "hips")]
    new_meta = [m for m in new_meta if m["name"] not in ("chest", "hips")] + plate
    meta["parts"] = new_meta
    meta["far_source"] = f"tools/r52r/far/{gen_name} (PixelLab inpaint_image_pro_flash over tools/r52r/far/src_guide.png, mask_guide.png)"
    (OUT / "rig.json").write_text(json.dumps(meta, indent=1), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
