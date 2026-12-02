"""Run 49 R: a contact sheet of a rig clip (crop, scale k, cols). python tools/r49r/contact.py <clip> <out.png> [k] [cols] [frames a,b,c]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> None:
    name, out = sys.argv[1], sys.argv[2]
    k = int(sys.argv[3]) if len(sys.argv) > 3 else 2
    cols = int(sys.argv[4]) if len(sys.argv) > 4 else 6
    src = ROOT / f"tools/r49r/staged/{name}.png"
    a = Image.open(src if src.exists() else ROOT / f"assets/bosses/rimefang_r49/{name}.png").convert("RGBA")
    n = a.width // 256
    idx = [int(v) for v in sys.argv[5].split(",")] if len(sys.argv) > 5 else list(range(n))
    cells = []
    for i in idx:
        f = a.crop((i * 256 + 20, 25, i * 256 + 256, 152))
        bg = Image.new("RGBA", f.size, (60, 70, 100, 255))
        bg.alpha_composite(f)
        cells.append(bg.resize((f.width * k, f.height * k), Image.NEAREST))
    w, h = cells[0].size
    rows = (len(cells) + cols - 1) // cols
    im = Image.new("RGB", (w * cols, h * rows), (60, 70, 100))
    for j, c in enumerate(cells):
        im.paste(c.convert("RGB"), ((j % cols) * w, (j // cols) * h))
    im.save(out)
    print(out, im.size)


if __name__ == "__main__":
    main()
