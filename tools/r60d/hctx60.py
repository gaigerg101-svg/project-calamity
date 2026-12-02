"""Run 60 lane D: in-context canvases for the hall's play layer (X5): a slice of the composed hall (tools/r60d/hall60.py's far + mid bands at a
camera x) with the piece's box masked, so PixelLab draws the floor and the balconies IN the hall's own light and style.
python tools/r60d/hctx60.py -> tools/r60d/src/hall/ctx_<name>.png + ctx_<name>_mask.png"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hall60  # noqa: E402

SRC = hall60.SRC


def ctx(name: str, cam: int, wx0: int, wy0: int, w: int, h: int, box: tuple[int, int, int, int]) -> None:
    """The world rect (wx0, wy0, w, h) seen with the camera's left edge at `cam`; `box` (world x0, y0, x1, y1) is masked white."""
    L = hall60.layers()
    L["play"] = []
    L["fg"] = []
    v = hall60.view(L, cam)
    sx, sy = wx0 - cam, wy0
    c = v.crop((sx, sy, sx + w, sy + h)).convert("RGBA")
    m = Image.new("RGB", (w, h), (0, 0, 0))
    m.paste((255, 255, 255), (box[0] - wx0, box[1] - wy0, box[2] - wx0, box[3] - wy0))
    c.save(SRC / f"ctx_{name}.png")
    m.save(SRC / f"ctx_{name}_mask.png")
    print(name, c.size)


if __name__ == "__main__":
    ctx("floor", 300, 500, 232, 256, 128, (500, 296, 756, 360))
    ctx("gal_a", 300, 402, 172, 256, 128, (440, 186, 620, 300))
    ctx("gal_b", 900, 1052, 172, 256, 128, (1100, 186, 1260, 300))


def piece_ctx(name: str, cam: int, sx0: int, sy0: int, sw: int, sh: int) -> None:
    """A transparent source (sw x sh, all masked) placed at world (sx0, sy0) inside a context slice up to 3x its size (the hall around it)."""
    L = hall60.layers()
    L["fg"] = []
    L["play"] = [p for p in L["play"] if p[1] == 0]  # the floor only: no other piece
    v = hall60.view(L, cam)
    cw, ch = sw * 3, min(sh * 3, 360 - (sy0 - sh))
    cx0, cy0 = sx0 - sw, sy0 - sh
    cy0 = max(0, cy0)
    ch = min(ch, 360 - cy0)
    c = Image.new("RGBA", (cw, ch), (0, 0, 0, 255))
    c.alpha_composite(v.crop((cx0 - cam, cy0, cx0 - cam + cw, cy0 + ch)).convert("RGBA"))
    c.save(SRC / f"ctxp_{name}.png")
    Image.new("RGBA", (sw, sh), (0, 0, 0, 0)).save(SRC / f"src_{name}.png")
    print(name, "context", c.size, "box at", sx0 - cx0, sy0 - cy0)
