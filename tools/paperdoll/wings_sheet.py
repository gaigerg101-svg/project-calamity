"""Run 09 B2: the lead's sheet of the Seraph Wings on the hero (3x): the wing layer composited behind each drawing at the drawing's back socket,
with the same rule the game uses (PaperDoll: the layer's root pixel on the socket pixel, behind both body layers).
Rows: idle (fold), run (fold), jump rise (flap, cycling the beat), jump fall (fold), glide (the fall drawing with the glide pose),
hit 1 (fold), and every flap drawing on one rise drawing.  python tools/paperdoll/wings_sheet.py  -> proofs/r9/b2/wings_poses.png
"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CLIPS = os.path.join(ROOT, "data", "anim", "hero_pl")
STRIPS = os.path.join(ROOT, "assets", "approved", "hero_pl")
OUT = os.path.join(ROOT, "proofs", "r9", "b2", "wing_pair_on_hero.png")
PAD = 48  # px of room above and to the left of every cell for the spread wing
BG = (96, 112, 96, 255)


def main() -> int:
    g = json.load(open(os.path.join(CLIPS, "gear", "seraph_wings.json"), encoding="utf-8"))
    wing = Image.open(os.path.join(STRIPS, "gear", "seraph_wings.png")).convert("RGBA")
    cw, ch = g["cell"]
    rx, ry = g["root"]
    cells = [wing.crop((i * cw, 0, (i + 1) * cw, ch)) for i in range(wing.size[0] // cw)]
    an = g["anims"]
    fold, glide, flap = an["fold"]["frames"][0], an["glide"]["frames"][0], an["flap"]["frames"]

    def tile(clip: str, i: int, cell: int) -> Image.Image:
        info = json.load(open(os.path.join(CLIPS, clip + ".json"), encoding="utf-8-sig"))
        w, h = info["cell"]
        body = Image.open(os.path.join(STRIPS, clip + ".png")).convert("RGBA").crop((i * w, 0, (i + 1) * w, h))
        so = json.load(open(os.path.join(CLIPS, "sockets", clip + "_sockets.json"), encoding="utf-8"))["strips"][clip]["drawings"][i]
        can = Image.new("RGBA", (w + PAD, h + PAD), BG)
        bx, by = so["back"]
        layer = Image.new("RGBA", can.size, (0, 0, 0, 0))
        layer.paste(cells[cell], (bx - rx + PAD, by - ry + PAD), cells[cell])
        can.alpha_composite(layer)
        can.alpha_composite(body, (PAD, PAD))
        return can

    def n(clip: str) -> int:
        return len(json.load(open(os.path.join(CLIPS, clip + ".json"), encoding="utf-8-sig"))["holds"])

    rows = [
        ("idle: fold", [tile("idle", i, fold) for i in range(n("idle"))]),
        ("run: fold", [tile("run", i, fold) for i in range(n("run"))]),
        ("jump rise: flap (the beat cycling)", [tile("jump_rise", i, flap[(i * 2) % len(flap)]) for i in range(n("jump_rise"))]),
        ("jump fall: fold", [tile("jump_fall", i, fold) for i in range(n("jump_fall"))]),
        ("glide: the fall drawings with the glide pose", [tile("jump_fall", i, glide) for i in range(n("jump_fall"))]),
        ("hit 1: fold", [tile("sword_hit1", i, fold) for i in range(n("sword_hit1"))]),
        ("every flap drawing on rise drawing 2", [tile("jump_rise", 2, c) for c in flap]),
    ]
    sc = 3
    rendered = []
    for name, tiles in rows:
        W = sum(t.size[0] for t in tiles)
        H = max(t.size[1] for t in tiles)
        r = Image.new("RGBA", (W, H), BG)
        x = 0
        for t in tiles:
            r.paste(t, (x, H - t.size[1]))
            x += t.size[0]
        rendered.append((name, r.resize((W * sc, H * sc), Image.NEAREST)))
    W = max(r.size[0] for _, r in rendered)
    H = sum(r.size[1] + 14 for _, r in rendered)
    out = Image.new("RGBA", (W, H), (30, 30, 36, 255))
    dr = ImageDraw.Draw(out)
    y = 0
    for name, r in rendered:
        dr.text((2, y), name, fill=(230, 230, 230, 255))
        out.paste(r, (0, y + 12))
        y += r.size[1] + 14
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    out.save(OUT)
    print(OUT, out.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
