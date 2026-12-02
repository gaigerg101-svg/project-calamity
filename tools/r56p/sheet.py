#!/usr/bin/env python3
"""Run 56 lane P: a 1x contact sheet of stills (2 columns), each labelled with its file name.
  python tools/r56p/sheet.py <out.png> <png> [<png> ...]"""
import sys
from PIL import Image, ImageDraw

def main() -> int:
    out, files = sys.argv[1], sys.argv[2:]
    ims = [Image.open(f).convert("RGB") for f in files]
    w, h = 640, 360
    cols = 2
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * w + (cols - 1) * 4, rows * (h + 12)), (255, 255, 255))
    d = ImageDraw.Draw(sheet)
    for i, (f, im) in enumerate(zip(files, ims)):
        x, y = (i % cols) * (w + 4), (i // cols) * (h + 12)
        d.text((x + 2, y), f.replace("\\", "/").split("/")[-1], fill=(0, 0, 0))
        sheet.paste(im.crop((0, 0, w, h)), (x, y + 12))
    sheet.save(out)
    print(out)
    return 0

if __name__ == "__main__":
    sys.exit(main())
