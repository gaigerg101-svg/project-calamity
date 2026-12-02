#!/usr/bin/env python3
"""Run 07 lane B: contact sheet of frames at 3x with the index printed under each (a still, to LOOK at).

    python -I tools/r7b_sheet.py out.png "label=path/to/f*.png" ... [--cols 9] [--scale 3] [--bg 40,40,50]
Each argument group is one row of frames (glob). Text uses a tiny built-in 3x5 font so there is no font dependency.
"""
from __future__ import annotations
import glob
import sys
from pathlib import Path
from PIL import Image, ImageDraw

DIGITS = {
 "0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111", "4": "101101111001001",
 "5": "111100111001111", "6": "111100111101111", "7": "111001001001001", "8": "111101111101111", "9": "111101111001111",
 "-": "000000111000000", " ": "000000000000000", ".": "000000000000010", "_": "000000000000111",
}
LETTERS = "abcdefghijklmnopqrstuvwxyz"


def text(im: Image.Image, x: int, y: int, s: str, col=(230, 230, 230), sc: int = 2) -> None:
    d = ImageDraw.Draw(im)
    for ch in s:
        g = DIGITS.get(ch.lower())
        if g is None:
            g = "111101111101101" if ch.lower() in LETTERS else "000000000000000"
        for i, b in enumerate(g):
            if b == "1":
                px, py = x + (i % 3) * sc, y + (i // 3) * sc
                d.rectangle([px, py, px + sc - 1, py + sc - 1], fill=col)
        x += 4 * sc


def main() -> None:
    args = [a for a in sys.argv[1:]]
    out = args.pop(0)
    scale, bg, cols = 3, (40, 40, 50), 9
    rows: list[tuple[str, list[Path]]] = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--scale":
            scale = int(args[i + 1]); i += 2; continue
        if a == "--bg":
            bg = tuple(int(v) for v in args[i + 1].split(",")); i += 2; continue
        if a == "--cols":
            cols = int(args[i + 1]); i += 2; continue
        label, _, pat = a.partition("=")
        files = sorted(Path(p) for p in glob.glob(pat))
        rows.append((label, files)); i += 1
    ims = [[Image.open(f).convert("RGBA") for f in fs] for _, fs in rows]
    cw = max((im.width for r in ims for im in r), default=64)
    ch = max((im.height for r in ims for im in r), default=64)
    n = min(max((len(r) for r in ims), default=1), cols)
    pad, lab = 4, 14
    W = n * (cw * scale + pad) + pad + 60
    nrows = sum((len(r) + cols - 1) // cols for r in ims)
    H = nrows * (ch * scale + lab + pad) + pad
    sheet = Image.new("RGBA", (W, H), bg + (255,))
    y = pad
    for (label, fs), row in zip(rows, ims):
        for start in range(0, len(row), cols):
            text(sheet, 2, y + 2, label[:12], (255, 220, 120), 2)
            for j, im in enumerate(row[start:start + cols]):
                x = 60 + pad + j * (cw * scale + pad)
                big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
                sheet.alpha_composite(big, (x, y))
                text(sheet, x + 2, y + ch * scale + 2, f"{fs[start + j].stem[-3:]}", (255, 255, 255), 2)
            y += ch * scale + lab + pad
    sheet.convert("RGB").save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
