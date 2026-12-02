"""Run 47 lane M: 3 consecutive drawings of a new clip beside 3 consecutive drawings of the r15 clip, 2x, for the lead's texture judgement.
  python tools/r47m/crop_proof.py <clip> <out.png> [--phase=fall] [--from=3] [--scale=2]"""
from __future__ import annotations
import sys
from pathlib import Path
from PIL import Image, ImageDraw
sys.path.insert(0, str(Path(__file__).parent))
import clipcheck as cc  # noqa: E402  (parses --phase from argv)
import numpy as np  # noqa: E402

o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
pos = [a for a in sys.argv[1:] if not a.startswith("--")]
clip, out = pos[0], Path(pos[1])
sc = int(o.get("scale", 2))
k = int(o.get("from", 3))
cells, holds, keys, _ = cc.assemble(clip)
old, oh = cc.r15_clip(clip)
ko = min(int(o.get("ofrom", k)), max(0, len(old) - 3))
w, h = cells[0].shape[1], cells[0].shape[0]
img = Image.new("RGBA", (6 * w * sc, h * sc + 14), (38, 46, 74, 255))
d = ImageDraw.Draw(img)
for i in range(3):
    img.alpha_composite(Image.fromarray(old[ko + i]).resize((w * sc, h * sc), Image.NEAREST), (i * w * sc, 14))
    d.text((i * w * sc + 3, 1), f"r15 {clip} #{ko + i}", fill=(255, 255, 255, 255))
    img.alpha_composite(Image.fromarray(cells[k + i]).resize((w * sc, h * sc), Image.NEAREST), ((3 + i) * w * sc, 14))
    d.text(((3 + i) * w * sc + 3, 1), f"Run 47 {clip} #{k + i}", fill=(255, 255, 255, 255))
img.convert("RGB").save(out)
print(out, img.size)
