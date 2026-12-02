"""Run 47 lane M: read Desire's r15 atlas (160x128 cells, 16 cols) and make contact sheets of clips.
  python tools/r47m/atlas.py sheet <clip>[,<clip>..] <out.png> [--scale=3] [--cols=8]
  python tools/r47m/atlas.py cell <idx> <out.png>
"""
from __future__ import annotations
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
R15 = ROOT / "assets/bosses/desire_r15"
META = json.loads((R15 / "desire.json").read_text(encoding="utf-8"))
CELL = tuple(META["cell"])
COLS = META["atlas_cols"]
_BODY = None
_GLOW = None


def body() -> Image.Image:
    global _BODY
    if _BODY is None:
        _BODY = Image.open(R15 / "desire.png").convert("RGBA")
    return _BODY


def glow() -> Image.Image:
    global _GLOW
    if _GLOW is None:
        _GLOW = Image.open(R15 / "desire_glow.png").convert("RGBA")
    return _GLOW


def cell(idx: int, sheet: Image.Image | None = None) -> Image.Image:
    sh = sheet or body()
    w, h = CELL
    return sh.crop(((idx % COLS) * w, (idx // COLS) * h, (idx % COLS) * w + w, (idx // COLS) * h + h))


def clip_runs(name: str) -> list[tuple[int, int, int]]:
    """(drawing, first tick, ticks held) runs of a clip's tick map."""
    t = META["animations"][name]["tick_to_frame"]
    runs: list[list[int]] = []
    for i, v in enumerate(t):
        if runs and runs[-1][0] == v:
            runs[-1][2] += 1
        else:
            runs.append([v, i, 1])
    return [tuple(r) for r in runs]


def sheet(items: list[tuple[str, int]], out: Path, scale: int = 3, cols: int = 8, bg=(38, 46, 74), with_glow: bool = True) -> None:
    w, h = CELL
    rows = (len(items) + cols - 1) // cols
    sh = Image.new("RGBA", (cols * w * scale, rows * (h * scale + 14)), bg + (255,))
    d = ImageDraw.Draw(sh)
    for n, (label, idx) in enumerate(items):
        im = cell(idx).copy()
        if with_glow:
            im.alpha_composite(cell(idx, glow()))
        im = im.resize((w * scale, h * scale), Image.NEAREST)
        x, y = (n % cols) * w * scale, (n // cols) * (h * scale + 14)
        sh.alpha_composite(im, (x, y + 14))
        d.text((x + 3, y + 1), label, fill=(255, 255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sh.convert("RGB").save(out)


if __name__ == "__main__":
    cmd = sys.argv[1]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[4:] if a.startswith("--"))
    if cmd == "sheet":
        items: list[tuple[str, int]] = []
        for c in sys.argv[2].split(","):
            for d, t0, n in clip_runs(c):
                items.append((f"{c[3:] if c.startswith('p3_') else c}:{d} t{t0}x{n}", d))
        sheet(items, Path(sys.argv[3]), int(opts.get("scale", 3)), int(opts.get("cols", 8)))
        print(len(items), "cells ->", sys.argv[3])
    elif cmd == "cell":
        cell(int(sys.argv[2])).save(sys.argv[3])
