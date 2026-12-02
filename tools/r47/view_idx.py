"""Run 47 lane A: a labelled 2x sheet of r15 atlas drawings by index (what a segment is pinned on).  python tools/r47/view_idx.py <out.png> 103,773,..."""
import sys
sys.path.insert(0, str(__import__("pathlib").Path(__file__).resolve().parent))
import numpy as np
from PIL import Image, ImageDraw
import clean_desire as CD

out, idx = sys.argv[1], [int(v) for v in sys.argv[2].split(",")]
at, S, cols = CD.atlas(), 2, 6
w, h = 160 * S, 128 * S
rows = (len(idx) + cols - 1) // cols
sh = Image.new("RGBA", (cols * w, rows * (h + 12)), (38, 46, 74, 255))
d = ImageDraw.Draw(sh)
for k, i in enumerate(idx):
    x, y = (k % cols) * w, (k // cols) * (h + 12)
    sh.alpha_composite(Image.fromarray(at.cell(i)).resize((w, h), Image.NEAREST), (x, y + 12))
    d.text((x + 2, y), f"{i} {at.meta['frame_names'][i]}", fill=(255, 255, 255, 255))
sh.convert("RGB").save(out)
print(out)
