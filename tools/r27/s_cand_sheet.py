"""Run 27 lane S: Seren candidates beside the hero (his idle drawing 0), feet on one line, at 1x and 3x on the street's dusk.
python tools/r27/s_cand_sheet.py <out.png> <cand.png> [<cand.png> ...] [--labels=1,2,3] [--scale=3] [--cols=8]"""
import os, sys
from PIL import Image, ImageDraw
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
out = sys.argv[1]
paths = [a for a in sys.argv[2:] if not a.startswith("--")]
labels, scale, cols = None, 3, 8
for a in sys.argv[2:]:
    if a.startswith("--labels="): labels = a[9:].split(",")
    if a.startswith("--scale="): scale = int(a[8:])
    if a.startswith("--cols="): cols = int(a[7:])
hero = Image.open(os.path.join(ROOT, "assets/approved/hero_pl/idle.png")).convert("RGBA").crop((0, 0, 64, 64))
hb = hero.getbbox(); hero = hero.crop(hb)
BG = (42, 34, 56, 255)
cells = []
for i, p in enumerate(paths):
    c = Image.open(p).convert("RGBA")
    a = c.split()[3].point(lambda v: 255 if v >= 128 else 0); c.putalpha(a)
    bb = c.getbbox(); c = c.crop(bb)
    w = hero.width + 6 + c.width + 4; h = max(hero.height, c.height) + 4
    cell = Image.new("RGBA", (w, h), BG)
    cell.alpha_composite(hero, (2, h - 2 - hero.height))
    cell.alpha_composite(c, (2 + hero.width + 6, h - 2 - c.height))
    cells.append((cell, labels[i] if labels else os.path.splitext(os.path.basename(p))[0], c.size))
cw = max(c[0].width for c in cells) * scale; ch = max(c[0].height for c in cells) * (scale + 1) + 20
rows = (len(cells) + cols - 1) // cols
sheet = Image.new("RGBA", (cols * (cw + 8), rows * (ch + 8)), (16, 13, 24, 255))
d = ImageDraw.Draw(sheet)
for i, (cell, lab, sz) in enumerate(cells):
    x = (i % cols) * (cw + 8); y = (i // cols) * (ch + 8)
    big = cell.resize((cell.width * scale, cell.height * scale), Image.NEAREST)
    sheet.alpha_composite(cell, (x, y + 14))
    sheet.alpha_composite(big, (x, y + 20 + cell.height))
    d.text((x + 2, y + 1), "%s  %dx%d" % (lab, sz[0], sz[1]), fill=(230, 230, 240, 255))
sheet.save(out)
print(out, sheet.size, "hero", hero.size)
