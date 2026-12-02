#!/usr/bin/env python3
"""Run 14 lane A: bakes the finale's background art at native size on art/palette.json colours (docs/design/FINALE.md 15.2, the value plan).
Big pieces are PixelLab drawings (assets/finale/src/pl_*.png, logged in docs/pixellab_log_r14a.md) painted in grey and coloured through a ramp;
walls, clouds, cliffs, towers' masses and the ground are drawn here. Alpha is 0 or 255. Run: python tools/r14/make_finale_art.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "finale" / "src"
OUT = ROOT / "assets" / "finale"


def hx(h: str) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


INK, NIGHT, DUSK, CLOTH, LAV, STEEL, WHITE = (hx(c) for c in ("0b0912", "1a1526", "2e2742", "4a4166", "766c98", "b5b4d0", "f8f2e0"))
GATE = [hx(c) for c in ("13121c", "1d1b29", "292636", "383345", "4b4357", "5f5465", "75646f")]
BELL = [hx(c) for c in ("0d1024", "131833", "1a2142", "222b54", "2c3764", "394572", "4a577f", "5e6a90", "767f9e", "8f8aa0", "a8949c", "b8957e", "cf9d68", "e6c28a")]
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0


def bayer(w: int, h: int) -> np.ndarray:
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def tnoise(w: int, h: int, seed: int, kx: int = 5, ky: int = 9, n: int = 28) -> np.ndarray:
    """Tileable noise, 0..1: a sum of sines with whole wave numbers."""
    r = random.Random(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    a = np.zeros((h, w), dtype=np.float32)
    for _ in range(n):
        fx, fy = r.randint(0, kx), r.randint(1, ky)
        amp = 1.0 / (1.0 + fx + fy * 0.5)
        a += amp * np.sin(2 * math.pi * (fx * x / w * r.choice((-1, 1)) + fy * y / h) + r.random() * 6.283)
    a -= a.min()
    return a / a.max()


def ramp_img(v: np.ndarray, ramp: list, alpha: np.ndarray | None = None, dither: float = 0.0) -> Image.Image:
    """v 0..1 -> ramp colours (flat steps; `dither` adds an ordered pattern between steps)."""
    h, w = v.shape
    f = np.clip(v, 0, 0.9999) * len(ramp)
    if dither > 0:
        f = f + (bayer(w, h) - 0.5) * dither
    idx = np.clip(f.astype(np.int32), 0, len(ramp) - 1)
    out = np.array(ramp, dtype=np.uint8)[idx]
    if alpha is not None:
        out[..., 3] = np.where(alpha, 255, 0)
    return Image.fromarray(out, "RGBA")


def grey_to_ramp(im: Image.Image, ramp: list, lo: float = 3, hi: float = 97, gamma: float = 1.0) -> Image.Image:
    a = np.array(im.convert("RGBA")).astype(np.float32)
    lum = a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114
    op = a[..., 3] >= 128
    if op.sum() == 0:
        return im
    p0, p1 = np.percentile(lum[op], lo), np.percentile(lum[op], hi)
    v = np.clip((lum - p0) / max(p1 - p0, 1.0), 0, 1) ** gamma
    return ramp_img(v, ramp, op)


def nearest_pal(im: Image.Image, pal: list) -> Image.Image:
    a = np.array(im.convert("RGBA")).astype(np.int32)
    p = np.array(pal, dtype=np.int32)[:, :3]
    d = ((a[..., None, :3] - p[None, None]) ** 2).sum(-1)
    out = np.array(pal, dtype=np.uint8)[d.argmin(-1)]
    out[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    return Image.fromarray(out, "RGBA")


def bank(w: int, h: int, seed: int, cols: list) -> Image.Image:
    """One cloud bank: a long shape with a flat underside and a billowed top (a row of circles cut along a base line).
    cols = [top light, body, underside dark, the underside's edge (what the light from the horizon catches)]."""
    r = random.Random(seed)
    base = h - 3
    top = np.full(w, base, dtype=np.float32)
    x = 0.0
    while x < w:
        k = math.sin(math.pi * min(max(x / w, 0.0), 1.0)) ** 0.7  # tallest in the middle, tapering to both ends
        rad = max(3.0, (h - 6) * k * r.uniform(0.32, 0.6))
        cy = base - rad * r.uniform(0.75, 1.0) * (0.6 + 0.4 * k) - (h - 6) * 0.35 * k * r.random()
        xs = np.arange(w, dtype=np.float32)
        dx = xs - x
        inside = np.abs(dx) < rad
        ytop = cy - np.sqrt(np.maximum(rad * rad - dx * dx, 0.0))
        top = np.where(inside, np.minimum(top, ytop), top)
        x += rad * r.uniform(0.5, 1.1)
    yy = np.arange(h, dtype=np.float32)[:, None]
    alpha = (yy >= top[None, :]) & (yy <= base) & (top[None, :] < base - 1)
    v = (yy - top[None, :]) / np.maximum(base - top[None, :], 1.0)
    idx = np.where(yy - top[None, :] < 3 + (h // 24), 0, np.where(v < 0.62, 1, 2))
    idx = np.where(yy >= base - 1, 3, idx)
    out = np.array(cols, dtype=np.uint8)[idx]
    out[..., 3] = np.where(alpha, 255, 0)
    return Image.fromarray(out, "RGBA")


def paste_wrap(im: Image.Image, piece: Image.Image, x: int, y: int) -> None:
    """Pastes `piece` so the layer tiles in both directions."""
    for ox in (0, -im.width, im.width):
        for oy in (0, -im.height, im.height):
            im.alpha_composite(piece, (x + ox, y + oy)) if -piece.width < x + ox < im.width and -piece.height < y + oy < im.height else None


def bank_layer(w: int, h: int, seed: int, n: int, wr: tuple, hr: tuple, cols: list) -> Image.Image:
    r = random.Random(seed)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for i in range(n):
        bw, bh = r.randint(*wr), r.randint(*hr)
        y = int(h * (i + r.uniform(0.15, 0.85)) / n) - bh // 2
        paste_wrap(im, bank(bw, bh, seed * 100 + i, cols), r.randint(0, w), y)
    return im


def streaks(v: np.ndarray, seed: int, n: int, amount: float) -> np.ndarray:
    """Far clouds baked into a sky gradient: thin pale horizontal streaks."""
    r = random.Random(seed)
    h, w = v.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for _ in range(n):
        cx, cy = r.randint(0, w), r.randint(int(h * 0.08), int(h * 0.8))
        rx, ry = r.randint(60, 190), r.randint(2, 5)
        d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
        v = v + np.clip(1 - d, 0, 1) * amount
    return v


def src(name: str) -> Image.Image:
    return Image.open(SRC / f"pl_{name}.png").convert("RGBA")


def save(im: Image.Image, name: str) -> None:
    a = np.array(im)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    Image.fromarray(a, "RGBA").save(OUT / name)
    print(name, im.size)


# ---------------------------------------------------------------- the Chamber
def chamber_wall() -> None:
    w, h = 368, 240
    im = Image.new("RGBA", (w, h), GATE[1])
    d = ImageDraw.Draw(im)
    r = random.Random(14)
    for row in range(0, h, 16):  # ashlar: joints one step down, a few stones one step up (never in the play band)
        off = 16 if (row // 16) % 2 else 0
        d.line([(0, row), (w, row)], fill=GATE[0])
        for x in range(-off, w, 32):
            d.line([(x, row), (x, row + 15)], fill=GATE[0])
            if row < 160 and r.random() < 0.22:
                d.rectangle([x + 1, row + 1, x + 31, row + 15], fill=GATE[2])
            elif r.random() < 0.18:
                d.rectangle([x + 1, row + 1, x + 31, row + 15], fill=(0x19, 0x17, 0x24, 255) if False else GATE[1])
                d.line([(x + 3, row + 14), (x + 28, row + 14)], fill=GATE[0])
    d.rectangle([0, 174, w, 177], fill=GATE[2])  # the dado rail; below it the play band stays flat and dark
    d.line([(0, 178), (w, 178)], fill=GATE[0])
    for x in range(0, w, 46):
        d.rectangle([x + 4, 186, x + 40, 232], outline=GATE[0])
    # the window's recess, then the window (PixelLab, snapped to the palette)
    win = nearest_pal(src("window"), [INK, NIGHT, DUSK, hx("2e2273"), hx("5b47c9"), CLOTH, LAV, hx("4e1030"), hx("9a1d3c"), hx("8f80f0"), STEEL])
    wx, wy = 184 - 36, 8
    d.rectangle([wx - 6, wy + 30, wx + 77, wy + 164], fill=GATE[0])
    d.pieslice([wx - 6, wy - 6, wx + 77, wy + 84], 180, 360, fill=GATE[0])
    im.alpha_composite(win, (wx, wy))
    col = grey_to_ramp(src("column"), [GATE[0], GATE[1], GATE[2], GATE[3], GATE[4]], gamma=1.25)
    ca = np.array(col)
    ca[190:, :, :3] = np.minimum(ca[190:, :, :3], np.array(GATE[2][:3]))  # the play band: nothing brighter than his coat
    col = Image.fromarray(ca, "RGBA")
    props = Image.new("RGBA", (w, h), (0, 0, 0, 0))  # columns, organ and statue stand IN FRONT of the wall: the cracks are drawn between
    wall_only = im
    im = props
    d = ImageDraw.Draw(im)
    for cx in (120, 248):
        im.alpha_composite(col, (cx - 20, 0))
    organ = grey_to_ramp(src("organ"), [GATE[0], GATE[1], GATE[2], GATE[3], hx("394572")], gamma=1.2)
    oa = np.array(organ)
    oa[94:, :, :3] = np.minimum(oa[94:, :, :3], np.array(GATE[2][:3]))
    im.alpha_composite(Image.fromarray(oa, "RGBA"), (2, 96))
    st = np.array(src("statue"))
    st[:26, :, 3] = 0  # broken: the head and the tops of the wings are gone
    st[:60, 40:, 3] = 0  # ... and one wing
    for y in range(26, 34):  # a jagged break
        for x in range(64):
            if (x * 7 + y * 3) % 5 < (34 - y) // 2:
                st[y, x, 3] = 0
    statue = grey_to_ramp(Image.fromarray(st, "RGBA"), [GATE[0], GATE[1], GATE[2], GATE[3]], gamma=1.3)
    im.alpha_composite(statue.transpose(Image.FLIP_LEFT_RIGHT), (272, 128))
    d.polygon([(250, 240), (258, 232), (272, 236), (278, 240)], fill=GATE[2])  # its fallen wing, on the floor
    d.line([(258, 232), (272, 236)], fill=GATE[3])
    save(wall_only, "chamber_wall.png")
    save(props, "chamber_props.png")
    # banners (two frames: hanging, blown inward) and the door slab
    for f, lean in ((0, 0), (1, 14)):
        b = Image.new("RGBA", (40, 96), (0, 0, 0, 0))
        bd = ImageDraw.Draw(b)
        for y in range(0, 90):
            k = y / 90.0
            x0 = 2 + int(lean * k * k) + (int(math.sin(y / 9.0) * 2) if f else 0)
            wd = 20 - (0 if y < 78 else (y - 78))
            if wd > 0:
                bd.line([(x0 + (20 - wd) // 2, y), (x0 + (20 - wd) // 2 + wd, y)], fill=hx("4e1030") if 4 < (x0 % 1 + y) else NIGHT)
                bd.point((x0, y), fill=NIGHT)
                bd.point((x0 + 20, y), fill=NIGHT)
                if 30 < y < 50 and wd == 20:
                    bd.line([(x0 + 8, y), (x0 + 12, y)], fill=hx("9a1d3c") if abs(y - 40) < 6 else hx("4e1030"))
        bd.line([(0, 0), (24, 0)], fill=GATE[4])
        save(b, f"banner_{f}.png")
    slab = Image.new("RGBA", (24, 80), GATE[2])
    sd = ImageDraw.Draw(slab)
    sd.rectangle([0, 0, 23, 79], outline=GATE[0])
    for y in range(8, 80, 18):
        sd.line([(2, y), (21, y)], fill=GATE[0])
        sd.line([(2, y + 1), (21, y + 1)], fill=GATE[3])
    sd.rectangle([9, 30, 14, 50], fill=GATE[0])
    save(slab, "door_slab.png")


def chamber_floor() -> None:
    w, h = 368, 32
    n = tnoise(w, h, 5, 7, 3)
    v = np.full((h, w), 0.3, dtype=np.float32) + (n - 0.5) * 0.25
    im = ramp_img(v, [GATE[0], GATE[1], GATE[2]])
    d = ImageDraw.Draw(im)
    d.line([(0, 0), (w, 0)], fill=GATE[4])
    d.line([(0, 1), (w, 1)], fill=GATE[3])
    r = random.Random(3)
    for x in range(0, w, 46):
        d.line([(x, 2), (x - 6, h)], fill=GATE[0])
    for _ in range(9):  # cracks in the polished marble
        x, y = r.randint(10, w - 10), 2
        for _s in range(r.randint(4, 9)):
            nx, ny = x + r.randint(-5, 5), y + r.randint(1, 3)
            d.line([(x, y), (nx, ny)], fill=INK)
            x, y = nx, ny
    save(im, "chamber_floor.png")


def chamber_frame() -> None:
    """Everything outside the play space, 16 px past every screen edge: carved piers, dark aisles, and the foreground arches (the darkest shapes)."""
    W, H = 672, 392
    ox, oy = 8, 12  # image (0,0) is world (-8,-12)
    for broken in (False, True):
        im = Image.new("RGBA", (W, H), GATE[0])
        d = ImageDraw.Draw(im)
        x0, x1, y0, y1 = 144 + ox, 512 + ox, 64 + oy, 304 + oy
        # the vault over the room
        for i, c in enumerate((GATE[1], GATE[2], GATE[1])):
            d.rectangle([x0 - 32, y0 - 30 + i * 10, x1 + 32, y0 - 21 + i * 10], fill=c)
        for x in range(x0 - 32, x1 + 32, 23):
            d.line([(x, y0 - 30), (x + 8, y0 - 1)], fill=GATE[0])
        d.line([(x0 - 32, y0 - 1), (x1 + 32, y0 - 1)], fill=GATE[3])
        d.rectangle([x0 - 32, 0, x1 + 32, y0 - 31], fill=GATE[0])
        for cx in range(x0 - 20, x1 + 40, 92):  # rib arches fading up into the dark
            d.arc([cx - 46, y0 - 60, cx + 46, y0 + 20], 180, 360, fill=GATE[1])
        # the piers that are the room's side walls
        for px in (x0 - 32, x1):
            d.rectangle([px, y0 - 30, px + 31, y1 + 60], fill=GATE[2])
            for fx in (4, 11, 18, 25):
                d.line([(px + fx, y0 + 12), (px + fx, y1 - 14)], fill=GATE[1])
                d.line([(px + fx + 1, y0 + 12), (px + fx + 1, y1 - 14)], fill=GATE[3])
            d.rectangle([px - 2, y0, px + 33, y0 + 9], fill=GATE[3])
            d.line([(px - 2, y0 + 10), (px + 33, y0 + 10)], fill=GATE[0])
            d.rectangle([px - 2, y1 - 12, px + 33, y1], fill=GATE[3])
            d.line([(px, y0 - 30), (px, y1)], fill=GATE[0])
            d.line([(px + 31, y0 - 30), (px + 31, y1)], fill=GATE[0])
        # the aisles beyond: nearly black, one faint arch and a slit of night sky each
        for ax0, ax1 in ((0, x0 - 33), (x1 + 33, W - 1)):
            d.rectangle([ax0, 0, ax1, H], fill=GATE[0])
            for yy in range(0, y1, 16):  # the side aisle's wall, one step up from black, so the hall goes on
                d.line([(ax0, yy), (ax1, yy)], fill=INK)
                for xx in range(ax0 + (8 if (yy // 16) % 2 else 0), ax1, 32):
                    d.line([(xx, yy), (xx, yy + 15)], fill=INK)
            mid = (ax0 + ax1) // 2 + (10 if ax0 == 0 else -10)
            d.rectangle([mid - 36, 122, mid + 36, y1], fill=GATE[1])  # an arch into the next bay
            d.pieslice([mid - 36, 78, mid + 36, 166], 180, 360, fill=GATE[1])
            d.rectangle([mid - 30, 126, mid + 30, y1], fill=INK)
            d.pieslice([mid - 30, 86, mid + 30, 166], 180, 360, fill=INK)
            d.rectangle([mid - 9, 150, mid + 9, 236], fill=BELL[1])  # a far window: night sky, cold, dim
            d.pieslice([mid - 9, 138, mid + 9, 162], 180, 360, fill=BELL[1])
            d.rectangle([mid - 5, 156, mid + 5, 232], fill=BELL[2])
            d.line([(mid, 140), (mid, 236)], fill=INK)
            d.line([(mid - 9, 190), (mid + 9, 190)], fill=INK)
            for k in range(0, 40, 4):  # its light on the aisle floor, a few dithered pixels
                d.point((mid - 12 + k % 24, y1 - 3 - (k // 8)), fill=BELL[1])
        # the floor's front face and the dark under it
        d.rectangle([0, y1, W, H], fill=INK)
        d.rectangle([x0 - 32, y1 + 32, x1 + 32, y1 + 35], fill=GATE[1])
        # the foreground: two columns and the arch they carry, pure ink, at the screen edges
        for fx0, fx1 in ((0, 30), (W - 31, W - 1)):
            d.rectangle([fx0, 0, fx1, H], fill=INK)
        d.rectangle([20, y1 - 6, 46, H], fill=INK)
        d.rectangle([W - 47, y1 - 6, W - 21, H], fill=INK)
        d.rectangle([24, 96, 42, 104], fill=INK)
        d.rectangle([W - 43, 96, W - 25, 104], fill=INK)
        for i in range(60):  # the arch's haunches
            hh = int(70 * (1 - (i / 60.0)) ** 2)
            d.line([(31 + i, 0), (31 + i, hh)], fill=INK)
            d.line([(W - 32 - i, 0), (W - 32 - i, hh)], fill=INK)
        a = np.array(im)
        a[y0:y1 + 32, x0:x1, 3] = 0  # the play space and the mirror band of the floor
        if broken:
            r = random.Random(9)
            hole_top = y1 - 90
            thick = 24  # the wall is thick: 24 px of outer masonry beyond the pier, the hole runs through both
            a[:, x1 + 32 + thick:, 3] = 0  # the outside
            a[y1:, x1 + 32:, 3] = 0
            a[:hole_top, x1 + 32:x1 + 32 + thick, :3] = GATE[1][:3]
            for yy in range(0, hole_top, 16):
                a[yy, x1 + 32:x1 + 32 + thick, :3] = INK[:3]
            edge = 3
            for y in range(hole_top - 8, y1):  # the hole: ragged at the top, wide open below
                edge = max(0, min(7, edge + r.randint(-2, 2)))
                k = y - (hole_top - 8)
                if k < 8:
                    lo = x1 + 16 - k * 2 - edge
                    hi = x1 + 32 + thick
                    a[y, max(lo, x1):hi, 3] = np.where(np.arange(max(lo, x1), hi) % 7 < 5, 0, 255)
                else:
                    a[y, x1:x1 + 32 + thick, 3] = 0
            for y in range(0, hole_top):  # the outer face, torn
                edge = max(0, min(6, edge + r.randint(-1, 1)))
                a[y, x1 + 32 + thick - edge:x1 + 32 + thick, 3] = 0
            for bx, by, bw, bh in ((x1 + 2, hole_top - 14, 12, 7), (x1 + 17, hole_top - 11, 13, 6), (x1 + 34, hole_top - 13, 11, 7), (x1 + 46, hole_top - 9, 9, 6)):  # broken edge stones over the hole
                a[by:by + bh, bx:bx + bw] = GATE[3]
                a[by, bx:bx + bw] = GATE[4]
                a[by + bh - 1, bx:bx + bw] = INK
        save(Image.fromarray(a, "RGBA"), "chamber_frame_broken.png" if broken else "chamber_frame.png")


# ---------------------------------------------------------------- the Ledge
def tower_shape(d: ImageDraw.ImageDraw, x: int, base: int, w: int, h: int, c, c2, spire: float = 0.45, slots: bool = True) -> None:
    body = int(h * (1 - spire))
    d.rectangle([x, base - body, x + w, base], fill=c)
    sh = h - body
    for i in range(sh):
        hw = int((w / 2 + 1) * (1 - i / sh))
        d.line([(x + w // 2 - hw, base - body - i), (x + w // 2 + hw, base - body - i)], fill=c)
    d.rectangle([x - 2, base - body, x + w + 2, base - body + 2], fill=c)
    if slots and c2 is not None:
        for yy in range(base - body + 8, base - 6, 18):
            for xx in range(x + 4, x + w - 3, 8):
                d.rectangle([xx, yy, xx + 1, yy + 6], fill=c2)


def ledge_layers() -> None:
    W, H = 672, 392
    # the sky: storm, darkest at the top, far clouds baked in; a lit copy for lightning (the sky only)
    y = np.linspace(0, 1, H, dtype=np.float32)[:, None]
    v = streaks(0.06 + 0.62 * y ** 1.25 + np.zeros((H, W), dtype=np.float32), 21, 16, 0.13)  # dark above, paler toward the horizon
    sky = [BELL[0], BELL[1], BELL[2], BELL[3], BELL[4], BELL[5], BELL[6]]
    save(ramp_img(v, sky, dither=0.9), "ledge_sky.png")
    save(ramp_img(np.clip(v + 0.2, 0, 1), sky + [BELL[7], BELL[8]], dither=0.9), "ledge_sky_lit.png")
    # two moving cloud layers (tileable): long banks, lit tops (the storm light is above and behind), dark flat undersides
    save(bank_layer(672, 150, 31, 4, (200, 330), (22, 40), [BELL[5], BELL[4], BELL[3], BELL[2]]), "ledge_cloud_far.png")
    save(bank_layer(672, 170, 32, 3, (300, 460), (44, 70), [BELL[3], BELL[2], BELL[1], BELL[0]]), "ledge_cloud_near.png")
    # the break in the clouds behind the tallest spire: three stages, each a wider cold band
    for st in range(3):
        bw, bh = 220, 150
        b = np.zeros((bh, bw), dtype=np.float32)
        yy, xx = np.mgrid[0:bh, 0:bw].astype(np.float32)
        rx, ry = 34 + st * 34, 16 + st * 16
        dd = ((xx - bw / 2) / rx) ** 2 + ((yy - 52) / ry) ** 2
        b = np.clip(1.25 - dd, 0, 1)
        alpha = b + (bayer(bw, bh) - 0.5) * 0.5 > 0.3
        save(ramp_img(np.clip(b, 0, 0.999), [BELL[6], BELL[7], BELL[8], BELL[9], STEEL], alpha, dither=0.8), f"ledge_break_{st}.png")
    r = random.Random(77)
    # far spires: palest and greyest
    far = Image.new("RGBA", (1024, 300), (0, 0, 0, 0))
    d = ImageDraw.Draw(far)
    sil = grey_to_ramp(src("tower"), [BELL[5], BELL[5], BELL[5], BELL[6]], gamma=2.2)  # the PixelLab tower as a pale far shape: gothic outlines, almost no detail
    x = -30
    while x < 1010:
        hgt = r.randint(110, 230)
        piece = sil.crop((0, 0, 112, hgt))
        if r.random() < 0.5:
            piece = piece.transpose(Image.FLIP_LEFT_RIGHT)
        far.alpha_composite(piece, (max(x, 0), 300 - hgt)) if x >= 0 else None
        gap = r.randint(-30, 50)
        if gap > 10:
            d.rectangle([x + 100, 300 - r.randint(30, 70), x + 112 + gap, 300], fill=BELL[5])
        x += 112 + gap
    save(far, "ledge_towers_far.png")
    # mid towers: the PixelLab tower through a mid ramp, with the tallest spire where the clouds break
    mid = Image.new("RGBA", (1280, 392), (0, 0, 0, 0))
    d = ImageDraw.Draw(mid)
    tw = grey_to_ramp(src("tower"), [BELL[2], BELL[3], BELL[4], BELL[5]], gamma=1.1)
    x = 0
    while x < 1270:
        w_, h_ = r.randint(26, 60), r.randint(90, 200)
        tower_shape(d, x, 392, w_, h_, BELL[4], BELL[3], spire=r.uniform(0.2, 0.45))
        x += w_ + r.randint(0, 22)
    d.rectangle([0, 330, 1280, 392], fill=BELL[4])
    for i, (tx, ty) in enumerate(((140, 150), (560, 96), (980, 170))):
        t = tw if i % 2 else tw.transpose(Image.FLIP_LEFT_RIGHT)
        mid.alpha_composite(t, (tx, ty))
    save(mid, "ledge_towers_mid.png")
    # near mass: the dark wall of the academy right behind the ledge (knee to head height is this), two dark towers, buttresses, a crenellated top
    near = Image.new("RGBA", (1536, 300), (0, 0, 0, 0))
    d = ImageDraw.Draw(near)
    top = 150  # with the camera at fighting height the wall's top sits at screen y ~198; the towers rise above it
    d.rectangle([0, top, 1536, 300], fill=BELL[1])
    for x in range(0, 1536, 14):
        if (x // 14) % 2 == 0:
            d.rectangle([x, top - 6, x + 13, top], fill=BELL[1])
    d.line([(0, top + 8), (1536, top + 8)], fill=BELL[0])
    for x in range(40, 1536, 128):  # buttresses and blind arches, one step from the wall: read as shape, never as light
        d.rectangle([x, top + 12, x + 18, 300], fill=BELL[0])
        d.polygon([(x - 10, 300), (x, top + 40), (x, 300)], fill=BELL[0])
        ax = x + 44
        d.rectangle([ax, top + 44, ax + 40, 300], fill=BELL[0])
        d.pieslice([ax, top + 22, ax + 40, top + 66], 180, 360, fill=BELL[0])
    td = grey_to_ramp(src("tower"), [INK, BELL[0], BELL[0], BELL[1]], gamma=1.6)  # behind the fighters: darker and flatter than her wings
    for tx in (300, 820, 1330):
        near.alpha_composite(td, (tx, 20))
        tower_shape(d, tx + 150, top, 30, 110, BELL[1], BELL[0], spire=0.5)
    save(near, "ledge_towers_near.png")
    # the ledge's deck (one 208 px section), its balustrade, and the broken statue that stands on a pillar
    sec = Image.new("RGBA", (208, 160), INK)
    d = ImageDraw.Draw(sec)
    d.rectangle([0, 0, 207, 13], fill=NIGHT)
    d.line([(0, 0), (207, 0)], fill=LAV)
    d.line([(0, 1), (207, 1)], fill=CLOTH)
    for x in range(0, 208, 26):
        d.line([(x, 2), (x, 13)], fill=INK)
    d.rectangle([0, 14, 207, 17], fill=GATE[0])
    for x in range(10, 208, 52):  # corbels under the deck, then the dark of the drop
        d.polygon([(x, 18), (x + 20, 18), (x + 14, 40), (x + 6, 40)], fill=NIGHT)
        d.rectangle([x + 6, 40, x + 14, 120], fill=GATE[0])
    save(sec, "ledge_section.png")
    bal = Image.new("RGBA", (208, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(bal)
    d.rectangle([0, 0, 207, 3], fill=NIGHT)
    d.line([(0, 0), (207, 0)], fill=DUSK)
    for x in range(4, 208, 10):
        d.rectangle([x + 1, 4, x + 3, 21], fill=NIGHT)
        d.rectangle([x, 9, x + 4, 14], fill=NIGHT)
    for x in (0, 100, 200):
        d.rectangle([x, 0, x + 7, 21], fill=NIGHT)
    save(bal, "ledge_balustrade.png")
    ba = np.array(bal)
    r2 = random.Random(4)
    for x in range(60, 150):  # a broken stretch
        cut = 22 - abs(x - 105) // 3 - r2.randint(0, 3)
        ba[:max(0, cut), x, 3] = 0
    save(Image.fromarray(ba, "RGBA"), "ledge_balustrade_broken.png")
    st = np.array(src("statue"))
    st[:22, :, 3] = 0
    st[:56, :22, 3] = 0
    save(grey_to_ramp(Image.fromarray(st, "RGBA"), [INK, NIGHT, DUSK, CLOTH], gamma=1.5), "ledge_statue.png")
    # the walk: the ground between the hole and the ramp
    g = Image.new("RGBA", (240, 120), INK)
    d = ImageDraw.Draw(g)
    d.rectangle([0, 0, 239, 13], fill=NIGHT)
    d.line([(0, 0), (239, 0)], fill=CLOTH)
    for x in range(0, 240, 30):
        d.line([(x, 1), (x, 13)], fill=INK)
    for x, y in ((6, -1), (14, -1), (22, -1), (40, -1)):  # rubble from the wall
        d.rectangle([x, 0, x + 5, 2], fill=GATE[2])
    save(g, "walk_ground.png")


# ---------------------------------------------------------------- the Fall
def fall_layers() -> None:
    W, H = 672, 392
    y = np.linspace(0, 1, H, dtype=np.float32)[:, None]
    v = streaks(0.05 + 0.4 * y ** 2.0 + np.zeros((H, W), dtype=np.float32), 41, 14, 0.1)
    hz = np.exp(-((y - 0.86) / 0.07) ** 2) * 0.5  # the cold pale horizon band, low in the frame
    save(ramp_img(np.clip(v + hz, 0, 0.999), [BELL[0], BELL[1], BELL[2], BELL[3], BELL[4], BELL[5], BELL[7], BELL[8]], dither=0.9), "fall_sky.png")
    # cloud layers he falls through (tileable in y). One light: the cold horizon, low, so every underside carries a pale edge.
    save(bank_layer(672, 784, 51, 7, (150, 260), (16, 28), [BELL[4], BELL[3], BELL[3], BELL[5]]), "fall_cloud_far.png")
    save(bank_layer(672, 784, 52, 5, (260, 420), (44, 78), [BELL[4], BELL[3], BELL[2], BELL[6]]), "fall_cloud_mid.png")
    save(bank_layer(672, 784, 53, 2, (520, 700), (90, 130), [BELL[2], BELL[1], BELL[0], BELL[4]]), "fall_cloud_wisp.png")
    # the cliff: near (the darkest shape, left) and a paler far wall behind it; tileable in y
    for name, seed, base, amp, cols in (("fall_cliff_near", 61, 44, 36, [INK, BELL[0], BELL[1]]), ("fall_cliff_far", 62, 96, 44, [BELL[1], BELL[2], BELL[3]])):
        cw, ch = 176, 720
        prof = tnoise(1, ch, seed, 0, 30, 30)[:, 0]
        steps = np.round(prof * 5) / 5.0
        edge = (base + amp * (0.8 * steps + 0.2 * prof)).astype(np.int32)
        xx = np.arange(cw)[None, :]
        alpha = xx < edge[:, None]
        tex = tnoise(cw, ch, seed + 5, 3, 24)
        rim = np.clip((xx - (edge[:, None] - 5)) / 5.0, 0, 1)
        strata = ((np.arange(ch)[:, None] + (tex * 14).astype(np.int32)) % 23 < 2) * 0.3
        v = np.clip(tex * 0.5 + rim * 0.45 + strata, 0, 0.999)
        save(ramp_img(v, cols, alpha), name + ".png")
    # the academy above, shrinking: four sizes drawn at native size (never scaled in the engine)
    r = random.Random(8)
    for i, (aw, ah) in enumerate(((300, 150), (200, 100), (120, 60), (64, 32))):
        a = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
        d = ImageDraw.Draw(a)
        c = [BELL[1], BELL[2], BELL[3], BELL[4]][i]
        d.polygon([(0, 0), (aw, 0), (aw - aw // 6, ah // 3), (aw // 2 + aw // 8, ah // 2), (aw // 2 - aw // 10, ah // 3 + ah // 8), (aw // 7, ah // 4)], fill=c)  # the rock it stands on, seen from below
        rr = random.Random(8)
        x = aw // 8
        while x < aw - aw // 6:
            w_ = max(3, rr.randint(aw // 30, aw // 12))
            h_ = rr.randint(ah // 3, ah - 4)
            hw = w_ // 2
            for k in range(h_):  # towers hang down from the top edge: we look up at them as they recede
                ww = hw if k < h_ * 0.6 else max(0, int(hw * (1 - (k - h_ * 0.6) / (h_ * 0.4))))
                d.line([(x + hw - ww, k), (x + hw + ww, k)], fill=c)
            x += w_ + rr.randint(1, max(2, aw // 20))
        save(a.transpose(Image.FLIP_TOP_BOTTOM), f"fall_academy_{i}.png")
    # the ground that arrives: dark land, a pale river, the far hills; and the one warm dawn band of the ending
    gw, gh = 672, 200
    g = Image.new("RGBA", (gw, gh), (0, 0, 0, 0))
    hills = tnoise(gw, 1, 71, 9, 1, 16)[0]
    ga = np.array(g)
    yy = np.arange(gh)[:, None]
    for layer, (base, amp, c) in enumerate(((34, 26, BELL[2]), (58, 18, BELL[1]), (84, 12, BELL[0]))):
        hl = np.roll(hills, layer * 170)
        topy = (base + (hl - 0.5) * amp * 2).astype(np.int32)[None, :]
        m = yy >= topy
        ga[m] = c
    g = Image.fromarray(ga, "RGBA")
    d = ImageDraw.Draw(g)
    pts = [(700, 64), (520, 70), (430, 80), (330, 84), (250, 96), (150, 104), (60, 120), (-20, 150)]  # the river catches the light
    for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
        d.line([(xa, ya), (xb, yb)], fill=BELL[6], width=2 + (yb - 60) // 24)
    d.rectangle([0, 150, gw, gh], fill=INK)
    for x in range(0, gw, 9):  # tree line and broken ground in front: the darkest
        hgt = 6 + (x * 37 % 11)
        d.polygon([(x, 152), (x + 4, 152 - hgt), (x + 9, 152)], fill=INK)
    save(g, "fall_ground.png")
    dw = np.zeros((40, 672), dtype=np.float32)
    yy = np.linspace(0, 1, 40, dtype=np.float32)[:, None]
    dv = np.exp(-((yy - 0.7) / 0.2) ** 2) + dw
    save(ramp_img(np.clip(dv, 0, 0.999), [BELL[7], BELL[8], BELL[9], BELL[10], BELL[11], BELL[12]], dv + (bayer(672, 40) - 0.5) * 0.4 > 0.3, dither=0.9), "fall_dawn.png")
    land = Image.new("RGBA", (672, 64), INK)
    d = ImageDraw.Draw(land)
    d.rectangle([0, 0, 671, 9], fill=NIGHT)
    d.line([(0, 0), (671, 0)], fill=CLOTH)
    for x in range(0, 672, 13):
        d.line([(x, 0), (x + 2, -1 + (x * 7) % 4)], fill=DUSK)
        d.line([(x + 5, 2), (x + 9, 2 + (x * 3) % 6)], fill=INK)
    save(land, "fall_land.png")


def breach_pieces() -> None:
    # the hole's part of the back wall: 42 px wide, 98 tall, ragged; through it the storm and one tower
    w, h = 46, 100
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    sky = ramp_img(0.25 + 0.5 * yy / h, [BELL[2], BELL[3], BELL[4], BELL[5], BELL[6]], dither=0.8)
    d = ImageDraw.Draw(sky)
    tower_shape(d, 20, 100, 14, 78, BELL[1], BELL[0], spire=0.45)
    d.rectangle([0, 84, 46, 100], fill=BELL[1])
    a = np.array(sky)
    r = random.Random(5)
    edge = 6
    for y in range(h):
        edge = max(0, min(12, edge + r.randint(-2, 2)))
        left = edge + (max(0, 14 - y) * 2)
        a[y, :left, 3] = 0
        if left < w:
            a[y, left:min(left + 2, w)] = INK  # the wall's broken thickness, in shadow
    a[:2, :, 3] = 0
    save(Image.fromarray(a, "RGBA"), "breach_hole.png")
    rub = Image.new("RGBA", (120, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(rub)
    for _ in range(26):
        x, wd, hg = r.randint(0, 108), r.randint(3, 11), r.randint(2, 8)
        hg = min(hg, 4 + x // 12)  # the heap is highest at the wall (right)
        d.rectangle([x, 20 - hg, x + wd, 19], fill=r.choice([GATE[1], GATE[2], GATE[2], GATE[3]]))
        d.line([(x, 20 - hg), (x + wd, 20 - hg)], fill=GATE[4])
        d.line([(x, 19), (x + wd, 19)], fill=INK)
    save(rub, "breach_rubble.png")
    # the rock and foundations under the Ledge, the ramp and the walk: the darkest tones, tileable
    rw, rh = 256, 256
    n = tnoise(rw, rh, 91, 4, 18, 40)
    strata = ((np.arange(rh)[:, None] + (n * 22).astype(np.int32)) % 29 < 2)
    v = np.clip(n * 0.6 + strata * 0.3, 0, 0.999)
    rock = ramp_img(v, [INK, INK, hx("0d1024"), GATE[0], NIGHT])
    d = ImageDraw.Draw(rock)
    for x in (30, 158):  # buttress piers running down the face
        d.rectangle([x, 0, x + 22, rh], fill=GATE[0])
        d.line([(x, 0), (x, rh)], fill=NIGHT)
        d.line([(x + 22, 0), (x + 22, rh)], fill=INK)
        for y in range(20, rh, 64):
            d.rectangle([x - 4, y, x + 26, y + 5], fill=NIGHT)
            d.line([(x - 4, y + 6), (x + 26, y + 6)], fill=INK)
    save(rock, "ledge_rock.png")


if __name__ == "__main__":
    breach_pieces()
    OUT.mkdir(parents=True, exist_ok=True)
    chamber_wall()
    chamber_floor()
    chamber_frame()
    ledge_layers()
    fall_layers()
