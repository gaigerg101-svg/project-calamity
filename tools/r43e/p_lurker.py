#!/usr/bin/env python3
"""Run 43 E: the Sap Lurker re-animated: PixelLab's redraw on the rig's poses (tools/r43e/m_lurker.py, rigs/lurker.json), mirrored to face right, packed here.
python tools/r43e/p_lurker.py [--out <dir>]  -> assets/enemies/forest/sap_lurker/sap_lurker.png + .json (cell 80 x 96, anchor 40,84: the pool's lower edge) + proofs/r43/e/en_sap_lurker_x3.png
The tell takes the danger crimson (pool, bulb, drips) from tick 8; the strike adds the thorn column the hit rect covers (drawn spikes, tools/r42e/e_lurker_art.spikes); the open hang is amber, never crimson."""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pk  # noqa: E402
from pk import C  # noqa: E402
import e_lurker_art as L0  # noqa: E402

BOX = (4, 0, 84, 96)
CELL = (80, 96)
ANCHOR = (40, 84)
POOL_Y = 76  # the pool's top row in the cell
REST = 0.7
TAKE = {"idle": "lurker_idle_a", "tell": "lurker_tell_a", "strike": "lurker_strike_a", "open": "lurker_open_a", "hurt": "lurker_hurt_a", "death": "lurker_death_a"}


def get(k: str, idx: list[int] | None = None) -> list[np.ndarray]:
    fs = pk.crop(pk.take(TAKE[k]), BOX, mirror=True)
    return [fs[i] for i in idx] if idx is not None else fs


def dim(fs):
    return [C.dim(a, C.warm_mask(a), REST) for a in fs]


def build(out_dir: str | None = None) -> None:
    L0.POOL_Y, L0.CELL = POOL_Y, CELL
    idle = dim(get("idle"))
    tell = []
    for i, f in enumerate(get("tell")):
        tell.append(C.dim(f, C.warm_mask(f), REST) if i == 0 else C.to_red(f, C.warm_mask(f), 3 if i >= 4 else 2))  # the shaded crimson ramp (5a1e2e .. ffc890), not a flat fill
    strike = []
    for f, h in zip(get("strike"), [24, 62, 52, 26]):
        f = C.to_red(f, C.warm_mask(f), 3)
        strike.append(L0.spikes(f, h, [16, 28, 40, 52, 64]))
    open_c = dim(get("open", [2, 3]))
    hurt = dim(get("hurt", [0, 2, 3]))  # drawing 1 carries stray grey pixels at the bulb
    death = []
    for i, f in enumerate(dim(get("death", [0, 1, 2, 3, 4]))):
        death.append(C.fade(f, [0.0, 0.0, 0.15, 0.4, 0.75][i]) if i >= 2 else f)
    clips = [("idle", idle, {"fps": 6, "loop": True}), ("tell", tell, {"fps": 9, "loop": False}), ("strike", strike, {"fps": 15, "loop": False}),
             ("open", open_c, {"fps": 6, "loop": True}), ("hurt", hurt, {"fps": 12, "loop": False}), ("death", death, {"fps": 8, "loop": False})]
    C.pack("sap_lurker", out_dir or os.path.join(C.ROOT, "assets", "enemies", "forest", "sap_lurker"), CELL, ANCHOR, clips, "../../r43/e/en_sap_lurker_x3.png",
           about="Run 43 lane E: the Sap Lurker: rig-driven skeleton (tools/r43e/m_lurker.py -> PixelLab animate_with_skeleton_v3), packed by tools/r43e/p_lurker.py")


if __name__ == "__main__":
    build(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--out" else None)
