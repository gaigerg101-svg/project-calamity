#!/usr/bin/env python3
"""Run 60 lane B (from tools/r59h/strip.py): lays the per-tick crops of tools/r60b/strip.gd out as one sheet per move: 8 a row, at --scale (default 2, nearest), the tick under each (white = no mark yet,
crimson = a crimson mark is on screen, GOLD = gold pixels on screen), and deletes the crops.  python tools/r60b/sheet.py <dir> [--scale=2]"""
import shutil
import sys
from pathlib import Path
from PIL import Image, ImageDraw


def is_gold(p):
    r, g, b = p[:3]
    return r > 190 and g > 150 and b < 110 and r - b > 120


def is_crimson(p):
    r, g, b = p[:3]
    return r > 180 and g < 110 and b > 70 and r - g > 110


def main() -> int:
    root = Path(sys.argv[1])
    scale = 2
    for a in sys.argv[2:]:
        if a.startswith("--scale="):
            scale = int(a.split("=", 1)[1])
    for d in sorted(p for p in root.iterdir() if p.is_dir()):
        fs = sorted(d.glob("t*.png"))
        if not fs:
            continue
        ims = [Image.open(f).convert("RGB") for f in fs]
        ims = [im.resize((im.width * scale, im.height * scale), Image.NEAREST) for im in ims]
        w, h = ims[0].size
        cols = 8
        rows = (len(ims) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * (w + 2), rows * (h + 14)), (255, 255, 255))
        dr = ImageDraw.Draw(sheet)
        notes = []
        for i, (f, im) in enumerate(zip(fs, ims)):
            x, y = (i % cols) * (w + 2), (i // cols) * (h + 14)
            sheet.paste(im, (x, y))
            px = list(im.get_flattened_data()) if hasattr(im, "get_flattened_data") else list(im.getdata())
            gold = sum(1 for p in px if is_gold(p))
            crim = sum(1 for p in px if is_crimson(p))
            t = int(f.stem[1:])
            tag = "t%d" % t + (" GOLD %d" % gold if gold else "") + (" crimson" if crim else "")
            dr.text((x + 2, y + h + 1), tag, fill=(0, 0, 0))
            notes.append((t, gold, crim))
        out = root / ("b_strip_%s.png" % d.name)
        sheet.save(out)
        first_c = next((t for t, g, c in notes if c), -1)
        first_g = next((t for t, g, c in notes if g), -1)
        print("%s: %d ticks, first crimson t%d, first gold t%d, ticks with gold %d -> %s" % (d.name, len(notes), first_c, first_g, sum(1 for n in notes if n[1]), out))
        shutil.rmtree(d)
    return 0


if __name__ == "__main__":
    sys.exit(main())
