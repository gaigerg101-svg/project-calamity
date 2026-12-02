#!/usr/bin/env python3
"""Run 22 lane A (item 5, GG_WANTS B3/F3: "the Seraph Wings and Ember Greaves off gold"): boots-dye candidates on his real drawings, offline, with the wings that the game
really draws (data/anim/hero_pl/gear/seraph_wings_pale.json: dusk violet since Run 13; Run 21's strip took the OLD gold seraph_wings.png, which is why the critic saw amber wings).

  python tools/r22/a_gear_compose.py out.png ramp1 ramp2 ...      one row per boots ramp (umbra = Run 21), the same six drawings in each
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r21"))
import e_gear_compose as G  # noqa: E402

PALE = json.loads((G.DATA / "gear" / "seraph_wings_pale.json").read_text(encoding="utf-8"))
G.WING = PALE
G.WPNG = np.array(Image.open(str(ROOT / PALE["png"].replace("res://", ""))).convert("RGBA"))

SPECS = [("idle", 0, 6, True, 0), ("run", 0, 6, True, 0), ("run", 3, 6, True, 0), ("run", 6, 6, True, 0), ("jump_fall", 1, 5, True, 0), ("dash", 2, 3, True, 0)]


def tile(ramp, spec):
    clip, i, wc, grow, dy = spec
    orig = G.dyed
    G.dyed = lambda c, k, g, ramp=ramp, sole=True: orig(c, k, g, ramp, sole)
    try:
        return G.gear_tile(clip, i, wc, grow, dy)
    finally:
        G.dyed = orig


def main() -> None:
    out = sys.argv[1]
    ramps = sys.argv[2:]
    rows = [(r, [tile(r, sp) for sp in SPECS]) for r in ramps]
    from PIL import ImageDraw
    tw, th, foot, lw = 96, 96, 80, 80
    W = lw + len(SPECS) * (tw + 2)
    H = len(rows) * (th + 4)
    can = np.zeros((H, W, 4), np.uint8)
    can[:, :] = (12, 14, 24, 255)
    for r, (label, tiles) in enumerate(rows):
        for k, (t, fy) in enumerate(tiles):
            x0, y0 = lw + k * (tw + 2), r * (th + 4)
            can[y0:y0 + th, x0:x0 + tw] = (27, 31, 51, 255)
            can[y0 + foot, x0:x0 + tw] = (58, 63, 92, 255)
            ys, xs = np.where(t[:, :, 3] == 255)
            cx = t.shape[1] // 2
            for y, x in zip(ys, xs):
                yy, xx = y0 + foot - fy + y, x0 + tw // 2 - cx + x
                if y0 <= yy < y0 + th and x0 <= xx < x0 + tw:
                    can[yy, xx] = t[y, x]
    im = Image.fromarray(can).resize((W * 2, H * 2), Image.NEAREST)
    d = ImageDraw.Draw(im)
    for r, (label, _) in enumerate(rows):
        d.text((4, r * (th + 4) * 2 + 20), label, fill=(230, 230, 240))
    im.save(out)
    print("wrote", out, im.size)


if __name__ == "__main__":
    main()
