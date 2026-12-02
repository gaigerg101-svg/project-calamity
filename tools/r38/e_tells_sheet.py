#!/usr/bin/env python3
"""Run 41 lane E: the 3x contact sheets of Rimefang's tells (stills from tools/r38/e_tells.gd): e_tells_sheet.py <live dir> <out prefix>. One row a move, columns = ticks 2, 8, 20, last tell tick."""
import os, sys, glob
from PIL import Image, ImageDraw
src, out = sys.argv[1], sys.argv[2]
moves = ["claw_rake", "ember_roll_red", "ember_roll_gold", "frost_breath", "icicle_shake", "flame_pounce", "wall_leap"]
S = 3
def sheet(ms, name):
    cell_w, cell_h = 180 * S // 2 + 6, 150 * S // 2 + 16  # each still is shown at 3x but cropped to 90 x 75 round her would lose her: show whole crop at 1.5x?  keep 3x of a 120 x 100 centre crop
    cw, ch = 120 * S + 6, 100 * S + 16
    img = Image.new("RGB", (4 * cw + 6, len(ms) * ch + 6), (30, 30, 48))
    d = ImageDraw.Draw(img)
    for r, m in enumerate(ms):
        files = sorted(glob.glob(os.path.join(src, m + "_t*.png")), key=lambda p: int(p.rsplit("_t", 1)[1].split(".")[0]))
        for c, f in enumerate(files[:4]):
            im = Image.open(f).convert("RGB")
            w, h = im.size
            x0 = max(0, (w - 120) // 2); y0 = max(0, (h - 100) // 2)
            im = im.crop((x0, y0, min(w, x0 + 120), min(h, y0 + 100))).resize((min(w, 120) * S, min(h, 100) * S), Image.NEAREST)
            x = 3 + c * cw; y = 3 + r * ch
            d.text((x, y), os.path.basename(f).replace(".png", ""), fill=(255, 255, 255))
            img.paste(im, (x, y + 12))
    img.save(name); print("wrote", name, img.size)
sheet(moves[:4], out + "_a.png")
sheet(moves[4:], out + "_b.png")
