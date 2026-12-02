#!/usr/bin/env python3
"""layers_sheet: proof stills of the two body layers as the engine puts them together (Run 06, lane A).

    python -I tools/pixellab/layers_sheet.py proofs/r6/hero/layers_hit1_on_run.png [clip] [legs_clip]

Every drawing of an action clip (default sword_hit1) as its upper cut, hip-aligned on the legs layer of a locomotion clip (default run, drawings in turn),
at 4x on a dark ground with the belt line marked at the legs' belt row. The same maths as HeroPLVisual._apply_offset (foot lock 0). Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
SC = 4
W, H = 88, 78  # px of the world shown per tile, feet at (44, 70)


def load(clip: str, kind: str) -> tuple[np.ndarray, dict]:
    layers = json.loads((ROOT / "data/anim/hero_pl/layers.json").read_text(encoding="utf-8"))["clips"]
    info = layers[f"{clip}_{kind}"]
    strip = np.array(Image.open(ROOT / f"assets/approved/hero_pl/layers/{clip}_{kind}.png").convert("RGBA"))
    return strip, info


def main() -> int:
    out = Path(sys.argv[1])
    clip = sys.argv[2] if len(sys.argv) > 2 else "sword_hit1"
    lclip = sys.argv[3] if len(sys.argv) > 3 else "run"
    up, ui = load(clip, "up")
    lg, li = load(lclip, "legs")
    ucw, uch = ui["cell"]
    lcw, lch = lg.shape[1] // len(li["drawings"]), lg.shape[0]
    ua, la = ui["anchor"], li["anchor"]
    tiles = []
    n = len(ui["drawings"])
    for i in range(n):
        j = i if clip == lclip else (i * 3) % len(li["drawings"])
        canvas = Image.new("RGBA", (W, H), (28, 32, 44, 255))
        d = ImageDraw.Draw(canvas)
        d.line([(0, 70), (W, 70)], fill=(70, 74, 96, 255))
        lcell = Image.fromarray(lg[:, j * lcw:(j + 1) * lcw])
        lrow = li["drawings"][j]
        canvas.alpha_composite(lcell, (44 - la[0], 70 - la[1]))
        hip = (44 - la[0] + lrow["hip_x"], 70 - la[1] + lrow["belt_y"])
        urow = ui["drawings"][i]
        ucell = Image.fromarray(up[:, i * ucw:(i + 1) * ucw])
        ox, oy = int(round(hip[0] - urow["hip_x"])), int(round(hip[1] - urow["belt_y"]))
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        layer.paste(ucell, (ox, oy))
        canvas.alpha_composite(layer)
        d.line([(0, int(hip[1])), (4, int(hip[1]))], fill=(255, 80, 80, 255))
        tiles.append(canvas.resize((W * SC, H * SC), Image.NEAREST))
    cols = min(6, n)
    rows = (n + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * W * SC, rows * H * SC), (0, 0, 0, 255))
    for k, t in enumerate(tiles):
        sheet.alpha_composite(t, ((k % cols) * W * SC, (k // cols) * H * SC))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print("wrote", out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
