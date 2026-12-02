"""Run 62 D for H: the Headmaster's two death in-betweens (between cells 104 and 107 of assets/bosses/r59/headmaster.png, H's sheet).

python tools/r62d/hfall.py <ib1 png> <ib2 png>
  -> art/bosses/r62/headmaster_fall_1.png, _2.png (208x168, anchor (72,164), facing right, body only, NO rim: H's rig62h.py adds it)
  -> proofs/r62/d/hfall/seq_3x.png (104, 1, 2, 107 in a row) and seq_onion_3x.png (each over the one before, dimmed)
The PixelLab results are 136x72 crops of the cell at (12, 96). Every pixel is snapped to the colours of cells 104 + 107 without the
rim colour #7e8ab2 (H: "use the sheet's gown colours ... draw NO rim"); alpha 0/255.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HF = ROOT / "proofs/r62/d/hfall"
OUT = ROOT / "art/bosses/r62"
CELL = (208, 168)
CROP_AT = (12, 96)
RIM = (0x7E, 0x8A, 0xB2)


def palette() -> list[tuple[int, int, int]]:
    cols: set[tuple[int, int, int]] = set()
    for n in ("cell_104.png", "cell_107.png"):
        im = Image.open(HF / n).convert("RGBA")
        for r, g, b, a in im.get_flattened_data():
            if a == 255 and (r, g, b) != RIM:
                cols.add((r, g, b))
    return sorted(cols)


def snap(im: Image.Image, pal: list[tuple[int, int, int]]) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            k = (r, g, b)
            if k not in cache:
                cache[k] = min(pal, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
            px[x, y] = cache[k] + (255,)
    return im


def to_cell(crop: Image.Image) -> Image.Image:
    cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
    cell.alpha_composite(crop, CROP_AT)
    return cell


def main() -> None:
    pal = palette()
    OUT.mkdir(parents=True, exist_ok=True)
    cells = [Image.open(HF / "cell_104.png").convert("RGBA")]
    for n, src in enumerate(sys.argv[1:3], start=1):
        c = to_cell(snap(Image.open(src), pal))
        c.save(OUT / ("headmaster_fall_%d.png" % n))
        print(OUT / ("headmaster_fall_%d.png" % n), c.getbbox())
        cells.append(c)
    cells.append(Image.open(HF / "cell_107.png").convert("RGBA"))
    bg = (60, 56, 80, 255)
    row = Image.new("RGBA", (CELL[0] * len(cells), CELL[1]), bg)
    for i, c in enumerate(cells):
        row.alpha_composite(c, (i * CELL[0], 0))
    row.crop((0, 90, row.width, 168)).resize((row.width * 3, 78 * 3), Image.NEAREST).save(HF / "seq_3x.png")
    on = Image.new("RGBA", (CELL[0] * 3, CELL[1]), bg)
    for i in range(1, len(cells)):
        prev = cells[i - 1].copy()
        a = prev.getchannel("A").point(lambda v: 90 if v else 0)
        prev.putalpha(a)
        tile = Image.new("RGBA", CELL, bg)
        tile.alpha_composite(prev)
        tile.alpha_composite(cells[i])
        on.alpha_composite(tile, ((i - 1) * CELL[0], 0))
    on.crop((0, 90, on.width, 168)).resize((on.width * 3, 78 * 3), Image.NEAREST).save(HF / "seq_onion_3x.png")
    print(HF / "seq_3x.png")


if __name__ == "__main__":
    main()
