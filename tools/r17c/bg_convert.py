#!/usr/bin/env python3
"""Run 17 lane C: turn a picture (GG's mock-ups, a PixelLab result, a CC0 piece) into native-size pixel art in the game's colours.

Steps, all in whole pixels:
  1. crop      a box of the source (source px)
  2. resize    to an exact size: BOX average (kills the mock-ups' fake, mixed-size pixels), never nearest on a painterly source
  3. grade     a value curve: `lift` and `gain` squeeze the picture's light into the band the layer may use (behind the fighters nothing
               lighter than `lavender`; danger and parry gold never appear: they are not in the palette subset)
  4. snap      to the background subset of art/palette.json with a light 4x4 ordered (Bayer) dither: `dither` is the spread in RGB units
               (0 = no dither; 10-16 = light); the pattern is on the layer's own px, so it never crawls
  5. clean     isolated single pixels (all 4 neighbours one other colour) take that colour: crisp edges, no AI speckle
  6. mask      optional: a mask PNG (white = keep) or a list of rects; alpha is 0 or 255

    python tools/r17c/bg_convert.py SRC OUT --crop 0 0 1335 620 --size 768 400 --gain 0.8 --dither 12

Library use: `convert(img, size, ...)` returns an RGBA PIL image.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BAYER4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## The background subset: the cold stone and sky ramps (gate, dream, belltower, yard), the master darks, dim wine and dim amber (world Ichor).
## Never ferrum_3+, danger, gold, sagitta, the bright arcanum, white: those belong to attacks, the parry and the hero.
BG_NAMES_EXCLUDE = ("ferrum_3", "ferrum_4", "danger", "ichor_2", "ichor_3", "ichor_4", "mercy", "sagitta", "white", "arcanum_3", "arcanum_4",
                    "umbra_2", "umbra_3", "umbra_4", "skin", "hero_", "hunger_4", "hunger_3", "enemy_", "ink_blue", "golem_gold",
                    "golem_ivory", "desire_ivory", "desire_gold", "hollow_", "bone_tan")


def palette_all() -> dict[str, tuple[int, int, int]]:
    data = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    out: dict[str, tuple[int, int, int]] = {}

    def walk(o: object) -> None:
        if isinstance(o, dict):
            if "name" in o and "hex" in o:
                h = str(o["hex"]).lstrip("#")
                out[str(o["name"])] = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    walk(data)
    return out


def luma(c: tuple[int, int, int]) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def bg_palette(max_luma: float = 999.0, allow: tuple[str, ...] = ()) -> list[tuple[int, int, int]]:
    pal = palette_all()
    keep: list[tuple[int, int, int]] = []
    for name, rgb in pal.items():
        if name not in allow and any(name.startswith(x) for x in BG_NAMES_EXCLUDE):
            continue
        if luma(rgb) > max_luma and name not in allow:
            continue
        if rgb not in keep:
            keep.append(rgb)
    return keep


LAVENDER = (0x76, 0x6C, 0x98)


def _nearest(c: tuple[float, float, float], pal: list[tuple[int, int, int]], cache: dict) -> tuple[int, int, int]:
    key = (int(c[0]) >> 2, int(c[1]) >> 2, int(c[2]) >> 2)
    if key in cache:
        return cache[key]
    best = pal[0]
    bd = 1e18
    for p in pal:
        # weighted RGB distance (redmean): keeps hue better than plain RGB on dark purples
        rm = (c[0] + p[0]) * 0.5
        dr, dg, db = c[0] - p[0], c[1] - p[1], c[2] - p[2]
        d = (2 + rm / 256) * dr * dr + 4 * dg * dg + (2 + (255 - rm) / 256) * db * db
        if d < bd:
            bd = d
            best = p
    cache[key] = best
    return best


def convert(img: Image.Image, size: tuple[int, int], gain: float = 1.0, lift: float = 0.0, sat: float = 1.0, dither: float = 12.0,
            pal: list[tuple[int, int, int]] | None = None, clean: bool = True, pal_top: list[tuple[int, int, int]] | None = None,
            split_y: int = 0) -> Image.Image:
    """`pal_top` (optional) is used for the rows above `split_y`: high up, over the fighters' band, a plate may be a step lighter."""
    src = img.convert("RGBA").resize(size, Image.BOX)
    if pal is None:
        pal = bg_palette(luma(LAVENDER) + 1.0)
    w, h = size
    px = src.load()
    out = Image.new("RGBA", size)
    op = out.load()
    cache: dict = {}
    cache_top: dict = {}
    for y in range(h):
        row_pal = pal_top if (pal_top is not None and y < split_y) else pal
        row_cache = cache_top if (pal_top is not None and y < split_y) else cache
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                op[x, y] = (0, 0, 0, 0)
                continue
            l = luma((r, g, b))
            rr = l + (r - l) * sat
            gg = l + (g - l) * sat
            bb = l + (b - l) * sat
            rr = rr * gain + lift
            gg = gg * gain + lift
            bb = bb * gain + lift
            t = (BAYER4[(y % 4) * 4 + (x % 4)] / 16.0 - 0.5) * dither
            c = _nearest((max(0.0, min(255.0, rr + t)), max(0.0, min(255.0, gg + t)), max(0.0, min(255.0, bb + t))), row_pal, row_cache)
            op[x, y] = (c[0], c[1], c[2], 255)
    if clean:
        _clean(out)
    return out


def _clean(im: Image.Image) -> None:
    w, h = im.size
    p = im.load()
    src = im.copy().load()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            c = src[x, y]
            n = [src[x - 1, y], src[x + 1, y], src[x, y - 1], src[x, y + 1]]
            if n[0] == n[1] == n[2] == n[3] and n[0] != c:
                p[x, y] = n[0]


def apply_mask(im: Image.Image, mask: Image.Image) -> Image.Image:
    m = mask.convert("L").resize(im.size, Image.NEAREST)
    out = im.copy()
    op = out.load()
    mp = m.load()
    for y in range(im.height):
        for x in range(im.width):
            if mp[x, y] < 128:
                op[x, y] = (0, 0, 0, 0)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("--crop", type=int, nargs=4)
    ap.add_argument("--size", type=int, nargs=2, required=True)
    ap.add_argument("--gain", type=float, default=1.0)
    ap.add_argument("--lift", type=float, default=0.0)
    ap.add_argument("--sat", type=float, default=1.0)
    ap.add_argument("--dither", type=float, default=12.0)
    ap.add_argument("--mask")
    ap.add_argument("--max-luma", type=float, default=luma(LAVENDER) + 1.0)
    a = ap.parse_args()
    img = Image.open(a.src)
    if a.crop:
        img = img.crop(tuple(a.crop))
    out = convert(img, tuple(a.size), a.gain, a.lift, a.sat, a.dither, bg_palette(a.max_luma))
    if a.mask:
        out = apply_mask(out, Image.open(a.mask))
    out.save(a.out)
    print(a.out, out.size)


if __name__ == "__main__":
    main()
