#!/usr/bin/env python3
"""Run 44 E (leftover clip): the Mule's sheet (wl_mule_r43, same id: no F2 row) with the REAR redone: take mule_rear44_a (animate_with_skeleton_v3 on tools/r44e/m_mule44.py's directed
poses: the forequarters climb ~18 px (Run 43: ~8), the head ~28 px). Its drawing 4 (the peak) came back speckled in both takes and is dropped: 8 drawings in the OxCarrier layout,
the tell = 0 the dip, 1-2 the climb, 3 the peak, 4 the drop (the release, the last tell drawing); the slam's 8 active ticks = 5 the impact, 6 the weight settling, 7 the rebound.
The cell grows 6 px upward (the rear's ears rise above Run 43's box); the anchor moves with it, so his feet stand where they did. idle / walk / hurt are Run 43's takes unchanged.
python tools/r44e/p_mule44.py [--out <dir>]"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "r43e"))
import pk  # noqa: E402
from pk import C  # noqa: E402
from p_tort import hot  # noqa: E402

BOX, CELL, ANCHOR = (6, 12, 92, 100), (86, 88), (44, 86)
REST = 0.85


def main(out_dir=None):
    g = lambda t, idx=None: [f for i, f in enumerate(pk.crop(pk.take(t), BOX)) if idx is None or i in idx]
    dim = lambda fs: [C.dim(a, C.warm_mask(a), REST) for a in fs]
    take = pk.crop(pk.take("mule_rear44_a"), BOX)
    order = [0, 1, 2, 3, 5, 6, 7, 8]
    rear = []
    for i, k in enumerate(order):
        f = take[k]
        rear.append(C.dim(f, C.warm_mask(f), REST) if i == 0 else hot(f, 3 if i in (3, 4) else 2))
    clips = [("idle", dim(g("mule_idle_w")), {"fps": 8, "loop": True}), ("walk", dim(g("mule_walk_a")), {"fps": 8, "loop": True}), ("rear", rear, {"fps": 8, "loop": False}),
             ("hurt", dim(g("mule_hurt_w")), {"fps": 12, "loop": False})]
    eid = "wl_mule_r43"
    C.pack(eid, out_dir or os.path.join(C.ROOT, "assets", "enemies", eid), CELL, ANCHOR, clips, "../../r44/e/en_%s_r44_x3.png" % eid,
           about="Run 43 lane E: wl_mule_r43: a PixelLab drawing, clips by animate_with_skeleton_v3 (tools/r43e/p_soldiers.py); Run 44 E: the rear redone (tools/r44e/m_mule44.py, p_mule44.py). Behind F2 BOSSES > R43 DRAWN SOLDIERS")


if __name__ == "__main__":
    main(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--out" else None)
