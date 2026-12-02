#!/usr/bin/env python3
"""Contact sheet of Desire's key drawings at x3 on a near-black ground, next to the reference (Night 02, lane B, block B4).
python tools/boss_art/contact_desire.py [out.png]  -> proofs/n2/b4/desire_key.png"""
import json
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "proofs/n2/b4/desire_key.png"
D = ROOT / "assets/approved/bosses/desire"
meta = json.loads((D / "desire.json").read_text(encoding="utf-8"))
sheet = Image.open(D / "desire.png").convert("RGBA")
cw, ch = meta["cell"]
cols = meta["atlas_cols"]
names = meta["frame_names"]
KEYS = ["idle_a", "idle_c", "talk_c", "drift_s2", "tele_w1", "tele_t1", "fan_f3", "fan_f4", "pillars_p3", "stop_hold_h0", "stop_out_o0", "hurt_h0", "withdraw_w1", "catch_c0"]
SC = 3
bx0, by0, bx1, by1 = 24, 10, 104, 110
cells = []
for k in KEYS:
    i = names.index(k)
    c = sheet.crop(((i % cols) * cw + bx0, (i // cols) * ch + by0, (i % cols) * cw + bx1, (i // cols) * ch + by1))
    bg = Image.new("RGBA", c.size, (14, 12, 22, 255))
    bg.alpha_composite(c)
    cells.append(bg.resize((c.width * SC, c.height * SC), Image.NEAREST))
ref = Image.open(ROOT / "docs/ref/ref_desire.png").convert("RGBA")
rh = cells[0].height
ref = ref.resize((int(ref.width * rh / ref.height), rh), Image.LANCZOS)
per = 7
rows = (len(cells) + per - 1) // per
W = ref.width + 12 + per * cells[0].width
out = Image.new("RGBA", (W, rows * rh), (14, 12, 22, 255))
out.paste(ref, (0, 0))
for n, c in enumerate(cells):
    out.paste(c, (ref.width + 12 + (n % per) * c.width, (n // per) * rh))
OUT.parent.mkdir(parents=True, exist_ok=True)
out.save(OUT)
print(OUT, out.size)
