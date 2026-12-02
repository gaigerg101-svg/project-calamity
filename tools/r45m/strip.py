"""Run 45 lane M: tile the crops a look run wrote (strip_NNN.png, 192 x 96, one every 10 ticks = 1/6 s) into one 10-second strip sheet, 8 across, each labelled with its time.
python tools/r45m/strip.py <dir> [--out strip_10s.png] [--cols 8]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main(argv: list[str]) -> None:
    d = Path(argv[0])
    opts = {a: argv[i + 1] for i, a in enumerate(argv) if a.startswith("--") and i + 1 < len(argv)}
    cols = int(opts.get("--cols", "8"))
    files = sorted(d.glob("strip_*.png"))
    if not files:
        print("no strip frames in", d)
        return
    ims = [Image.open(f).convert("RGBA") for f in files]
    w, h = ims[0].size
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * w, rows * h), (20, 18, 30, 255))
    dr = ImageDraw.Draw(sheet)
    for i, im in enumerate(ims):
        x, y = (i % cols) * w, (i // cols) * h
        sheet.alpha_composite(im, (x, y))
        dr.rectangle([x, y, x + w - 1, y + h - 1], outline=(70, 68, 96, 255))
        dr.text((x + 3, y + 2), f"{i * 10 / 60:.1f}s", fill=(255, 255, 255, 255))
    out = Path(opts.get("--out", str(d / "strip_10s.png")))
    sheet.save(out)
    print(out, sheet.size, len(ims), "frames")


if __name__ == "__main__":
    main(sys.argv[1:])
