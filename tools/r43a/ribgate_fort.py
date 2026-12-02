"""Run 43 lane A: the Rib Gate's Fortress, smaller and hazier, with the sky rebuilt behind it.
The Snow join's `sky_cool.png` (768 x 372, the Wasteland's dusk the night snow dissolves into) had the Fortress painted in at full size on its mesa with a smoke plume, so at the Rib Gate it stood too near and too large.
  1. the region x 340-670, y 0-260 is REBUILT: PixelLab inpaint (330 x 260, the mask = the mesa, the fortress and the plume, kept: seed 6401) returned an empty hazy horizon, flat plain and the same light beams;
     snapped to the sky's own 9-colour ramp;
  2. a NEW small Fortress (create_image_pro 128x96, style = the old Fortress crop, our own art; kept: ribfort1_0) stands on the horizon, one palette step hazier (each colour -> the next lighter ramp step, the darkest never darker
     than #383345);
  The original is kept in art/wip/r43a/ribgate/orig_sky_cool.png (.gdignore'd). The dissolve (SnowLook) works on the one picture, so the Fortress dissolves with its sky.
  python tools/r43a/ribgate_fort.py"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIP = ROOT / "art" / "wip" / "r43a" / "ribgate"
RAMP = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in ("#1d1b29", "#292636", "#383345", "#4b4357", "#5f5465", "#75646f", "#8d7578", "#a58983", "#bd9d8a")], dtype=np.int32)


def snap(a: np.ndarray) -> np.ndarray:
    d = ((a[..., None, :].astype(np.int32) - RAMP[None, None]) ** 2).sum(axis=3)
    return RAMP[d.argmin(axis=2)].astype(np.uint8)


def main() -> int:
    sky = np.array(Image.open(WIP / "orig_sky_cool.png").convert("RGB"))
    inp = snap(np.array(Image.open(WIP / "inpaint_a.png").convert("RGB")))
    ii = ((inp[..., None, :].astype(np.int32) - RAMP[None, None]) ** 2).sum(axis=3).argmin(axis=2)
    ii = np.where(ii >= 7, ii - 1, ii)  # the rebuilt horizon's glow one step quieter (a pale patch read as a rectangle in the first try)
    inp = RAMP[ii].astype(np.uint8)
    # only the MASK is taken from the inpaint (x 380-640, y 0-250 of the picture), its left, right and lower edges feathered over 14 px with a 4x4 Bayer dissolve (no rectangle edge)
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    for y in range(0, 260):
        for x in range(340, 670):
            if not (380 <= x < 640 and y < 250):
                continue
            wl = min(1.0, (x - 380) / 14.0)
            wr = min(1.0, (639 - x) / 14.0)
            wb = min(1.0, (249 - y) / 14.0)
            wgt = min(wl, wr, wb)
            if wgt > bay[y % 4, x % 4] or wgt >= 1.0:
                sky[y, x] = inp[y, x - 340]
    fort = np.array(Image.open(WIP / "fort_a.png").convert("RGBA"))
    al = fort[..., 3] > 127
    ys, xs = np.where(al)
    fort = fort[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    al = fort[..., 3] > 127
    idx = ((fort[..., :3].astype(np.int32)[..., None, :] - RAMP[None, None]) ** 2).sum(axis=3).argmin(axis=2)
    hazed = np.clip(idx + 1, 2, 8)  # one step hazier, never darker than #383345
    h, w = al.shape
    cx, base = 548, 206
    x0, y0 = cx - w // 2, base - h
    for i in range(h):
        for j in range(w):
            if al[i, j]:
                sky[y0 + i, x0 + j] = RAMP[hazed[i, j]]
    Image.fromarray(sky).save(ROOT / "art" / "arenas" / "snow" / "join" / "sky_cool.png", optimize=True)
    print("rib gate fortress: sprite %dx%d at x %d y %d" % (w, h, x0, y0))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
