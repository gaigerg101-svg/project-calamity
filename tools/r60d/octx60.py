"""Run 60 lane D: in-context canvases for builder O's opening art (the lead's (c), O's list 02:33): a transparent source the size of the piece and
a context crop of O's in-game still around it (up to 3x the source, PixelLab's limit), the source's place in it as the bounding box.
python tools/r60d/octx60.py -> tools/r60d/src/opening/src_<name>.png, ctx_<name>.png, and the boxes printed"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

O = Path("C:/Users/gaige/calamity-demo-3-r60o/proofs/r60/o/for_d")
OUT = Path(__file__).resolve().parent / "src/opening"


def ctx(name: str, still: str, box: tuple[int, int, int, int]) -> None:
    im = Image.open(O / still).convert("RGBA")
    x0, y0, w, h = box
    cw, ch = min(3 * w, im.width), min(3 * h, im.height)
    cx0 = max(0, min(im.width - cw, x0 - (cw - w) // 2))
    cy0 = max(0, min(im.height - ch, y0 - (ch - h) // 2))
    im.crop((cx0, cy0, cx0 + cw, cy0 + ch)).save(OUT / f"ctx_{name}.png")
    Image.new("RGBA", (w, h), (0, 0, 0, 0)).save(OUT / f"src_{name}.png")
    print(name, "src", (w, h), "ctx", (cw, ch), "bbox", (x0 - cx0, y0 - cy0))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ctx("ring", "t0066_story-training.jpg", (492, 280, 96, 40))
    ctx("pit", "t0086_story-training.jpg", (200, 306, 256, 48))
