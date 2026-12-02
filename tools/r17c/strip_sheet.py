#!/usr/bin/env python3
"""Run 17 lane C: a contact sheet of a strip's frames (sorted by name), each at 1/2 size, labelled. python tools/r17c/strip_sheet.py DIR PREFIX OUT [cols]"""
import glob
import sys
from PIL import Image, ImageDraw
d, pre, out = sys.argv[1], sys.argv[2], sys.argv[3]
cols = int(sys.argv[4]) if len(sys.argv) > 4 else 8
fs = sorted(glob.glob(f"{d}/{pre}*.png"))
W = Image.new("RGB", (cols * 320, ((len(fs) + cols - 1) // cols) * 192), (10, 8, 16))
dr = ImageDraw.Draw(W)
for i, f in enumerate(fs):
    x, y = (i % cols) * 320, (i // cols) * 192
    W.paste(Image.open(f).convert("RGB").resize((320, 180), Image.BOX), (x, y))
    dr.text((x + 2, y + 180), f.replace("\\", "/").split("/")[-1][:-4], fill=(200, 200, 220))
W.save(out)
print(out, len(fs))
