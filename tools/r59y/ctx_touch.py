#!/usr/bin/env python3
"""Run 59 Y: in-context canvases for the TOUCH objects' redraw (lever, crank, bell: the lead 20:37 "dark lumps, they need inner drawing"):
a 96 x 96 canvas, the floor strip, the kit's timber post (gal_shaft + gal_foot) at the left as the style, today's drawing's footprint masked
where the new one goes (white = draw). proofs/r59/y/batches/ctx_<obj>.png + _mask.png."""
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
K = ROOT / "assets/world/tutorial58"
OUT = ROOT / "proofs/r59/y/batches"
OUT.mkdir(parents=True, exist_ok=True)
def pave(w):
    p = Image.open(K / "pave_0.png").convert("RGBA"); o = Image.new("RGBA", (w, p.size[1])); x = 0
    while x < w:
        o.alpha_composite(p, (x, 0)); x += p.size[0]
    return o
for obj, (w, h) in {"lever": (34, 42), "crank": (34, 38), "bell": (25, 42)}.items():
    c = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    c.alpha_composite(pave(96), (0, 80))
    sh = Image.open(K / "r59/gal_shaft.png").convert("RGBA"); ft = Image.open(K / "r59/gal_foot.png").convert("RGBA")
    c.alpha_composite(sh.crop((0, 0, sh.size[0], 50)), (4, 81 - 18 - 50)); c.alpha_composite(ft, (0, 81 - 18))
    m = Image.new("RGB", (96, 96), (0, 0, 0))
    x0 = 52 - w // 2; y0 = 81 - h - 4
    m.paste((255, 255, 255), (x0 - 4, y0, x0 + w + 4, 81))
    c.save(OUT / f"ctx_{obj}.png"); m.save(OUT / f"ctx_{obj}_mask.png")
print("ok")
