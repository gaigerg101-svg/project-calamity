#!/usr/bin/env python3
"""Run 19 lane C: the Cloister's walkway, richer (GG's 04: "the walkway arches below are flat grey with no texture or light"; "a
mismatched strip runs along the bottom edge"). The deck tile (art/arenas/ledge/pieces/deck.png) keeps its 9 px slab with the moonlit lip
(the walk line, the Lip's and the steps' stone read it too), and under it one bay of the arcade from a PixelLab TEXT-ONLY generation
(pl19_arch_bay_7: a pointed arch with voussoirs and a keystone, ashlar spandrels lit from the upper left, moss in the joints, a carved
frieze; docs/pixellab_log_r19.md), its 1 px frame and the rain specks it drew in the void removed, snapped to the palette. Under the
arch the piers go on down into the dark in three hard value steps to ink, so the screen's bottom is the walkway's own shadow, never a
strip of something else. 58 px wide (4 to a 232 px section, no arch cut at a section's edge), 132 px tall.
    python tools/r19/cloister_r19.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r18"))
import kit  # noqa: E402

ROOT = kit.ROOT
OUT = ROOT / "art/arenas/ledge/pieces/deck.png"
SRC = "pl19_arch_bay_7"
W = 58
SLAB = 9
H = 132


def bay() -> Image.Image:
    im = kit.load_piece(SRC).copy()
    px = im.load()
    w, h = im.size
    # the frame: the outer columns and rows take their inner neighbour
    for y in range(h):
        px[0, y] = px[1, y]
        px[w - 1, y] = px[w - 2, y]
    for x in range(w):
        px[x, h - 1] = px[x, h - 2]
    # the rain specks it drew in the void under the arch: a light bluish pixel with a dark neighbourhood goes to the void's colour
    void = (4, 10, 25, 255)
    for y in range(1, h - 1):
        for x in range(2, w - 2):
            r, g, b, a = px[x, y]
            if b > r + 25 and (r + g + b) / 3 > 50:
                nb = [px[x + dx, y + dy] for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-2, 0), (2, 0))]
                dark = sum(1 for q in nb if (q[0] + q[1] + q[2]) / 3 < 30)
                if dark >= 3:
                    px[x, y] = void
    return kit.snap(im, gain=0.86)  # a step under the deck slab and the fighters: the arcade is under the play line


def main() -> None:
    old = Image.open(OUT).convert("RGBA")
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.paste(old.crop((0, 0, W, SLAB)), (0, 0))  # the slab and its lip: unchanged (the walk line)
    b = bay()
    body = b.crop((0, 5, W, b.height))  # under its own top slab band: the frieze, the spandrels, the arch, the piers
    out.paste(body, (0, SLAB))
    y0 = SLAB + body.height
    # the piers go on down into the dark: the bay's last 6 rows repeated, darker in three hard steps, then ink
    tail = body.crop((0, body.height - 6, W, body.height))
    steps = [(0.72, 14), (0.5, 14), (0.32, 12)]
    y = y0
    for k, rows in steps:
        dim = kit.snap(tail, gain=k)
        for yy in range(rows):
            out.paste(dim.crop((0, yy % 6, W, yy % 6 + 1)), (0, y))
            y += 1
            if y >= H:
                break
    ink = kit.c("ink")
    for yy in range(y, H):
        for x in range(W):
            out.putpixel((x, yy), ink)
    out.save(OUT)
    kit.record(OUT, "tools/r19/cloister_r19.py", [SRC, "the Run 18 deck slab (code)"])
    print("wrote", OUT, out.size)


RUBBLE = {"rubble_a": "pl19_rubble_5", "rubble_b": "pl19_rubble_1", "rubble_c": "pl19_rubble_13", "rubble_d": "pl19_rubble_9"}


def rubble() -> None:
    """The thrown stones on the Lip and the rubble steps (and the opening's broken masonry): PixelLab text-only rubble piles, trimmed,
    a step darker than the deck's lit lip (they lie in the walkway's light, under the fighters' values), snapped to the palette."""
    for out, src in RUBBLE.items():
        im = kit.load_piece(src, keep_largest=False)
        bb = im.getbbox()
        im = kit.snap(im.crop(bb), gain=0.82)
        p = ROOT / ("art/arenas/ledge/pieces/%s.png" % out)
        im.save(p)
        kit.record(p, "tools/r19/cloister_r19.py", [src])
        print("wrote", p, im.size)


BLOCKS = [(0, 6), (13, 1), (24, 3), (16, 11)]  # pairs of pl19_block_* candidates: one stone low left, one high right


def blocks() -> None:
    """The falling footholds' solid BLOCK (48 x 48 of collision; GG's 03: "grey hexagon blobs with dot stipple read as placeholders"):
    two PixelLab text-only carved masonry blocks clumped (one low on the left, the other mirrored, high on the right, overlapping), so the
    48 px box reads as broken masonry with its corners mostly filled. Four variants. Snapped, a step under the fighters."""
    d = ROOT / "art/arenas/opening/pieces"
    d.mkdir(parents=True, exist_ok=True)
    for k, (a, b) in enumerate(BLOCKS):
        pa = kit.load_piece("pl19_block_%d" % a)
        pb = kit.load_piece("pl19_block_%d" % b).transpose(Image.FLIP_LEFT_RIGHT)
        pa = pa.crop(pa.getbbox())
        pb = pb.crop(pb.getbbox())
        out = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        out.alpha_composite(pb, (48 - pb.width, 0))
        out.alpha_composite(pa, (0, 48 - pa.height))
        out = kit.snap(out, gain=0.85)
        p = d / ("block_%d.png" % k)
        out.save(p)
        kit.record(p, "tools/r19/cloister_r19.py", ["pl19_block_%d" % a, "pl19_block_%d" % b])
        print("wrote", p)


if __name__ == "__main__":
    main()
    rubble()
    blocks()
