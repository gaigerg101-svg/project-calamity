#!/usr/bin/env python3
"""Run 17 lane C: the ONE far sky of the finale (`art/arenas/shared/s<N>/far.png`, 1064 x 496; FINALE_WORLD.md 3, ArenaStack.SHARED_SIZE),
from GG's mock-up 04 (the dusk storm over the sea of cloud, the far spires and the aqueduct, the dead god's ribcage dome on the horizon).

The contract (ARENA_BRIEF section 1): horizon 300 px down, the god 880 px across; the left 160 px are never seen (keep them plain).
  s0  the storm; the god hidden in thicker cloud          (the Hall through its window and breach, Cloister s0, Fall s0)
  s1  the god stands on the horizon against a lit band     (Cloister s1, Fall s1)
  s2  the storm torn open round the god, never bright      (Cloister s2, s3)
  s3  dawn: rose and peach on the horizon                  (Fall s2, s3; the game draws the sun)

    python tools/r17c/sky_art.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bg_convert as bc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art/arenas/shared"
W, H = 1064, 496
HORIZON = 300
GOD_X = 880


def hexrgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _tile(src: Image.Image, w: int, h: int) -> Image.Image:
    """`src` repeated across `w`, mirrored every other time (no seam), resampled to `h` tall."""
    src = src.resize((src.width, h), Image.BICUBIC)
    out = Image.new("RGB", (w, h))
    x = 0
    flip = False
    while x < w:
        out.paste(src.transpose(Image.FLIP_LEFT_RIGHT) if flip else src, (x, 0))
        x += src.width
        flip = not flip
    return out


def _feather(size: tuple[int, int], ex: int, ey: int, top_only: bool = False) -> Image.Image:
    mask = Image.new("L", size, 0)
    mp = mask.load()
    w, h = size
    for y in range(h):
        for x in range(w):
            fx = min(x, w - 1 - x) / ex if ex else 1.0
            fy = (y / ey if ey else 1.0) if top_only else (min(y, h - 1 - y) / ey if ey else 1.0)
            mp[x, y] = int(255 * max(0.0, min(1.0, fx, fy)))
    return mask


def cloud_sea(pic: Image.Image, seed: int) -> None:
    """The sea of cloud under the horizon, drawn as pixel art (not converted): five banks of round cloud tops, the far ones small, flat
    and lighter (in the haze), the near ones big and darker, each with a lit top rim. Painted onto `pic` (full colour; the palette snap
    keeps these exact colours)."""
    import math
    import random
    rng = random.Random(seed)
    p = pic.load()
    rows = [  # (top y of the bank's tops, bump radius range, body colour, rim colour)
        # self-critique (next to 16/18): grey banks read as smoke; 16's sea of cloud is violet: the dream ramp
        (HORIZON + 2, (5, 10), "#685b94", "#766c98"),
        (HORIZON + 20, (8, 16), "#50467f", "#685b94"),
        (HORIZON + 46, (12, 22), "#50467f", "#685b94"),
        (HORIZON + 86, (16, 30), "#3b3368", "#50467f"),
        (HORIZON + 140, (22, 40), "#2a2450", "#3b3368"),
    ]
    for (ty, (r0, r1), body, rim) in rows:
        bc_ = hexrgb(body)
        rc = hexrgb(rim)
        top = [ty + r1 + r0] * W  # a base line under the bumps: every column of the bank is covered
        x = -r1
        while x < W + r1:
            r = rng.randint(r0, r1)
            cy = ty + rng.randint(0, r0) + r
            for xx in range(max(0, x - r), min(W, x + r + 1)):
                yy = cy - int(math.sqrt(max(0, r * r - (xx - x) ** 2)))
                top[xx] = min(top[xx], yy)
            x += rng.randint(r, r * 2)
        for xx in range(W):
            for yy in range(max(0, top[xx]), H):
                p[xx, yy] = rc if yy - top[xx] < 2 else bc_


def base_picture() -> Image.Image:
    """The source, before the palette. Target: mock-up 04 (its dusk storm and the dead god's ribcage dome on a pink horizon).
    The storm is 04's cloud top resampled to the plate (soft and far, no repeats); a thin rose horizon line; the dome band from 04 on the
    contract's spot (x 880, horizon y 300), feathered; 04's far spires and aqueduct low on the west, feathered; the sea of cloud under the
    horizon drawn as pixel art in banks (cloud_sea).
    (Tried and dropped: 04 mirrored whole; 01's pieces tiled; PixelLab pixflux storm and sea (flat vector clouds, wrong style).)"""
    m = Image.open(MOCK / "04_phase2_cloister_100.png").convert("RGB")
    full = Image.new("RGB", (W, H))
    full.paste(m.crop((460, 0, 840, 120)).resize((W, HORIZON + 10), Image.BICUBIC), (0, 0))
    px = full.load()
    rose = hexrgb("#774a78")
    for y in range(HORIZON - 10, HORIZON + 4):
        k = max(0.0, 1.0 - abs(y - (HORIZON - 3)) / 7.0) * 0.7
        for x in range(W):
            r, g, b = px[x, y]
            px[x, y] = (int(r + (rose[0] - r) * k), int(g + (rose[1] - g) * k), int(b + (rose[2] - b) * k))
    spires = m.crop((440, 150, 640, 290))
    full.paste(spires, (330, HORIZON + 14 - spires.height), _feather(spires.size, 30, 22))
    dome = m.crop((520, 60, 830, 190))
    full.paste(dome, (GOD_X - (650 - 520), HORIZON - (178 - 60)), _feather(dome.size, 34, 22))
    cloud_sea(full, 4)
    return full


def hide_god(pic: Image.Image) -> Image.Image:
    """s0: thicker cloud where the god stands (a blurred copy of the cloud above it laid over the dome, darker)."""
    out = pic.copy()
    box = (GOD_X - 170, HORIZON - 140, GOD_X + 170, HORIZON + 10)
    region = out.crop(box).filter(ImageFilter.GaussianBlur(9))
    px = region.load()
    for y in range(region.height):
        for x in range(region.width):
            r, g, b = px[x, y]
            px[x, y] = (int(r * 0.9), int(g * 0.9), int(b * 0.95))
    mask = Image.new("L", region.size, 0)
    mp = mask.load()
    cx, cy = region.width / 2, region.height * 0.6
    for y in range(region.height):
        for x in range(region.width):
            d = ((x - cx) / (region.width / 2)) ** 2 + ((y - cy) / (region.height * 0.6)) ** 2
            mp[x, y] = int(255 * max(0.0, min(1.0, (1.0 - d) * 2.2)))
    out.paste(region, box, mask)
    return out


def tint(pic: Image.Image, mul: tuple[float, float, float], band: tuple[int, int] | None = None, add: tuple[int, int, int] = (0, 0, 0),
         band_k: float = 1.0) -> Image.Image:
    out = pic.copy()
    p = out.load()
    for y in range(out.height):
        k = 1.0
        if band is not None:
            k = max(0.0, 1.0 - abs(y - band[0]) / band[1]) * band_k
        for x in range(out.width):
            r, g, b = p[x, y]
            p[x, y] = (min(255, int(r * (1 + (mul[0] - 1) * k) + add[0] * k)), min(255, int(g * (1 + (mul[1] - 1) * k) + add[1] * k)),
                       min(255, int(b * (1 + (mul[2] - 1) * k) + add[2] * k)))
    return out


def save(img: Image.Image, n: int) -> None:
    d = OUT / f"s{n}"
    d.mkdir(parents=True, exist_ok=True)
    img.save(d / "far.png")
    print(d / "far.png", img.size)


def main() -> None:
    pic = base_picture()
    top = bc.bg_palette(150.0)
    pal = bc.bg_palette(bc.luma(bc.LAVENDER) + 1.0)

    def violet(p: Image.Image) -> Image.Image:
        # self-critique (next to 16/18): the storm read grey; GG's skies are violet: more blue and red, less green
        out = p.copy()
        px = out.load()
        for y in range(out.height):
            for x in range(out.width):
                r, g, b = px[x, y]
                px[x, y] = (min(255, int(r * 1.06 + 4)), int(g * 0.9), min(255, int(b * 1.14 + 6)))
        return out

    def conv(p: Image.Image, gain: float) -> Image.Image:
        return bc.convert(violet(p), (W, H), gain=gain, sat=1.1, dither=12, pal=pal, pal_top=top, split_y=HORIZON - 20)

    save(conv(hide_god(pic), 0.9), 0)
    save(conv(pic, 0.92), 1)
    # s2: the rent round the god: a red-violet lift in a band behind it, never brighter than yard_06
    rent = tint(pic, (1.08, 0.92, 1.03), (HORIZON - 110, 120), (10, 0, 6))  # self-critique: the first rent turned the whole Cloister purple
    save(conv(rent, 0.92), 2)
    # s3: dawn: rose and peach low, plum above, the cloud sea lit from under
    dawn = tint(pic, (1.2, 1.02, 0.92), (HORIZON, 140), (24, 10, 6))
    save(bc.convert(dawn, (W, H), gain=0.9, sat=1.0, dither=12, pal=bc.bg_palette(150.0)), 3)


if __name__ == "__main__":
    main()
