#!/usr/bin/env python3
"""Run 43 E: the Flare Kite re-animated: PixelLab's redraw on the rig's poses (tools/r43e/m_kite.py, rigs/kite.json), packed here.
python tools/r43e/p_kite.py [--out <dir>]   -> assets/enemies/wl_kite/wl_kite.png + .json (cell 64 x 66, anchor 34,25: the wing centre; the lantern's centre is 10, 22 from it) + proofs/r43/e/en_wl_kite_x3.png
The lantern glass goes crimson in the tell (with a crimson halo from drawing 3); a patched green sail, a rust ribbon and an amber lantern read by silhouette against the Wasteland's tan band."""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pk  # noqa: E402
from pk import C  # noqa: E402
from e_enemy_art import dilate  # noqa: E402

BOX = (6, 6, 70, 72)  # 64 x 66
CELL = (64, 66)
ANCHOR = (34, 25)
TAKE = {"idle": "kite_fly_b", "walk": "kite_fly_b", "tell": "kite_tell_a", "strike": "kite_strike_a", "hurt": "kite_hurt_a", "death": "kite_death_a"}


def lantern_mask(a: np.ndarray) -> np.ndarray:
    return C.warm_mask(a) & (a[..., 1] >= 100)


FLAME = [(-5, 1, 1), (-4, 1, 2), (-3, 3, 2), (-2, 3, 3), (-1, 5, 3), (0, 5, 3), (1, 3, 1)]  # (dy from the glass, width, heat 1 = crimson, 2 = hot, 3 = pale-hot core)


def lit(a: np.ndarray, level: int, halo: int) -> np.ndarray:
    """The wick flares: the glass goes crimson by its own light and a flame grows up out of the lantern, row by row with `halo` (1..4): crimson edges, a hot body, a pale-hot core.
    The brightest, reddest thing on the kite (danger crimson, never gold)."""
    m = lantern_mask(a)
    out = C.to_red(a, m, level)
    if not m.any() or halo <= 0:
        return out
    ys, xs = np.nonzero(m)
    cx, cy = int(round(xs.mean())), int(round(ys.mean()))
    rows = [r for r in FLAME if r[0] >= -(halo + 1)]
    for dy, w, heat in rows:
        y = cy + dy
        for dx in range(-(w // 2), w // 2 + 1):
            x = cx + dx
            if not (0 <= y < out.shape[0] and 0 <= x < out.shape[1]):
                continue
            edge = abs(dx) == w // 2 and w > 1
            col = C.RED_RAMP[1] if (edge or heat == 1) else (C.RED_RAMP[3] if heat == 3 and dx == 0 else C.RED_RAMP[2])
            out[y, x] = (*col, 255)
    return out


def build(out_dir: str | None = None) -> None:
    S = {k: pk.crop(pk.take(v), BOX) for k, v in TAKE.items() if os.path.isdir(os.path.join(pk.TAKES, v))}
    tell = [S["tell"][0], S["tell"][1]] + [lit(f, 2 if i < 3 else 3, i - 1) for i, f in enumerate(S["tell"][2:], start=2)]
    strike = [lit(f, 3, 4) for f in S["strike"]]
    strike = [strike[0], strike[1], strike[2], S["strike"][3]]  # the drop lets go of the glow in the last drawing
    death = list(S["death"])
    death = [C.fade(f, [0.0, 0.0, 0.0, 0.15, 0.4, 0.75][i]) if i >= 3 else f for i, f in enumerate(death)]
    clips = [("idle", list(S["idle"]), {"fps": 6, "loop": True}), ("walk", list(S["walk"]), {"fps": 10, "loop": True}), ("tell", tell, {"fps": 10, "loop": False}),
             ("strike", strike, {"fps": 30, "loop": False}), ("hurt", list(S["hurt"]), {"fps": 14, "loop": False}), ("death", death, {"fps": 8, "loop": False})]
    C.pack("wl_kite", out_dir or os.path.join(C.ROOT, "assets", "enemies", "wl_kite"), CELL, ANCHOR, clips, "../../r43/e/en_wl_kite_x3.png",
           about="Run 43 lane E: wl_kite (the Flare Kite): rig-driven skeleton (tools/r43e/m_kite.py -> PixelLab animate_with_skeleton_v3), packed by tools/r43e/p_kite.py")


if __name__ == "__main__":
    build(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--out" else None)
