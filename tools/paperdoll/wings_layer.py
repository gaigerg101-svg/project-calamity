"""Run 09 B2: the Seraph Wings socket layer, cut from effects pick 14 (data/fx_picks.json row 14: calamity/world_wings_flap, the approved
sheet assets/approved/fx/world_desire_wings_flap, 30 drawings of a front-view PAIR of wings, 64 x 44).

The hero is drawn from the side, so the layer is ONE wing (the left wing of the pair = the one that sweeps back when he faces right),
re-packed so that its root pixel (its lowest, innermost pixel: where it meets his back) sits on the same cell pixel ROOT in every drawing.

Session 2 (the lead's look at session 1):
  * FOLD lies DOWN along his back: the closed wing is turned offline with RotSprite (tools/pixellab/sword_layer.rotsprite, as the sword)
    so its tip points down and back toward the back of his knees; nothing above the shoulder line (ROOT y - SHOULDER_UP); the tip is
    trimmed at FOLD_LEN px from the root so it ends at his knees, not at the floor. Never rotated in Godot.
  * Darker: the sheet's cream fill becomes the ichor ramp's mid gold, its orange feather lines the dark ramp colour; the bright pick
    colours stay only on the outer edge (leading edge and tips).
  * Flap and glide spread up and back as drawn (width <= 62 px).

Writes assets/approved/hero_pl/gear/seraph_wings.png (one row of cells) and data/anim/hero_pl/gear/seraph_wings.json
{png, cell, root, anims: {name: {frames: [cell index], holds: [ticks], loop}}, src_frames}, and the proof sheet proofs/r9/b2/wings_layer.png.
"""
from __future__ import annotations

import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "pixellab"))
from sword_layer import rotsprite  # noqa: E402  (RotSprite, the sword's own)

SRC = os.path.join(ROOT, "assets", "approved", "fx", "world_desire_wings_flap", "world_desire_wings_flap.png")
OUT_PNG = os.path.join(ROOT, "assets", "approved", "hero_pl", "gear", "seraph_wings.png")
OUT_JSON = os.path.join(ROOT, "data", "anim", "hero_pl", "gear", "seraph_wings.json")
PROOF = os.path.join(ROOT, "proofs", "r9", "b2", "wings_layer.png")
SW, SH = 64, 44
CELL = (44, 80)
ROOT_PX = (38, 40)  # the wing's root pixel in every cell (room above for the spread, below for the fold)
# fill -> mid gold, feather lines -> dark, the bright pick colours only on the outer edge
FILL = {"#f8f2e0": "#e08a14", "#fff08a": "#ffc934", "#ffc934": "#e08a14", "#e08a14": "#8a4410"}
EDGE = {"#f8f2e0": "#fff08a", "#fff08a": "#fff08a", "#ffc934": "#ffc934", "#e08a14": "#8a4410"}
FOLD_SRC = 22  # closed, upright
FOLD_DIR = 112.0  # degrees on screen (0 = right, 90 = down): down and a little back (facing right, back = left)
FOLD_LEN = 26  # px from the root: the tip ends at the back of his knees
SHOULDER_UP = 2  # px: nothing of the fold above the root by more than this
GLIDE = [9]  # spread wide and low
FLAP = [24, 26, 28, 0, 3, 6, 9, 12, 15, 18, 21]  # closed -> open -> beat down -> closing


def rgb(h: str) -> tuple:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def hexof(p) -> str:
    return "#%02x%02x%02x" % tuple(int(v) for v in p[:3])


def wing_cell(fr: Image.Image) -> Image.Image:
    """The left wing of a pair drawing, recoloured, with its root pixel on ROOT_PX."""
    px = fr.load()
    left = [(x, y) for y in range(SH) for x in range(SW // 2) if px[x, y][3]]
    rx, ry = max(left, key=lambda p: (p[1], p[0]))
    s = set(left)
    cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
    cp = cell.load()
    for (x, y) in left:
        c = hexof(px[x, y])
        edge = any((x + dx, y + dy) not in s for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        nc = (EDGE if edge else FILL).get(c, c)
        nx, ny = x + ROOT_PX[0] - rx, y + ROOT_PX[1] - ry
        if 0 <= nx < CELL[0] and 0 <= ny < CELL[1]:
            cp[nx, ny] = rgb(nc)
    return cell


def fold_cell(upright: Image.Image) -> Image.Image:
    a = np.array(upright)
    ys, xs = np.nonzero(a[..., 3])
    d = (xs - ROOT_PX[0]) ** 2 + (ys - ROOT_PX[1]) ** 2
    tx, ty = xs[d.argmax()], ys[d.argmax()]
    now = math.degrees(math.atan2(ty - ROOT_PX[1], tx - ROOT_PX[0]))
    rot = rotsprite(a, FOLD_DIR - now, ROOT_PX)
    ys, xs = np.nonzero(rot[..., 3])
    for x, y in zip(xs.tolist(), ys.tolist()):
        if math.hypot(x - ROOT_PX[0], y - ROOT_PX[1]) > FOLD_LEN or y < ROOT_PX[1] - SHOULDER_UP:
            rot[y, x] = 0
    rot[..., 3] = np.where(rot[..., 3] > 0, 255, 0)
    rot[ROOT_PX[1], ROOT_PX[0]] = a[ROOT_PX[1], ROOT_PX[0]] if a[ROOT_PX[1], ROOT_PX[0], 3] else rgb("#8a4410")  # the root stays opaque
    return Image.fromarray(rot.astype(np.uint8), "RGBA")


def main() -> int:
    sheet = Image.open(SRC).convert("RGBA")
    frames = [sheet.crop((f * SW, 0, (f + 1) * SW, SH)) for f in range(sheet.size[0] // SW)]
    used = sorted(set(GLIDE + FLAP))
    cells = [wing_cell(frames[f]) for f in used]
    fold = fold_cell(wing_cell(frames[FOLD_SRC]))
    cells.append(fold)
    # the feather a beat sheds: the tip of the spread wing (its farthest 3 x 6 px from the root), alone in its own cell
    g = np.array(cells[used.index(GLIDE[0])])
    ys, xs = np.nonzero(g[..., 3])
    far = ((xs - ROOT_PX[0]) ** 2 + (ys - ROOT_PX[1]) ** 2).argmax()
    fx0, fy0 = int(xs[far]), int(ys[far])
    feather = Image.new("RGBA", CELL, (0, 0, 0, 0))
    tip = Image.fromarray(g.astype(np.uint8), "RGBA").crop((fx0, fy0, fx0 + 3, fy0 + 6))
    feather.paste(tip, (0, 0))
    cells.append(feather)
    names = ["src %d" % f for f in used] + ["fold (src %d turned)" % FOLD_SRC, "feather"]
    strip = Image.new("RGBA", (CELL[0] * len(cells), CELL[1]), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        strip.paste(c, (i * CELL[0], 0))
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    strip.save(OUT_PNG)
    idx = {f: i for i, f in enumerate(used)}
    data = {
        "about": "Run 09 B2 (tools/paperdoll/wings_layer.py): Seraph Wings, one wing of pick 14 re-packed so its root pixel is `root` in every cell; drawn behind him at the back socket. The fold is the closed wing turned down along his back offline (RotSprite)",
        "png": "res://assets/approved/hero_pl/gear/seraph_wings.png",
        "cell": list(CELL), "root": list(ROOT_PX), "src_frames": used + ["fold"],
        "feather": {"cell": len(cells) - 1, "rect": [0, 0, 3, 6]},
        "anims": {
            "fold": {"frames": [len(cells) - 2], "holds": [1], "loop": True},
            "glide": {"frames": [idx[f] for f in GLIDE], "holds": [1], "loop": True},
            "flap": {"frames": [idx[f] for f in FLAP], "holds": [2] * len(FLAP), "loop": False},
        },
    }
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=1)
    sc = 3
    out = Image.new("RGBA", (len(cells) * (CELL[0] * sc + 6), CELL[1] * sc + 20), (30, 30, 36, 255))
    dr = ImageDraw.Draw(out)
    for i, c in enumerate(cells):
        bg = Image.new("RGBA", CELL, (96, 112, 96, 255))
        bg.alpha_composite(c)
        bg.putpixel(ROOT_PX, (255, 40, 200, 255))
        x = i * (CELL[0] * sc + 6)
        dr.text((x, 2), names[i], fill=(230, 230, 230, 255))
        out.paste(bg.resize((CELL[0] * sc, CELL[1] * sc), Image.NEAREST), (x, 16))
    os.makedirs(os.path.dirname(PROOF), exist_ok=True)
    out.save(PROOF)
    bbs = [c.getbbox() for c in cells]
    fb = fold.getbbox()
    print("cells %d, width max %d px, height max %d px; fold: %d px wide, %d px tall, top %d px above the root" % (
        len(cells), max(b[2] - b[0] for b in bbs), max(b[3] - b[1] for b in bbs), fb[2] - fb[0], fb[3] - fb[1], ROOT_PX[1] - fb[1]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
