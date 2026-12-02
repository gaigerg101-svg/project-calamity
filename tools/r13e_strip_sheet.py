"""Run 13 E: contact sheets of the recorded upgrade strips (assets/skill_previews/r13e/*.png) at 3x, so every frame can be looked at.
Each strip is 32 frames of 80 x 88: rows 1-2 = WITHOUT the upgrade (frames 1-16), rows 3-4 = WITH it (frames 17-32).
  python tools/r13e_strip_sheet.py [name ...]      writes proofs/r13/e/strips/<name>_3x.png
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "skill_previews" / "r13e"
OUT = ROOT / "proofs" / "r13" / "e" / "strips"
W, H, PER_ROW, S = 80, 88, 8, 3


def sheet(p: Path) -> Path:
    im = Image.open(p).convert("RGB")
    n = im.width // W
    rows = (n + PER_ROW - 1) // PER_ROW
    out = Image.new("RGB", (PER_ROW * (W + 2) * S, rows * (H + 2) * S + 20), (40, 34, 60))
    d = ImageDraw.Draw(out)
    d.text((4, 4), f"{p.stem}: rows 1-2 WITHOUT, rows 3-4 WITH", fill=(255, 240, 138))
    for i in range(n):
        f = im.crop((i * W, 0, (i + 1) * W, H)).resize((W * S, H * S), Image.NEAREST)
        x = (i % PER_ROW) * (W + 2) * S
        y = 20 + (i // PER_ROW) * (H + 2) * S
        out.paste(f, (x, y))
    OUT.mkdir(parents=True, exist_ok=True)
    dst = OUT / f"{p.stem}_3x.png"
    out.save(dst)
    return dst


def main() -> None:
    names = sys.argv[1:]
    files = [SRC / f"{n}.png" for n in names] if names else sorted(SRC.glob("*.png"))
    for f in files:
        print(sheet(f))


if __name__ == "__main__":
    main()
