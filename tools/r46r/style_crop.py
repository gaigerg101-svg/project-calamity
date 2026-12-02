"""Run 46 lane R: the style image for the shaft's painted bands: a crop of OUR OWN kept Snow art (Run 45's shaft rock, art/arenas/snow/boss/arena_back.png),
never a mock-up, never the film. Writes the crop beside the scratch path given.

  python tools/r46r/style_crop.py <out.png> [x y w h]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    out = Path(sys.argv[1])
    box = [int(v) for v in sys.argv[2:6]] if len(sys.argv) >= 6 else [280, 60, 400, 336]
    src = Image.open(ROOT / "art" / "arenas" / "snow" / "boss" / "arena_back.png").convert("RGBA")
    x, y, w, h = box
    src.crop((x, y, x + w, y + h)).save(out)
    print(f"style crop {box} -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
