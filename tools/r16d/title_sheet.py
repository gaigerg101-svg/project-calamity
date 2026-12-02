"""Run 16 lane D, session 4: the title's moment as one sheet, from tools/r16d/title_stills.tscn's moment_<tick>.png frames (every 5th tick).

  python tools/r16d/title_sheet.py [--tag pass1]

Crops the card's band (x 176..464, y 96..184) out of every 640x360 frame and lays the frames out at 2x, 4 a row, each with its tick; the
controls card (controls_070.png) goes under them at 1x. Writes proofs/r16/d/title/sheet_moment_2x[_<tag>].png. Stamped with the commit.
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "proofs" / "r16" / "d" / "title"
BOX = (176, 96, 464, 184)
SC, COLS = 2, 4


def main() -> int:
    tag = "_" + sys.argv[sys.argv.index("--tag") + 1] if "--tag" in sys.argv else ""
    head = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    files = sorted(D.glob("moment_*.png"))
    cw, ch = (BOX[2] - BOX[0]) * SC, (BOX[3] - BOX[1]) * SC
    rows = (len(files) + COLS - 1) // COLS
    sheet = Image.new("RGB", (COLS * cw, rows * ch + 360 + 14), (20, 18, 28))
    dr = ImageDraw.Draw(sheet)
    for k, f in enumerate(files):
        c = Image.open(f).convert("RGB").crop(BOX).resize((cw, ch), Image.NEAREST)
        x, y = (k % COLS) * cw, (k // COLS) * ch
        sheet.paste(c, (x, y))
        dr.text((x + 3, y + 2), "t %s" % f.stem.split("_")[1], fill=(255, 230, 120))
    for k, name in enumerate(["moment_170.png", "controls_070.png"]):
        if (D / name).exists():
            sheet.paste(Image.open(D / name).convert("RGB"), (k * 640, rows * ch))
    dr.text((2, sheet.size[1] - 12), "the title's moment (2x, every 5th tick), the whole card and the controls card (1x), commit %s%s" % (head, tag), fill=(255, 230, 120))
    out = D / ("sheet_moment_2x%s.png" % tag)
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
