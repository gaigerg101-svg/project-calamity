"""python tools/r47m/zoom.py <out.png> <x0> <y0> <x1> <y1> <scale> pin:120 seg:fall_ey_h:3 ...   crop (same box in every tile) at <scale>x, side by side."""
import sys, json
from pathlib import Path
from PIL import Image, ImageDraw
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r47"))
import clean_desire as cd
at = cd.atlas()
ROOT = Path(__file__).resolve().parents[2]
out, x0, y0, x1, y1, sc = sys.argv[1], *map(int, sys.argv[2:7])
tiles = []
for a in sys.argv[7:]:
    k = a.split(":")
    if k[0] == "pin":
        im = Image.fromarray(at.cell(int(k[1])))
        lab = a
    else:
        ph = "fall" if k[1].startswith(("fall_", "glide")) else "cloister"
        d = ROOT / "assets/bosses/desire_r47/src" / ph / k[1]
        f = int(k[2])
        im = Image.open(d / "frames.png").convert("RGBA").crop((f * 160, 0, (f + 1) * 160, 128))
        lab = a
    tiles.append((lab, im.crop((x0, y0, x1, y1)).resize(((x1 - x0) * sc, (y1 - y0) * sc), Image.NEAREST)))
w, h = tiles[0][1].size
W = Image.new("RGBA", (len(tiles) * (w + 6), h + 14), (36, 42, 70, 255))
dr = ImageDraw.Draw(W)
for i, (lab, t) in enumerate(tiles):
    W.alpha_composite(t, (i * (w + 6), 14))
    dr.text((i * (w + 6) + 2, 1), lab, fill=(210, 215, 235, 255))
W.convert("RGB").save(out)
print(out, W.size)
