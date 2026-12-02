"""Run 16 lane D: a contact sheet of whole 640x360 stills (or one crop of each) from a folder, in name order.

  python tools/r16d/grid_sheet.py proofs/r16/d/boss_ui --prefix a_card --crop 380,280,260,60 --scale 3 --cols 3 --out card_3x
  python tools/r16d/grid_sheet.py proofs/r16/d/boss_ui --prefix a_lid --scale 1 --cols 4 --out lid_1x

Each still is labelled with its file name; the sheet is stamped with the commit.
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def arg(name: str, default: str) -> str:
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def main() -> int:
    d = ROOT / sys.argv[1]
    prefix = arg("--prefix", "")
    sc = int(arg("--scale", "1"))
    cols = int(arg("--cols", "4"))
    crop = [int(v) for v in arg("--crop", "0,0,640,360").split(",")]
    head = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    files = sorted(p for p in d.glob(prefix + "*.png") if not p.name.startswith("sheet_"))
    if not files:
        print("no files")
        return 1
    cw, ch = crop[2] * sc, crop[3] * sc
    rows = (len(files) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw, rows * (ch + 12) + 12), (20, 18, 28))
    dr = ImageDraw.Draw(sheet)
    for k, p in enumerate(files):
        im = Image.open(p).convert("RGB").crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3])).resize((cw, ch), Image.NEAREST)
        x, y = (k % cols) * cw, (k // cols) * (ch + 12)
        sheet.paste(im, (x, y + 12))
        dr.text((x + 2, y), p.stem, fill=(255, 230, 120))
    dr.text((2, sheet.size[1] - 11), "%s, commit %s, %dx" % (sys.argv[1], head, sc), fill=(255, 230, 120))
    out = d / ("sheet_%s.png" % arg("--out", prefix or "all"))
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
