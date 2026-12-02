#!/usr/bin/env python3
"""Run 59 Y batch 3 canvases: the bell ON its post (batch 02's bells floated beside theirs) and the thrower's THROW drawing (its sling arm
swung forward, the post kept). proofs/r59/y/batches/ctx_bell2 / ctx_throw (+ _mask)."""
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
K = ROOT / "assets/world/tutorial58"
OUT = ROOT / "proofs/r59/y/batches"
def pave(w):
    p = Image.open(K / "pave_0.png").convert("RGBA"); o = Image.new("RGBA", (w, p.size[1])); x = 0
    while x < w:
        o.alpha_composite(p, (x, 0)); x += p.size[0]
    return o
c = Image.new("RGBA", (96, 96), (0, 0, 0, 0)); c.alpha_composite(pave(96), (0, 80))
lv = Image.open(K / "r59/lever59_idle.png").convert("RGBA"); c.alpha_composite(lv, (2, 81 - lv.size[1]))
m = Image.new("RGB", (96, 96), (0, 0, 0)); m.paste((255, 255, 255), (48, 26, 92, 81))
c.save(OUT / "ctx_bell2.png"); m.save(OUT / "ctx_bell2_mask.png")
c = Image.new("RGBA", (96, 96), (0, 0, 0, 0)); c.alpha_composite(pave(96), (0, 80))
th = Image.open(K / "r59/thrower59.png").convert("RGBA"); c.alpha_composite(th, (40, 81 - th.size[1]))
m = Image.new("RGB", (96, 96), (0, 0, 0)); m.paste((255, 255, 255), (8, 14, 74, 52))
# keep the post's shaft (x 58..67 of the canvas) out of the mask below its top band
for y in range(40, 52):
    for x in range(56, 68):
        m.putpixel((x, y), (0, 0, 0))
c.save(OUT / "ctx_throw.png"); m.save(OUT / "ctx_throw_mask.png")
print("ok")
