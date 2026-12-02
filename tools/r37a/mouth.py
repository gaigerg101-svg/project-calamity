"""Run 37 lane A: the Hollow Mountain's MOUTH, drawn in code (the lead 01:40: "a dark irregular opening in the rock, snow on its lip, icicles, the warm Ichor glow deep inside as its only light; no rings,
no box edge"). The PixelLab tunnel pictures came back as a vortex of rings in a rectangle, so this draws it: a wavering oval opening with a flattened, drift-filled floor, a rock halo whose
outer edge dissolves by a Bayer stipple into whatever mountain stands behind it (no rectangle), a snow lip along the upper rim, icicle fangs of different lengths, a black interior and one small
Ichor pool deep inside (3 flat tones, dithered edges, dim) that lights the inner walls by stipple. Palette only: belltower blues, leather_dark/mid, ichor_1.
  python tools/r37a/mouth.py   -> art/wip/r37a/mouth_drawn.png
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from snowkit import ROOT, hx  # noqa: E402

BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0


def c(h: str) -> np.ndarray:
    return hx(h).astype(np.uint8)


def make(w: int = 320, h: int = 240, seed: int = 7) -> Image.Image:
    rng = np.random.default_rng(seed)
    cx, cy, rx, ry = w * 0.5, h * 0.55, 96.0, 62.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ang = np.arctan2((yy - cy) / ry, (xx - cx) / rx)
    prof = 0.16 * np.sin(3 * ang + 1.0) + 0.11 * np.sin(5 * ang + 2.3) + 0.06 * np.sin(9 * ang + 0.4) + 0.04 * np.sin(17 * ang)
    rr = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2) / (1.0 + prof)
    floor_y = cy + 0.46 * ry + 2.0 * np.sin(xx / 9.0) + 1.5 * np.sin(xx / 4.3)
    inside = (rr < 1.0) & (yy < floor_y)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    # the rock halo: from the rim out ~26 px (in rr units), darker rock with strata, its outer edge stippled away
    halo_w = 26.0 / rx
    halo = (rr >= 1.0) & (rr < 1.0 + halo_w * 1.6) & ~inside
    k = np.clip(1.0 - (rr - 1.0) / (halo_w * 1.6), 0.0, 1.0)  # 1 at the rim -> 0 at the outer edge
    stip = BAY[yy.astype(int) % 4, xx.astype(int) % 4] < np.clip(k * 1.6, 0.0, 1.0)
    rock_a, rock_b, rock_c = c("1a2142"), c("222b54"), c("2c3764")
    strata = ((yy + 6.0 * np.sin(xx / 17.0)) // 7).astype(int) % 3
    out[halo & stip, :3] = np.where(strata[halo & stip][:, None] == 0, rock_a, np.where(strata[halo & stip][:, None] == 1, rock_b, rock_c))
    out[halo & stip, 3] = 255
    # the floor: a snow drift filling the bottom of the opening and spilling out over the halo's bottom
    mound = (((xx - cx) / (rx * 1.12)) ** 2 + ((yy - (floor_y + 4.0)) / 36.0) ** 2) < 1.0
    drift = (yy >= floor_y) & mound
    out[drift, :3] = c("5e6a90")
    out[drift, 3] = 255
    top = drift & ~np.roll(drift, 1, axis=0)
    out[top, :3] = c("8f8aa0")
    # the interior: black-blue, deeper toward the middle
    out[inside, :3] = c("0d1024")
    out[inside, 3] = 255
    deep = inside & (rr < 0.62)
    out[deep & (BAY[yy.astype(int) % 4, xx.astype(int) % 4] < 0.5), :3] = c("0d1024")
    # the Ichor pool deep inside: a flat ellipse on the cave floor, 3 tones, Bayer-edged, dim; its glow stipples the inner walls a little
    px, py = cx + 14.0, floor_y - 8.0
    pe = np.sqrt(((xx - px) / 30.0) ** 2 + ((yy - py) / 7.0) ** 2)
    for lim, col in ((1.0, "3b221f"), (0.72, "6b4230"), (0.38, "8a4410")):
        m = inside & (pe < lim + 0.18 * (BAY[yy.astype(int) % 4, xx.astype(int) % 4] - 0.5)) & (yy > py - 5)
        out[m, :3] = c(col)
    wall_glow = inside & (pe >= 1.0) & (pe < 2.6) & (BAY[yy.astype(int) % 4, xx.astype(int) % 4] < (2.6 - pe) / 2.6 * 0.5)
    out[wall_glow, :3] = c("3b221f")
    # the snow lip along the upper rim (3-6 px, wobbling) and a cap of snow on the halo's top
    ys = np.arange(h)[:, None]
    rim_band = (rr < 1.0) & (rr > 0.90) & (yy < cy + 6.0) & (yy < floor_y)
    out[rim_band, :3] = c("767f9e")
    out[(rr < 1.0) & (rr > 0.965) & (yy < cy), :3] = c("8f8aa0")
    cap = (rr >= 1.0) & (rr < 1.05 + 0.05 * np.sin(xx / 5.0)) & (yy < cy - 4.0) & ~inside
    out[cap, :3] = c("8f8aa0")
    out[cap, 3] = 255
    # icicle fangs hanging from the upper rim into the opening
    xs = np.arange(int(cx - rx), int(cx + rx))
    x = int(cx - rx) + 6
    while x < cx + rx - 6:
        col = x
        ys_in = np.nonzero(inside[:, col])[0]
        if ys_in.size:
            y0 = int(ys_in.min())
            ln = int(rng.integers(5, 24))
            for j in range(ln):
                yy_ = y0 + j
                if yy_ < floor_y[0, col] - 4:
                    wid = 1 if j > ln * 0.45 else 2
                    for dx in range(wid):
                        out[yy_, min(w - 1, col + dx), :3] = c("8f8aa0" if j < 3 else ("767f9e" if j < ln * 0.6 else "5e6a90"))
                        out[yy_, min(w - 1, col + dx), 3] = 255
        x += int(rng.integers(6, 13))
    return Image.fromarray(out)


if __name__ == "__main__":
    im = make()
    im.save(ROOT / "art" / "wip" / "r37a" / "mouth_drawn.png")
    bg = Image.new("RGBA", im.size, (40, 48, 90, 255))
    bg.alpha_composite(im)
    bg.resize((im.width * 2, im.height * 2), Image.NEAREST).convert("RGB").save(ROOT / "art" / "wip" / "r37a" / "v_mouth.png")
    print("mouth ok", im.size)
