"""Run 47 lane A: a labelled contact sheet of a raw PixelLab take (every frame), pins first.  python tools/r47/take_sheet.py <take> [<take2> ..] [--scale=2] [--cols=6] [--out=<png>]"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TAKES = ROOT / "assets/wip/r47a/takes"
args = [a for a in sys.argv[1:] if not a.startswith("--")]
o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
S, cols = int(o.get("scale", 2)), int(o.get("cols", 6))
tiles = []
for t in args:
    fs = sorted((TAKES / t).glob("f*.png"), key=lambda p: int(p.stem[1:]))
    for i, f in enumerate(fs):
        tiles.append((f"{t} f{i}", Image.open(f).convert("RGBA")))
w, h = 160 * S, 128 * S
rows = (len(tiles) + cols - 1) // cols
sh = Image.new("RGBA", (cols * w, rows * (h + 12)), (38, 46, 74, 255))
d = ImageDraw.Draw(sh)
for k, (lab, im) in enumerate(tiles):
    x, y = (k % cols) * w, (k // cols) * (h + 12)
    sh.alpha_composite(im.resize((w, h), Image.NEAREST), (x, y + 12))
    d.text((x + 2, y), lab, fill=(255, 255, 255, 255))
out = Path(o.get("out", ROOT / "proofs/r47/a/takes" / ("_".join(args) + ".png")))
out.parent.mkdir(parents=True, exist_ok=True)
sh.convert("RGB").save(out)
print(out, sh.size)
