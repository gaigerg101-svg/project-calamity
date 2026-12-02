"""Run 47 lane A: contact sheet of drawings of the TRUE atlas (and of a built extension): python tools/r47/view_true.py out.png 62,66,... [--scale=3] [--ext=DIR] [--cols=4]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import true_meter as TM  # noqa: E402

BG = (38, 46, 74)


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    ext = Path(o["ext"]) if "ext" in o else None
    sh = TM.Sheets(ext)
    idx = [int(v) for v in pos[1].split(",")]
    s = int(o.get("scale", 3))
    cols = int(o.get("cols", 4))
    names = sh.m["frame_names"] + ([f["filename"] for f in sh.x["frames"]] if sh.x else [])
    w, h = TM.CELL
    rows = (len(idx) + cols - 1) // cols
    out = Image.new("RGB", (cols * w * s, rows * (h * s + 12)), BG)
    d = ImageDraw.Draw(out)
    for k, i in enumerate(idx):
        x, y = (k % cols) * w * s, (k // cols) * (h * s + 12)
        im = Image.new("RGBA", TM.CELL, BG + (255,))
        im.alpha_composite(Image.fromarray(sh.cell(i)))
        out.paste(im.resize((w * s, h * s), Image.NEAREST).convert("RGB"), (x, y + 12))
        d.text((x + 2, y), f"#{i} {names[i]}", fill=(255, 255, 255))
    Path(pos[0]).parent.mkdir(parents=True, exist_ok=True)
    out.save(pos[0])
    print(out.size)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
