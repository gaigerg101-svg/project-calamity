"""Run 35 lane U: helpers to draw a UI mock as a 640x360 native-pixel PNG in the game's own palette and font.

No anti-aliasing, whole pixels only (PIL's ImageDraw does not smooth; text is drawn in bitmap mode with m5x7 at its native 16 = 7 px capitals).
Colours are the master palette (art/palette.json) by name. Icons are the game's own 16x16 files (assets/ui/icons).
Used by tools/r35/u_refs.py (the 6 reference sketches) and tools/r35/u_mock_*.py (the screens' mocks).
"""
from __future__ import annotations

import math
import os
from typing import Iterable, Sequence

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
W, H = 640, 360

PAL = {
    "ink": "#0b0912", "night": "#1a1526", "dusk": "#2e2742", "cloth": "#4a4166", "lav": "#766c98", "steel": "#b5b4d0", "white": "#f8f2e0",
    "f1": "#4e1030", "f2": "#9a1d3c", "f3": "#e0314a", "f4": "#ff7a66",
    "s1": "#0c3f4c", "s2": "#14808a", "s3": "#2ed0be", "s4": "#9af5dc",
    "a1": "#2e2273", "a2": "#5b47c9", "a3": "#8f80f0", "a4": "#d0c8ff",
    "i1": "#8a4410", "i2": "#e08a14", "i3": "#ffc934", "i4": "#fff08a",
    "e1": "#1f4420", "e2": "#3f9a2a", "e3": "#86e03a", "e4": "#d4ff86",
    "leather_d": "#3b221f", "leather": "#6b4230", "tan": "#9c6a42", "bone": "#b8a58a",
}


def rgb(name_or_hex: str) -> tuple[int, int, int]:
    h = PAL.get(name_or_hex, name_or_hex).lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def font() -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(os.path.join(ROOT, "assets", "ui", "fonts", "m5x7.ttf"), 16)


_FONT = None


class Canvas:
    def __init__(self, bg: str = "night") -> None:
        global _FONT
        if _FONT is None:
            _FONT = font()
        self.img = Image.new("RGB", (W, H), rgb(bg))
        self.d = ImageDraw.Draw(self.img)
        self.d.fontmode = "1"  # bitmap text: no anti-aliasing

    # -- text
    def text(self, x: int, y: int, s: str, col: str = "white", shadow: str | None = "ink") -> None:
        if shadow:
            self.d.text((x + 1, y + 1), s, font=_FONT, fill=rgb(shadow))
        self.d.text((x, y), s, font=_FONT, fill=rgb(col))

    @staticmethod
    def width(s: str) -> int:
        return int(_FONT.getlength(s)) if _FONT is not None else len(s) * 5

    def text_c(self, cx: int, y: int, s: str, col: str = "white", shadow: str | None = "ink") -> None:
        self.text(cx - self.width(s) // 2, y, s, col, shadow)

    # -- shapes (whole pixels)
    def rect(self, x: int, y: int, w: int, h: int, fill: str | None = None, line: str | None = None) -> None:
        if fill is not None:
            self.d.rectangle([x, y, x + w - 1, y + h - 1], fill=rgb(fill))
        if line is not None:
            self.d.rectangle([x, y, x + w - 1, y + h - 1], outline=rgb(line))

    def line(self, p0: tuple[int, int], p1: tuple[int, int], col: str, width: int = 1) -> None:
        self.d.line([p0, p1], fill=rgb(col), width=width)

    def px(self, x: int, y: int, col: str) -> None:
        self.img.putpixel((x, y), rgb(col))

    def disc(self, cx: float, cy: float, r: float, fill: str | None = None, line: str | None = None, ring: float = 1.0) -> None:
        """A pixel-rule circle: a pixel is inside when its centre is within r of (cx, cy); `line` is a ring `ring` px wide inside the edge."""
        x0, x1 = int(math.floor(cx - r - 1)), int(math.ceil(cx + r + 1))
        y0, y1 = int(math.floor(cy - r - 1)), int(math.ceil(cy + r + 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if not (0 <= x < W and 0 <= y < H):
                    continue
                dist = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
                if dist <= r:
                    if line is not None and dist > r - ring:
                        self.img.putpixel((x, y), rgb(line))
                    elif fill is not None:
                        self.img.putpixel((x, y), rgb(fill))

    def dither(self, x: int, y: int, w: int, h: int, col: str, level: int = 8) -> None:
        """Ordered 4x4 dither (the game's own translucency): level 0-16 of 16 pixels on."""
        b4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if b4[(yy % 4) * 4 + (xx % 4)] < level and 0 <= xx < W and 0 <= yy < H:
                    self.img.putpixel((xx, yy), rgb(col))

    def dashed_rect(self, x: int, y: int, w: int, h: int, col: str, on: int = 2, off: int = 2) -> None:
        for xx in range(x, x + w):
            if (xx - x) % (on + off) < on:
                self.px(xx, y, col)
                self.px(xx, y + h - 1, col)
        for yy in range(y, y + h):
            if (yy - y) % (on + off) < on:
                self.px(x, yy, col)
                self.px(x + w - 1, yy, col)

    def paste_icon(self, rel: str, x: int, y: int, tint: str | None = None, dim: int = 0) -> None:
        """Paste a game icon (alpha 0/255) at x,y. `dim` > 0 darkens it by that many /16 toward ink (a locked silhouette = 16)."""
        im = Image.open(os.path.join(ROOT, rel)).convert("RGBA")
        if tint is not None:
            t = rgb(tint)
            px = im.load()
            for yy in range(im.height):
                for xx in range(im.width):
                    r, g, b, a = px[xx, yy]
                    if a:
                        px[xx, yy] = (t[0], t[1], t[2], 255)
        elif dim:
            ink = rgb("ink")
            f = max(0.0, 1.0 - dim / 16.0)
            px = im.load()
            for yy in range(im.height):
                for xx in range(im.width):
                    r, g, b, a = px[xx, yy]
                    if a:
                        px[xx, yy] = (int(ink[0] + (r - ink[0]) * f), int(ink[1] + (g - ink[1]) * f), int(ink[2] + (b - ink[2]) * f), 255)
        self.img.paste(im, (x, y), im)

    def save(self, rel: str) -> str:
        path = os.path.join(ROOT, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        self.img.save(path)
        return path


def words_of(strings: Iterable[str]) -> int:
    """Count words the way the word-budget test will: whitespace-separated tokens that contain a letter or a digit."""
    n = 0
    for s in strings:
        for tok in s.replace("\n", " ").split():
            if any(ch.isalnum() for ch in tok):
                n += 1
    return n
