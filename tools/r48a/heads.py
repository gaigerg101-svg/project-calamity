"""Run 48 lane A: a clip's drawings (as played, in order) cropped to the head at 4x, to check the halo (one continuous arc) and the face.
  python tools/r48a/heads.py <clip> [--atlas=assets/bosses/desire_r47] [--box=60,0,150,70] [--out=proofs/r48/a/hall/heads_<clip>.png]"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46"):
    sys.path.insert(0, str(ROOT / p))
import clip_compare as CC  # noqa: E402


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    clip = [a for a in argv[1:] if not a.startswith("--")][0]
    at = CC.Atlas2(ROOT / o.get("atlas", "assets/bosses/desire_r47"))
    m, _ = at.new_map(clip)
    seq: list[int] = []
    for v in m:
        if not seq or seq[-1] != v:
            seq.append(v)
    s = 4
    x0, y0, x1, y1 = (int(v) for v in o.get("box", "60,0,150,70").split(","))
    cw, ch = (x1 - x0) * s, (y1 - y0) * s
    img = Image.new("RGBA", (len(seq) * (cw + 2), ch + 14), (24, 22, 34, 255))
    d = ImageDraw.Draw(img)
    for k, i in enumerate(seq):
        c = Image.fromarray(np.ascontiguousarray(at.cell(i)))
        bg = Image.new("RGBA", c.size, (52, 48, 66, 255))
        bg.alpha_composite(c)
        img.paste(bg.crop((x0, y0, x1, y1)).resize((cw, ch), Image.NEAREST), (k * (cw + 2), 14))
        d.text((k * (cw + 2) + 2, 1), f"#{i}", fill=(230, 230, 240, 255))
    out = ROOT / o.get("out", f"proofs/r48/a/hall/heads_{clip}.png")
    img.save(out)
    print(out, img.size)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
