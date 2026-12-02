"""Run 27 lane W, the home take C: the cottage in section (PixelLab create_image_pro: text, our own Run 26 Yard layers as the style image for
outline/detail/shading only, the hero's own frame as the scale reference; no mock-up), cropped 1:1 to 640x360 (its 641x360 content).

  python tools/r27/w_home_c.py

Repairs on the generated picture (each a GG_TASTE item):
  * the lamp's light was a flat orange disc with a dithered rim on the plaster (an orb, dotted light): the bay's plaster is rebuilt from its own
    luminance on the unlit plaster ramp, then lit by a smooth warm wash from the flame that the table top cuts (the wall under the board stays
    dark); the dark lines (cracks, outlines, stone joints) are kept as drawn;
  * the flame inside the chimney read as the digit "4" (a glyph in the world): redrawn as a 1 px teardrop;
  * a white zigzag in the left sky (a lightning scribble, no source): painted out with the sky's own colours.
"""
from __future__ import annotations

import json

import numpy as np
from PIL import Image

from w_kit import GEN, canvas, ember, fill, no_gold, rgb, save
from w_spaces import OUT, item, manifest

FLAME = (412, 262)  # the flame's centre (crop px)


def build() -> None:
    im = Image.open(GEN / "home_pro_c.png").convert("RGB").crop((24, 12, 664, 372))
    src = np.asarray(im).astype(np.float32)
    a = src.copy()
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    lum = 0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2]
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    warmish = (r > g + 18) & (r > b + 18)
    # 1. the lamp's bay: plaster rebuilt, then a smooth wash
    bay = (xx >= 384) & (xx <= 462) & (yy >= 184) & (yy <= 276)
    bay |= (xx >= 318) & (xx < 384) & (yy >= 184) & (yy <= 216)  # above the cupboard
    lamp = (xx >= 405) & (xx <= 419) & (yy >= 243) & (yy <= 276)
    lines = lum < 52
    glass_px = lamp & (lum > 150)
    wall = bay & ~lines & warmish & ~glass_px
    ramp = [rgb("2e2636"), rgb("3a3042"), rgb("4a3c50")]
    from scipy.ndimage import median_filter
    sl = median_filter(lum, size=3)  # the generator's dither checker gone: one tone per patch, the cracks kept as lines
    q = np.clip(((sl - 52) / 80.0 * 3).astype(int), 0, 2)
    base = np.stack([ramp[k] for k in range(3)])[q]
    fx, fy = FLAME
    d = np.hypot((xx - fx) * 0.8, (yy - fy) * 1.6)  # wide and low: the light lies along the wall at the table's height, not round the lamp
    f = np.clip(1.0 - d / 110.0, 0, 1) ** 1.2
    f[(yy > 276)] = 0.0  # under the board: the table's shadow
    litcol = rgb("8a5242")  # warm plaster in lamplight (amber-brown, not pink)
    warm = rgb("ff7a3a") / 255.0
    lit = base * (1 - 0.85 * f[..., None]) + litcol[None, None, :] * (0.85 * f)[..., None]
    a[wall] = lit[wall]
    # the stones in the bay (brick patch) keep their drawing, lit by the same wash
    stones_px = bay & ~lamp & ~lines & ~warmish
    a[stones_px] = a[stones_px] + (a[stones_px] * 0.5 + 20.0) * warm[None, :] * (0.6 * f[stones_px])[:, None]
    # 1b. the lamp lights what is round it (the judges: the table top, the floor, the shelves): a warm add on every drawn pixel that sees the
    # flame within ~90 px (outlines kept dark), stepped in 3 flat levels by distance; the space under the board in its shadow
    near = (xx >= 300) & (xx <= 486) & (yy >= 196) & (yy <= 324) & ~lamp & ~wall & ~lines
    under = (xx >= 396) & (xx <= 456) & (yy >= 281) & (yy <= 318)
    near &= ~under
    dn = np.hypot((xx - fx) * 0.9, (yy - fy) * 1.1)
    lev = np.clip(1.0 - dn / 92.0, 0, 1)
    lev = np.ceil(lev * 3) / 3.0
    add = rgb("ff8a4a") / 255.0
    a[near] = a[near] + (a[near] * 0.55 + 18.0) * add[None, :] * (0.75 * lev[near])[:, None]
    # the table's top edge and the floor's front edge in front of the lamp catch it most (the faces turned up to it)
    top_edge = (yy >= 273) & (yy <= 276) & (xx >= 394) & (xx <= 458) & ~lamp & ~lines
    a[top_edge] = a[top_edge] * 0.6 + rgb("b06a44") * 0.4
    floor_edge = (yy >= 318) & (yy <= 322) & (xx >= 340) & (xx <= 486) & ~lines
    k = np.clip(1.0 - np.abs(xx - fx) / 80.0, 0, 1)
    a[floor_edge] = a[floor_edge] * (1 - 0.35 * k[floor_edge, None]) + rgb("a05a3a") * (0.35 * k[floor_edge, None])
    # 1c. the two holes in the thatch (sky through the roof boards read as boxes): filled from the same boards a little along
    for (rx0, rx1, ry0, ry1, sh) in ((214, 248, 62, 86, 28), (422, 440, 79, 96, -22)):
        reg = (xx >= rx0) & (xx < rx1) & (yy >= ry0) & (yy < ry1)
        hole = reg & (a[..., 2] > a[..., 0] + 10)
        hy, hx = np.nonzero(hole)
        a[hy, hx] = src[hy, hx + sh]
    # 1d. the generator's checker dither on the plaster beside the cupboard (a screen-door patch): one tone per 3x3
    from scipy.ndimage import median_filter as _mf
    patch = (xx >= 380) & (xx <= 400) & (yy >= 270) & (yy <= 312) & ~lines
    for ch in range(3):
        mfc = _mf(a[..., ch], size=3)
        a[patch, ch] = mfc[patch]
    # 2. the flame: a 1 px teardrop in the chimney, the rest of the chimney's glass a warm horn tone
    glass = lamp & (lum > 150)
    a[glass] = rgb("a8583a")
    for oy, col in ((-2, "ff9a5c"), (-1, "ffb27a"), (0, "fff0d8"), (1, "ffd2a8")):
        a[fy + oy, fx] = rgb(col)
    # 3. the sky scribble: the left sky's pale zigzag
    sky = (xx < 70) & (yy >= 60) & (yy <= 110) & (lum > 120)
    a[sky] = rgb("2a2440")
    c = np.concatenate([a, np.full((H, W, 1), 255, np.float32)], axis=2)
    no_gold(c)
    e = canvas(W, H)
    e[glass, :3] = rgb("a8583a")
    e[glass, 3] = 255
    for oy, col in ((-2, "ff9a5c"), (-1, "ffb27a"), (0, "fff0d8"), (1, "ffd2a8")):
        fill(e, fx, fy + oy, fx + 1, fy + oy + 1, rgb(col))
    ember(e)
    sp = OUT / "home"
    save(c, sp / "play.png")
    save(e, sp / "play_emit.png")
    items = [item("cot_1", "pro:cot", "furniture", [58, 280, 116, 40]), item("hearth_1", "pro:hearth", "furniture", [196, 186, 82, 134]),
             item("ladder_1", "pro:ladder", "structure", [278, 160, 34, 160], cls="structure"),
             item("cupboard_1", "pro:cupboard", "furniture", [322, 217, 62, 103]), item("table_1", "pro:table", "furniture", [394, 274, 64, 46]),
             item("lamp_1", "pro:lamp", "lamp", [405, 243, 14, 33]), item("barrel_1", "pro:barrel", "furniture", [482, 278, 38, 42]),
             item("door_1", "pro:door", "door", [548, 222, 48, 98]), item("window_1", "pro:window", "window", [96, 210, 66, 50])]
    m = manifest("home", 640, items, False, made="tools/r27/w_home_c.py (Run 27 lane W, take C)")
    m["lamp"] = {"at": [fx, fy], "note": "take C: the generator's orange disc rebuilt as a smooth wash on the plaster, cut by the table top"}
    (sp / "props.json").write_text(json.dumps(m, indent=1))
    print("home take C")


if __name__ == "__main__":
    build()
