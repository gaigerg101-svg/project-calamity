"""Run 45 lane M: the 6-stills sheet of a look run, OFF (Run 44) above ON (Run 45): rest, tell 20, tell last, strike, strike late, recover.
python tools/r45m/before_after.py <kind> <crop x0,y0,x1,y1>   (reads proofs/r45/m/<kind>/look_off and look_on, writes proofs/r45/m/<kind>/gg6_before_after.png)
"""
from __future__ import annotations

import glob
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
kind = sys.argv[1]
box = tuple(int(v) for v in sys.argv[2].split(","))
names = [("rest", "rest"), ("tell_20", "tell 20"), ("tell_last", "tell last"), ("strike_4", "strike"), ("strike_7", "strike late"), ("recover_14", "recover")]
w, h = box[2] - box[0], box[3] - box[1]
S = 2
sheet = Image.new("RGBA", (3 * w * S, 4 * h * S), (20, 18, 30, 255))
dr = ImageDraw.Draw(sheet)
d0 = ROOT / "proofs/r45/m" / kind
for i, (key, label) in enumerate(names):
    for j, (lab, d) in enumerate((("RUN 44 (OFF)", d0 / "look_off"), ("RUN 45 (ON)", d0 / "look_on"))):
        fs = glob.glob(str(d / f"{kind}_*_{key}.png"))
        if not fs:
            continue
        im = Image.open(fs[0]).convert("RGBA").crop(box).resize((w * S, h * S), Image.NEAREST)
        x, y = (i % 3) * w * S, (i // 3) * 2 * h * S + j * h * S
        sheet.alpha_composite(im, (x, y))
        dr.text((x + 4, y + 4), f"{lab} {label}", fill=(255, 255, 255, 255))
out = d0 / "gg6_before_after.png"
sheet.save(out)
print(out, sheet.size)
