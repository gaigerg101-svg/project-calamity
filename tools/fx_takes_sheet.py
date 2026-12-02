#!/usr/bin/env python3
"""fx_takes_sheet: Run 06 lane B. Rows of PixelLab take frames (f00..f08), 2x, labelled, for picking drawings by eye.

    python -I tools/fx_takes_sheet.py <out.png> take [take ...] [--zoom N] [--crop x0,y0,x1,y1]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

TAKES = Path(__file__).resolve().parents[1] / "assets" / "wip" / "hero_pl_b" / "takes"


def main() -> int:
    args = sys.argv[1:]
    S, box = 2, (0, 0, 80, 80)
    if "--zoom" in args:
        k = args.index("--zoom")
        S = int(args[k + 1])
        del args[k:k + 2]
    if "--crop" in args:
        k = args.index("--crop")
        box = tuple(int(v) for v in args[k + 1].split(","))
        del args[k:k + 2]
    out, names = Path(args[0]), args[1:]
    W, H = box[2] - box[0], box[3] - box[1]
    img = Image.new("RGBA", (9 * W * S, len(names) * H * S), (60, 56, 80, 255))
    d = ImageDraw.Draw(img)
    for r, n in enumerate(names):
        for i in range(9):
            p = TAKES / n / f"f{i:02d}.png"
            if not p.exists():
                continue
            fr = Image.open(p).convert("RGBA").crop(box)
            fr = fr.resize((fr.width * S, fr.height * S), Image.NEAREST)
            img.alpha_composite(fr, (i * W * S, r * H * S))
            d.text((i * W * S + 2, r * H * S + 2), f"{n[:14]} {i}", fill=(255, 255, 0, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out)
    print(out, img.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
