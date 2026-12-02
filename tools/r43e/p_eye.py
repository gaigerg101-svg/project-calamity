#!/usr/bin/env python3
"""Run 43 E: the Warden's Eye in motion (item 4). PixelLab redraws of the Run 42 housing (animate_with_skeleton_v3 on the 23-joint rig estimated from eye_idle.png / eye_tell.png, tools/r43e/m_eye.py):
idle (6 drawings: the cage creaks; the iris slit NARROWS and WIDENS by rows, code on the drawn ring), tell (8 drawings: the cage ribs peel open like claws and the lens floods crimson, take tell_w), hot (6: the overheat,
shuddering, the seams one step hotter; the steam is code in warden_eye.gd). Cell 128 x 96 = the padded canvas centred on the housing (the old 96 x 64 poses sit at (16,16)), so the Sprite2D (centered) lines up exactly.
python tools/r43e/p_eye.py [--out <dir>]  -> assets/bosses/wasteland/eye_r43.png + .json + proofs/r43/e/en_eye_r43_x3.png"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pk  # noqa: E402
from pk import C  # noqa: E402

BOX = (0, 0, 128, 96)
CELL = (128, 96)
ANCHOR = (64, 48)
LENS = (41, 38, 54)


def iris_mask(a: np.ndarray) -> np.ndarray:
    reg = np.zeros(a.shape[:2], bool)
    reg[34:54, 58:70] = True
    sat = a[..., 0].astype(int) - a[..., 2].astype(int)
    return reg & (a[..., 3] > 0) & (sat > 40)


def pulse(a: np.ndarray, d: int, gain: float) -> np.ndarray:
    """The slit's height changes by d rows each end (d < 0 narrows, d > 0 widens), its glow by `gain`: whole pixels, the lens colour fills what the ring leaves."""
    out = a.copy()
    m = iris_mask(a)
    ys, xs = np.nonzero(m)
    if len(ys) == 0:
        return out
    y0, y1 = int(ys.min()), int(ys.max())
    if d < 0:
        for y in list(range(y0, y0 - d)) + list(range(y1 + d + 1, y1 + 1)):
            for x in range(a.shape[1]):
                if m[y, x]:
                    out[y, x] = (*LENS, 255)
    elif d > 0:
        for k in range(1, d + 1):
            for x in range(a.shape[1]):
                if m[y0, x]:
                    out[y0 - k, x] = a[y0, x]
                if m[y1, x]:
                    out[y1 + k, x] = a[y1, x]
    m2 = iris_mask(out)
    out[m2, :3] = np.clip(np.round(out[m2, :3].astype(float) * gain), 0, 255).astype(np.uint8)
    return out


def build(out_dir: str | None = None) -> None:
    g = lambda t: pk.crop(pk.take(t), BOX)
    idle_src = g("eye_idle_w")
    DS = [(-3, 0.82), (-2, 0.9), (0, 1.0), (1, 1.12), (0, 1.0), (-2, 0.9)]
    idle = [pulse(f, *DS[i]) for i, f in enumerate(idle_src)]
    tell = g("eye_tell_w")
    hot_src = g("eye_hot_w")
    hot = []
    for i, f in enumerate(hot_src):
        f = pk.shift(f, [0, 1, 0, -1, 0, 1][i], 0)  # the shudder
        f = pulse(f, [1, 0, 2, 0, 1, 0][i], 1.25)
        hot.append(f)
    clips = [("idle", idle, {"fps": 6, "loop": True}), ("tell", tell, {"fps": 15, "loop": False}), ("hot", hot, {"fps": 10, "loop": True})]
    C.pack("eye_r43", out_dir or os.path.join(C.ROOT, "assets", "bosses", "wasteland"), CELL, ANCHOR, clips, "../../r43/e/en_eye_r43_x3.png",
           about="Run 43 lane E: the Warden's Eye in motion: PixelLab skeleton redraws (tools/r43e/m_eye.py), packed by tools/r43e/p_eye.py. Behind F2 BOSSES > R43 EYE MOTION")


if __name__ == "__main__":
    build(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--out" else None)
