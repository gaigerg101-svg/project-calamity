#!/usr/bin/env python3
"""Run 43 A: a PICK sheet at 1x: every candidate of a piece next to the hero (48 px) on the real background (the lead's note 2).
  python tools/r43a/pick_sheet.py <out.png> <real_still.png> <hero_x,hero_y,w,h> <bg_x,bg_y,w,h> cand1.png cand2.png ... [--kept=<names>]
The real still (a 640 x 360 stills_probe capture) gives the hero crop and a strip of the real background the candidates stand on; each candidate sits on that strip beside the hero, labelled with its file stem."""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> int:
    out = Path(sys.argv[1])
    still = Image.open(sys.argv[2]).convert("RGB")
    hx, hy, hw, hh = [int(v) for v in sys.argv[3].split(",")]
    bx, by, bw, bh = [int(v) for v in sys.argv[4].split(",")]
    files = [a for a in sys.argv[5:] if not a.startswith("--")]
    kept = [a[7:] for a in sys.argv[5:] if a.startswith("--kept=")]
    keptset = set(kept[0].split(",")) if kept else set()
    hero = still.crop((hx, hy, hx + hw, hy + hh))
    bg = still.crop((bx, by, bx + bw, by + bh))
    ims = [Image.open(f).convert("RGBA") for f in files]
    cw = max(i.width for i in ims)
    ch = max(i.height for i in ims)
    cols = max(1, 640 // (cw + hw + 6))
    cell_w, cell_h = cw + hw + 6, max(ch, hh) + 12
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h))
    d = ImageDraw.Draw(sheet)
    for k, (f, im) in enumerate(zip(files, ims)):
        x, y = (k % cols) * cell_w, (k // cols) * cell_h
        tile = bg.resize((cell_w, cell_h), Image.NEAREST) if bg.width < cell_w else bg.crop((0, 0, cell_w, cell_h))
        sheet.paste(tile.convert("RGB"), (x, y))
        sheet.paste(hero, (x + 2, y + cell_h - hh - 2))
        sheet.paste(im.convert("RGB"), (x + hw + 4, y + 10), im.split()[3])
        stem = Path(f).stem
        d.text((x + 3, y + 1), stem + (" *" if stem in keptset else ""), fill=(255, 235, 120) if stem in keptset else (230, 230, 230))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print("wrote", out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
