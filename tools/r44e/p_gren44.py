#!/usr/bin/env python3
"""Run 44 E (leftover clip): the Grenadier's sheet (wl_grenadier_r43, same id: no F2 row) with the IDLE redone: take gren_idle44_a (animate_with_skeleton_v3 on tools/r44e/m_idle44.py's
directed breath, bigger variant: the chest settles 3 px, the flask hand bobs 14 deg a beat behind it, the head looks off and back). Run 43's written idle barely moved.
Every other clip is Run 43's take, packed as tools/r43e/p_soldiers.py does (the spit's crimson flask, the death's fade).
python tools/r44e/p_gren44.py [--out <dir>]"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "r43e"))
import pk  # noqa: E402
from pk import C  # noqa: E402
from p_soldiers import flask_red, pick  # noqa: E402

BOX, CELL, ANCHOR = (10, 28, 72, 78), (62, 50), (31, 47)


def main(out_dir=None):
    g = lambda t, idx=None: pick(t, BOX, idx)
    spit = g("gren_spit_b")
    spit = [flask_red(f, [2, 2, 3, 3][i]) if i < 4 else f for i, f in enumerate(spit)]
    death = g("gren_death_w")
    death = [C.fade(f, [0.0, 0.0, 0.0, 0.0, 0.15, 0.45, 0.8][i]) if i >= 4 else f for i, f in enumerate(death)]
    clips = [("idle", g("gren_idle44_a"), {"fps": 6, "loop": True}), ("walk", g("gren_walk_a"), {"fps": 9, "loop": True}), ("spit", spit, {"fps": 12, "loop": False}),
             ("hurt", g("gren_hurt_w"), {"fps": 12, "loop": False}), ("death", death, {"fps": 10, "loop": False})]
    eid = "wl_grenadier_r43"
    C.pack(eid, out_dir or os.path.join(C.ROOT, "assets", "enemies", eid), CELL, ANCHOR, clips, "../../r44/e/en_%s_r44_x3.png" % eid,
           about="Run 43 lane E: wl_grenadier_r43: a PixelLab drawing, clips by animate_with_skeleton_v3 (tools/r43e/p_soldiers.py); Run 44 E: the idle redone (tools/r44e/m_idle44.py, p_gren44.py). Behind F2 BOSSES > R43 DRAWN SOLDIERS")


if __name__ == "__main__":
    main(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--out" else None)
