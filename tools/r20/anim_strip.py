"""Run 20 C: contact sheets of a capture folder (full 640x360 frames): `per` frames a sheet, `cols` across, scaled by `scale`.

python tools/r20/anim_strip.py <dir> <out_prefix> [--per 30] [--cols 6] [--scale 0.5] [--glob tr_*.png]
"""
from __future__ import annotations

import glob
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main(a: list[str]) -> None:
    d, pre = a[0], a[1]
    per, cols, scale, pat = 30, 6, 0.5, "tr_*.png"
    i = 2
    while i < len(a):
        k, v = a[i], a[i + 1]
        if k == "--per": per = int(v)
        elif k == "--cols": cols = int(v)
        elif k == "--scale": scale = float(v)
        elif k == "--glob": pat = v
        i += 2
    fs = sorted(glob.glob(str(Path(d) / pat)))
    for s in range(0, len(fs), per):
        chunk = fs[s:s + per]
        ims = [Image.open(f).convert("RGB") for f in chunk]
        w, h = int(ims[0].width * scale), int(ims[0].height * scale)
        rows = (len(ims) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * (w + 2), rows * (h + 12)), (20, 20, 28))
        dr = ImageDraw.Draw(sheet)
        for j, im in enumerate(ims):
            x, y = (j % cols) * (w + 2), (j // cols) * (h + 12)
            r = Image.NEAREST if scale >= 1 else Image.BOX
            sheet.paste(im.resize((w, h), r), (x, y + 12))
            dr.text((x + 2, y), Path(chunk[j]).stem, fill=(200, 200, 210))
        out = f"{pre}_{s // per}.png"
        Path(out).parent.mkdir(parents=True, exist_ok=True)
        sheet.save(out)
        print(out)


if __name__ == "__main__":
    main(sys.argv[1:])
