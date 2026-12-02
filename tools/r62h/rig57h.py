"""Run 62 lane H: the Iron Procession's STAND rebaked on its own rig (tools/r57d/rig57.py, unchanged: this file only swaps the stand's entry in
its POSES table, then runs rig57's own main). The lead's ask (GG live 16:44, the trailer's card shot at ~0:36): the stand had 4 cells but 2
distinct drawings (dy 0, 0, 1, 1: each pose shown 20 ticks). Now 8 distinct drawings x 5 ticks (the same 40-tick loop): the hull breathes 0-2 px
(the knees take it by the rig's IK, the feet planted) and rocks +-0.6 deg about its centre, so the roof, the stack and the turret's anchor ride a
slow swell. Every other pose is rig57's own (the export of main reproduced byte-identically before this change, 19:20).
python tools/r62h/rig57h.py --out=proofs/r62/h/rig57 [--export]"""
from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r57d"))
import rig57  # noqa: E402

DY = [0.0, 0.0, 1.0, 2.0, 2.0, 2.0, 1.0, 0.0]


def stand62(m: "rig57.Machine") -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i in range(8):
        rot = 0.6 * math.sin(2.0 * math.pi * (i + 1) / 8.0)
        out.append(m.frame({k: (f0, 0.0) for k in m.legs}, rot=rot, dy=DY[i]))
    return out


rig57.POSES["stand"] = (stand62, [5] * 8, 0, 0, [], None)

if __name__ == "__main__":
    rig57.main()
