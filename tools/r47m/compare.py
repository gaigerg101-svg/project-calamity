"""Run 47 lane M: stack the sequences of several candidate takes (A's chain output in assets/wip/r47m/cand/fall/c_<take>) in one sheet for the eye.
  python tools/r47m/compare.py <out.png> <take> [<take> ...] [--scale=2] [--cols=7]"""
from __future__ import annotations
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
import clean_desire as cd

o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
pos = [a for a in sys.argv[1:] if not a.startswith("--")]
out, takes = Path(pos[0]), pos[1:]
sc, cols = int(o.get("scale", 2)), int(o.get("cols", 7))
rows_img = []
for t in takes:
    ph = json.loads((ROOT / "tools/r47m/jobs.json").read_text())[t].get("phase", "fall")
    d = ROOT / "assets/wip/r47m/cand" / ph / f"c_{t}"
    cells, glows, meta = cd.sequence_cells(d)
    h, w = cells[0].shape[:2]
    nrow = (len(cells) + cols - 1) // cols
    img = Image.new("RGBA", (cols * w * sc, nrow * (h * sc + 12)), (38, 46, 74, 255))
    dr = ImageDraw.Draw(img)
    for i, c in enumerate(cells):
        x, y = (i % cols) * w * sc, (i // cols) * (h * sc + 12)
        img.alpha_composite(Image.fromarray(c).resize((w * sc, h * sc), Image.NEAREST), (x, y + 12))
        e = meta["sequence"][i]
        dr.text((x + 3, y + 1), f"{t} #{i} " + (f"ref{e['ref']}" if "ref" in e else f"n{e['new']}"), fill=(255, 255, 255, 255))
    rows_img.append(img)
W = max(i.width for i in rows_img)
H = sum(i.height for i in rows_img)
sheet = Image.new("RGBA", (W, H), (38, 46, 74, 255))
y = 0
for i in rows_img:
    sheet.alpha_composite(i, (0, y))
    y += i.height
sheet.convert("RGB").save(out)
print(out, sheet.size)
