#!/usr/bin/env python3
"""Run 43 E: the Wasteland's soldiers drawn as their own: the Trooper (khaki greatcoat, brass gas-mask, bayonet), the Grenadier (canvas apron, bandolier of glass flasks), the Mule (iron tack, Ichor-amber cracks on its back plates).
PixelLab create_image_pro drawings (candidates proofs/r43/e/cands/{troop,gren,mule}_*), every clip redrawn by animate_with_skeleton_v3 on the rig's skeleton (tools/r43e/m_hum.py, m_mule.py; the humanoids' written motion for most clips).
python tools/r43e/p_soldiers.py <trooper|grenadier|mule> [--out <dir>]  -> assets/enemies/wl_<kind>_r43/wl_<kind>_r43.png + .json, same clip names as the Run 42 sheets (F2 BOSSES > R43 DRAWN SOLDIERS reads them).
Tells stay crimson and the brightest thing: the Trooper's bayonet goes crimson-hot through coil / rise_coil, the Grenadier's lit flask goes crimson through the wind-up, the Mule's seams go crimson through the rear."""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pk  # noqa: E402
from pk import C  # noqa: E402
from p_tort import hot  # noqa: E402


def steel_blade(a: np.ndarray) -> np.ndarray:
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    steel = (a[..., 3] > 0) & ((np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)) < 30) & (C.lum(a) > 120)
    ys, xs = np.nonzero(steel)
    if len(xs) == 0:
        return steel
    keep = xs >= xs.max() - 13  # the blade is the steel at the rifle's far end
    m = np.zeros_like(steel)
    m[ys[keep], xs[keep]] = True
    return m


def blade_red(a: np.ndarray, level: int) -> np.ndarray:
    m = steel_blade(a)
    out = a.copy()
    if not m.any():
        return out
    ys, xs = np.nonzero(m)
    for y, x in zip(ys, xs):
        out[y, x, :3] = C.RED_RAMP[3] if (level >= 3 and x >= xs.max() - 3) else (C.RED_RAMP[2] if level >= 2 else C.RED_RAMP[1])
    for y, x in zip(ys, xs):  # a 1 px crimson ring along the blade (the glow's source is the blade itself)
        for dy, dx in ((1, 0), (-1, 0)):
            yy = y + dy
            if 0 <= yy < out.shape[0] and out[yy, x, 3] == 0:
                out[yy, x] = (*C.RED_RAMP[1], 255)
    return out


def flask_red(a: np.ndarray, level: int) -> np.ndarray:
    """The crimson goes on the lit flask and its fuse only: saturated amber (red minus blue > 140), never the skin (the lead: the first pass painted his face)."""
    r, b = a[..., 0].astype(int), a[..., 2].astype(int)
    m = C.warm_mask(a) & (a[..., 1] >= 100) & ((r - b) > 140)
    return C.to_red(a, m, level)


def pick(take: str, box, idx=None, mirror=False):
    fs = pk.crop(pk.take(take), box, mirror=mirror)
    return [fs[i] for i in idx] if idx is not None else fs


def trooper(out_dir=None):
    BOX, CELL, ANCHOR = (8, 4, 96, 78), (88, 74), (42, 70)
    g = lambda t, idx=None: pick(t, BOX, idx)
    coil = [blade_red(f, [1, 2, 2, 3, 3][i]) if i >= 1 else f for i, f in enumerate(g("troop_coil_w"))]
    rise_coil = [blade_red(f, [2, 2, 3, 3][i]) if i >= 1 else f for i, f in enumerate(g("troop_risecoil_w", [1, 2, 3, 4]))]
    lunge = [blade_red(f, 3) for f in g("troop_lunge_w", [3, 4, 5, 6, 7, 8])]
    death = g("troop_death_w", [0, 1, 2, 3, 4, 5, 6, 7])
    death = [C.fade(f, [0.0, 0.0, 0.0, 0.0, 0.0, 0.12, 0.4, 0.75][i]) if i >= 5 else f for i, f in enumerate(death)]
    clips = [("idle", g("troop_idle_b"), {"fps": 8, "loop": True}), ("walk", g("troop_walk_a"), {"fps": 9, "loop": True}), ("hurt", g("troop_hurt_w"), {"fps": 14, "loop": False}),
             ("death", death, {"fps": 12, "loop": False}), ("lunge", lunge, {"fps": 10, "loop": False}), ("coil", coil, {"fps": 8, "loop": False}),
             ("rise_coil", rise_coil, {"fps": 6, "loop": False}), ("rise", g("troop_rise_w"), {"fps": 10, "loop": True})]
    pack("wl_trooper_r43", out_dir, CELL, ANCHOR, clips)


def grenadier(out_dir=None):
    BOX, CELL, ANCHOR = (10, 28, 72, 78), (62, 50), (31, 47)
    g = lambda t, idx=None: pick(t, BOX, idx)
    spit = g("gren_spit_b")  # take b: the arm cocks with the flask in sight (0-3), the throw, and he stands back up with the flask lit again (6-8)
    spit = [flask_red(f, [2, 2, 3, 3][i]) if i < 4 else f for i, f in enumerate(spit)]
    death = g("gren_death_w")
    death = [C.fade(f, [0.0, 0.0, 0.0, 0.0, 0.15, 0.45, 0.8][i]) if i >= 4 else f for i, f in enumerate(death)]
    clips = [("idle", g("gren_idle_b"), {"fps": 6, "loop": True}), ("walk", g("gren_walk_a"), {"fps": 9, "loop": True}), ("spit", spit, {"fps": 12, "loop": False}),
             ("hurt", g("gren_hurt_w"), {"fps": 12, "loop": False}), ("death", death, {"fps": 10, "loop": False})]
    pack("wl_grenadier_r43", out_dir, CELL, ANCHOR, clips)


def mule(out_dir=None):
    BOX, CELL, ANCHOR = (6, 18, 92, 100), (86, 82), (44, 80)
    g = lambda t, idx=None: pick(t, BOX, idx)
    REST = 0.85  # the Mule's seams are its look (the old Ox read heavy at 1x): only a step below full, crimson (the rear) is still hotter
    dim = lambda fs: [C.dim(a, C.warm_mask(a), REST) for a in fs]
    rear = []
    for i, f in enumerate(g("mule_rear_a")):
        rear.append(C.dim(f, C.warm_mask(f), REST) if i == 0 else hot(f, 3 if i in (4, 5) else 2))
    clips = [("idle", dim(g("mule_idle_w")), {"fps": 8, "loop": True}), ("walk", dim(g("mule_walk_a")), {"fps": 8, "loop": True}), ("rear", rear, {"fps": 8, "loop": False}),
             ("hurt", dim(g("mule_hurt_w")), {"fps": 12, "loop": False})]
    pack("wl_mule_r43", out_dir, CELL, ANCHOR, clips)


def pack(eid, out_dir, cell, anchor, clips):
    C.pack(eid, out_dir or os.path.join(C.ROOT, "assets", "enemies", eid), cell, anchor, clips, "../../r43/e/en_%s_x3.png" % eid,
           about="Run 43 lane E: %s: a PixelLab drawing, clips by animate_with_skeleton_v3 (tools/r43e/p_soldiers.py). Behind F2 BOSSES > R43 DRAWN SOLDIERS" % eid)


if __name__ == "__main__":
    who = sys.argv[1]
    out = sys.argv[3] if len(sys.argv) > 3 and sys.argv[2] == "--out" else None
    {"trooper": trooper, "grenadier": grenadier, "mule": mule}[who](out)
