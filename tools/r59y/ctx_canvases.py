#!/usr/bin/env python3
"""Run 59 Y: the in-context canvases for PixelLab batch 1 (the kit's NEW pieces drawn beside the kept pieces at their own size).
Writes proofs/r59/y/batches/ctx_<name>.png + ctx_<name>_mask.png (white = draw here, black = keep).
  python tools/r59y/ctx_canvases.py
"""
from pathlib import Path
from PIL import Image, ImageFilter
ROOT = Path(__file__).resolve().parents[2]
K = ROOT / "assets/world/tutorial58"
OUT = ROOT / "proofs/r59/y/batches"
OUT.mkdir(parents=True, exist_ok=True)

def frame(sheet, n, i):
    im = Image.open(K / sheet).convert("RGBA"); w = im.size[0] // n
    return im.crop((w * i, 0, w * (i + 1), im.size[1]))

def pave_strip(w):
    p = Image.open(K / "pave_0.png").convert("RGBA"); out = Image.new("RGBA", (w, p.size[1]))
    x = 0
    while x < w:
        out.alpha_composite(p, (x, 0)); x += p.size[0]
    return out

def mask_from(size, rects, keep_imgs):
    m = Image.new("L", size, 0)
    for r in rects:
        m.paste(255, r)
    for im, pos in keep_imgs:
        a = im.split()[3].point(lambda v: 255 if v > 0 else 0).filter(ImageFilter.MaxFilter(3))
        blk = Image.new("L", im.size, 0)
        m.paste(blk, pos, a)
    return m.convert("RGB")

# (a) the gallows: a RedBag hanging, pivot at (104, 34); floor at y 142; the kept iron post at the right as the style
W, H = 160, 160
c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
c.alpha_composite(pave_strip(W), (0, 142))
bag = frame("redbag_angles.png", 31, 15)  # hanging straight; its anchor (pivot) is (110, 110)
bag_pos = (104 - 110, 34 - 110)
c.alpha_composite(bag, bag_pos) if bag_pos[0] >= 0 and bag_pos[1] >= 0 else None
tmp = Image.new("RGBA", (W, H)); tmp.paste(bag, bag_pos, bag); c.alpha_composite(tmp)
iron = Image.open(K / "iron_3.png").convert("RGBA"); c.alpha_composite(iron, (W - 36, 142 - iron.size[1] + 1))
c.save(OUT / "ctx_gallows.png")
mask_from((W, H), [(14, 14, 122, 142)], [(tmp, (0, 0))]).save(OUT / "ctx_gallows_mask.png")

# (b) the drill beam: three sacks hanging (pivots y 30), floor at y 110
W, H = 208, 128
c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
c.alpha_composite(pave_strip(W), (0, 110))
sk = frame("sack_angles.png", 31, 15)  # anchor (72, 72)
tmp = Image.new("RGBA", (W, H))
for px in (52, 104, 156):
    tmp.paste(sk, (px - 72, 30 - 72), sk)
c.alpha_composite(tmp)
c.save(OUT / "ctx_beam.png")
mask_from((W, H), [(0, 14, W, 40), (2, 14, 30, 110), (W - 30, 14, W - 2, 110)], [(tmp, (0, 0))]).save(OUT / "ctx_beam_mask.png")

# (c) the thrower: beside the GoldPost (left) and the target (right), floor at y 84; its place x 34..66
W, H = 96, 96
c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
c.alpha_composite(pave_strip(W), (0, 84))
g = Image.open(K / "gold_idle.png").convert("RGBA"); c.alpha_composite(g, (4, 85 - g.size[1]))
t = Image.open(K / "target.png").convert("RGBA"); c.alpha_composite(t, (W - t.size[0] - 2, 85 - t.size[1]))
c.save(OUT / "ctx_thrower.png")
mask_from((W, H), [(30, 12, 64, 85)], []).save(OUT / "ctx_thrower_mask.png")
print("ok")
