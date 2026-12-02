#!/usr/bin/env python3
"""frames_sheet: loose PNG frames side by side at 4x on the game grey (Run 10 lane A, picking PixelLab frames by eye).

    python -I tools/pixellab/pops/frames_sheet.py out.png f1.png f2.png ... [--k=4]
"""
from __future__ import annotations

import sys

from PIL import Image, ImageDraw


def main() -> int:
    out = sys.argv[1]
    k = 4
    fs = []
    for a in sys.argv[2:]:
        if a.startswith("--k="):
            k = int(a[4:])
        else:
            fs.append(a)
    ims = [Image.open(f).convert("RGBA") for f in fs]
    w = max(i.width for i in ims) * k + 4
    h = max(i.height for i in ims) * k + 14
    sh = Image.new("RGBA", (w * len(ims), h), (30, 30, 36, 255))
    d = ImageDraw.Draw(sh)
    for n, im in enumerate(ims):
        bg = Image.new("RGBA", im.size, (70, 72, 88, 255))
        bg.alpha_composite(im)
        sh.paste(bg.resize((im.width * k, im.height * k), Image.NEAREST), (n * w, 0))
        d.text((n * w + 2, h - 12), str(n), fill=(255, 255, 255, 255))
    sh.save(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
