#!/usr/bin/env python3
"""Run 17 lane B: a 12 fps strip (every 5th tick) of tools/r16b/lunge_shots.tscn's crops, 1x crops round its feet, names under each.
  python -I tools/r17b/ingame_strip.py <dir> [crop_w crop_h]"""
import glob
import os
import re
import sys
from PIL import Image, ImageDraw
d = sys.argv[1]
cw, ch = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (160, 120)
fs = sorted(glob.glob(d + "/l_*.png"), key=lambda f: int(re.findall(r"(\d+)", os.path.basename(f))[0]))
fs = [f for f in fs if int(re.findall(r"(\d+)", os.path.basename(f))[0]) % 5 == 0]
per = 12
rows = (len(fs) + per - 1) // per
sh = Image.new("RGB", (per * cw, rows * (ch + 10)), (0, 0, 0))
dr = ImageDraw.Draw(sh)
for k, f in enumerate(fs):
    im = Image.open(f).convert("RGB")
    w, h = im.size
    im = im.crop((w // 2 - cw // 2, h - ch, w // 2 + cw // 2, h))
    sh.paste(im, ((k % per) * cw, (k // per) * (ch + 10)))
    dr.text(((k % per) * cw + 2, (k // per) * (ch + 10) + ch), os.path.basename(f), fill=(255, 200, 50))
sh.save(d + "/strip12.png")
print(sh.size)
