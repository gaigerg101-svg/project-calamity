"""Run 62 D: the six area titles' lettering (for T's title card and M's map header), drawn offline from the game's own fonts.

python tools/r62d/lettering.py sheet   -> proofs/r62/d/lettering_sheet_1x.png (+ _2x): every candidate over six game backdrops at 1x
python tools/r62d/lettering.py build <style>  -> art/ui/r62/titles/title_<area>.png (word + rule, transparent, alpha 0/255)

Candidates (all ours, no generation):
  F16  the title's font (Not Jam Blackletter 16) at its native size, tracked 2 px, cream, the steel rule: what the game can draw today
  D2   the same letterforms redrawn at 2x by EPX (scale2x: every diagonal re-stepped, 1 image px = 1 game px), a cream-to-steel
       two-tone fill, a 1 px ink outline and a 1 px drop shadow, the rule with lozenges under it
  D2C  as D2 in capitals of alagard (a readable fantasy face) for the case where blackletter capitals do not read
Colours: art/palette.json master only (white #f8f2e0, steel #b5b4d0, lavender #766c98, ink #0b0912). No gold (gold means parry).
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
MAIN = Path("C:/Users/gaige/calamity-demo-3")
BLK = str(MAIN / "assets/approved/fonts/NotJamBlkltr16.ttf")
ALA = str(MAIN / "assets/approved/fonts/alagard.ttf")
OUT = ROOT / "art/ui/r62/titles"
PROOF = ROOT / "proofs/r62/d"

INK = (0x0B, 0x09, 0x12, 255)
WHITE = (0xF8, 0xF2, 0xE0, 255)
STEEL = (0xB5, 0xB4, 0xD0, 255)
LAV = (0x76, 0x6C, 0x98, 255)
DUSK = (0x2E, 0x27, 0x42, 255)
TITLES = {"home": "HOME VALLEY", "forest": "THE ICHOR FOREST", "deep": "THE DEEP", "snow": "THE SNOW",
          "wasteland": "THE WASTELAND", "cairnspire": "CAIRNSPIRE"}
BACKDROPS = {"home": ("art/arenas/home28/far.png", 0, 0), "forest": ("art/arenas/forest/arena_back.png", 0, 0),
             "deep": ("art/arenas/forest/d2_play.png", 0, 180), "snow": ("art/arenas/snow/boss49/deep.png", 0, 0),
             "wasteland": ("art/arenas/wasteland57/far.png", 60, 0), "cairnspire": ("art/arenas/cairnspire_r59/far_0.png", 100, 0)}


def mask(text: str, font_path: str, size: int, track: int) -> Image.Image:
    """The text as a 1-bit mask at the font's native size (no anti-aliasing), letters `track` px apart."""
    ft = ImageFont.truetype(font_path, size)
    glyphs = []
    top = 99
    bot = 0
    for ch in text:
        bb = ft.getbbox(ch)
        top = min(top, bb[1])
        bot = max(bot, bb[3])
    w = 0
    for ch in text:
        if ch == " ":
            glyphs.append((None, max(4, size // 3)))
            continue
        if ch == "I" and font_path == ALA:
            # alagard's capital I has a flag at its top left and reads as a "1" (THE 1CHOR FOREST): a plain serif I by hand
            g = Image.new("1", (4, bot), 0)
            gd = ImageDraw.Draw(g)
            gd.line([(0, bot - 11), (3, bot - 11)], fill=1)
            gd.line([(1, bot - 10), (1, bot - 2)], fill=1)
            gd.line([(2, bot - 10), (2, bot - 2)], fill=1)
            gd.line([(0, bot - 1), (3, bot - 1)], fill=1)
            glyphs.append((g, 4))
            continue
        bb = ft.getbbox(ch)
        g = Image.new("1", (bb[2] + 2, bot + 2), 0)
        ImageDraw.Draw(g).text((0, 0), ch, font=ft, fill=1)
        gb = g.getbbox()
        glyphs.append((g.crop((gb[0], 0, gb[2], bot)) if gb else None, (gb[2] - gb[0]) if gb else 4))
    w = sum(gw for _, gw in glyphs) + track * (len(glyphs) - 1)
    out = Image.new("1", (w, bot - top), 0)
    x = 0
    for g, gw in glyphs:
        if g is not None:
            out.paste(g.crop((0, top, g.width, bot)), (x, 0))
        x += gw + track
    return out


def epx(m: Image.Image) -> Image.Image:
    """Scale2x (EPX) on a 1-bit mask: 2x the size, diagonals re-stepped instead of doubled blocks."""
    w, h = m.size
    src = m.load()
    out = Image.new("1", (w * 2, h * 2), 0)
    dst = out.load()

    def p(x: int, y: int) -> int:
        return src[x, y] if 0 <= x < w and 0 <= y < h else 0

    for y in range(h):
        for x in range(w):
            P = p(x, y)
            A, B, C, D = p(x, y - 1), p(x + 1, y), p(x - 1, y), p(x, y + 1)
            e0 = A if (C == A and C != D and A != B) else P
            e1 = B if (A == B and A != C and B != D) else P
            e2 = C if (D == C and D != B and C != A) else P
            e3 = D if (B == D and B != A and D != C) else P
            dst[2 * x, 2 * y] = e0
            dst[2 * x + 1, 2 * y] = e1
            dst[2 * x, 2 * y + 1] = e2
            dst[2 * x + 1, 2 * y + 1] = e3
    return out


def scale3x(m: Image.Image) -> Image.Image:
    """AdvMAME3x / Scale3x on a 1-bit mask: 3x the size, diagonals re-stepped (the lead, 18:35: BIG titles, 33 px capitals)."""
    w, h = m.size
    src = m.load()
    out = Image.new("1", (w * 3, h * 3), 0)
    dst = out.load()

    def p(x: int, y: int) -> int:
        return src[x, y] if 0 <= x < w and 0 <= y < h else 0

    for y in range(h):
        for x in range(w):
            A, B, C = p(x - 1, y - 1), p(x, y - 1), p(x + 1, y - 1)
            D, E, F = p(x - 1, y), p(x, y), p(x + 1, y)
            G, H, I = p(x - 1, y + 1), p(x, y + 1), p(x + 1, y + 1)
            if B != H and D != F:
                e = [D if D == B else E,
                     B if (D == B and E != C) or (B == F and E != A) else E,
                     F if B == F else E,
                     D if (D == B and E != G) or (D == H and E != A) else E,
                     E,
                     F if (B == F and E != I) or (H == F and E != C) else E,
                     D if D == H else E,
                     H if (D == H and E != I) or (H == F and E != G) else E,
                     F if H == F else E]
            else:
                e = [E] * 9
            for k in range(9):
                dst[3 * x + k % 3, 3 * y + k // 3] = e[k]
    return out


def dress(m: Image.Image, two_tone: bool, rule: bool) -> Image.Image:
    """Fill, 1 px ink outline, 1 px shadow down-right, and the rule (steel line, lavender under, lozenges at its ends)."""
    w, h = m.size
    pad = 3
    rule_h = 7 if rule else 0
    out = Image.new("RGBA", (w + pad * 2 + 1, h + pad * 2 + 1 + rule_h), (0, 0, 0, 0))
    px = out.load()
    mm = m.load()
    split = h * 11 // 20
    for y in range(h):
        for x in range(w):
            if mm[x, y]:
                for dx, dy in ((1, 1), (2, 2)):
                    px[x + pad + dx, y + pad + dy] = INK
    for y in range(h):
        for x in range(w):
            if mm[x, y]:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        if px[x + pad + dx, y + pad + dy][3] == 0 or px[x + pad + dx, y + pad + dy] != WHITE:
                            px[x + pad + dx, y + pad + dy] = INK
    for y in range(h):
        for x in range(w):
            if mm[x, y]:
                col = WHITE if (not two_tone or y < split) else STEEL
                px[x + pad, y + pad] = col
    if rule:
        ry = h + pad * 2 + 3
        x0 = pad + 2
        x1 = w + pad - 2
        for x in range(x0, x1 + 1):
            px[x, ry] = STEEL
            px[x, ry + 1] = LAV
            px[x, ry - 1] = INK
            px[x, ry + 2] = INK
        cx = (x0 + x1) // 2
        for (lx) in (x0 - 3, cx, x1 + 3):
            for dy, half in ((-2, 0), (-1, 1), (0, 2), (1, 1), (2, 0)):
                for dx in range(-half - 1, half + 2):
                    if 0 <= lx + dx < out.width:
                        px[lx + dx, ry + dy] = INK
            for dy, half in ((-1, 0), (0, 1), (1, 0)):
                for dx in range(-half, half + 1):
                    px[lx + dx, ry + dy] = WHITE if dy == 0 and dx == 0 else STEEL
    return out


def make(style: str, text: str) -> Image.Image:
    if style == "F16":
        m = mask(text, BLK, 16, 2)
        return dress(m, False, True)
    if style == "D2":
        m = mask(text, BLK, 16, 1)
        return dress(epx(m), True, True)
    if style == "D2T":  # title case blackletter, 2x
        m = mask(text.title().replace("The ", "the ") if False else text.title(), BLK, 16, 1)
        return dress(epx(m), True, True)
    if style == "D2C":
        m = mask(text, ALA, 16, 1)
        return dress(epx(m), True, True)
    if style == "D3C":  # the BIG titles: the same capitals by Scale3x (33 px caps), letters 1 px apart at the source (3 px here)
        m = mask(text, ALA, 16, 1)
        return dress(scale3x(m), True, True)
    raise SystemExit("unknown style " + style)


def backdrop(area: str) -> Image.Image:
    p, ox, oy = BACKDROPS[area]
    im = Image.open(MAIN / p).convert("RGBA")
    bg = Image.new("RGBA", (640, 360), DUSK)
    bg.alpha_composite(im.crop((ox, oy, ox + min(640, im.width - ox), oy + min(360, im.height - oy))), (0, 0))
    return bg


def sheet() -> None:
    styles = ["F16", "D2T", "D2", "D2C"]
    cols = 2
    tile_w, tile_h = 640, 360
    areas = list(TITLES)
    big = Image.new("RGB", (cols * tile_w, 3 * tile_h), (20, 20, 24))
    for i, area in enumerate(areas):
        bg = backdrop(area)
        y = 40
        for s in styles:
            t = make(s, TITLES[area])
            bg.alpha_composite(t, ((640 - t.width) // 2, y))
            y += t.height + 14
        big.paste(bg.convert("RGB"), ((i % cols) * tile_w, (i // cols) * tile_h))
    big.save(PROOF / "lettering_sheet_1x.png")
    print(PROOF / "lettering_sheet_1x.png")


CANVAS_H = 32  ## T's card: centred at x 320, top at y 64; T draws the rule in code (no rule in the PNG)
CAP_TOP = 4  ## the capitals' top row inside the 32 px canvas (4 px for the ink outline above + breathing room)


def for_t(style: str, text: str) -> Image.Image:
    """T's file: the word only (no rule), capitals 20-24 px, a 32 px tall canvas, the caps' top at CAP_TOP, alpha 0/255."""
    t = make(style, text)
    bb = t.getbbox()
    rule_free = t.crop((0, 0, t.width, t.height - 7))  # dress() puts the rule in the last 7 rows
    rb = rule_free.getbbox()
    word = rule_free.crop(rb)
    out = Image.new("RGBA", (word.width, CANVAS_H), (0, 0, 0, 0))
    out.alpha_composite(word, (0, CAP_TOP - 1))  # -1: the ink outline row sits above the caps' top
    assert word.height + CAP_TOP - 1 <= CANVAS_H, (text, word.height)
    return out


def build(style: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for area, text in TITLES.items():
        t = for_t(style, text)
        t.save(OUT / ("%s.png" % area))
        print("%s %dx%d" % (OUT / ("%s.png" % area), t.width, t.height))


BIG_H = 44  ## the big file's canvas: caps top at CAP_TOP, 33 px caps, the outline and the 2 px shadow under them


def build_big() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for area, text in TITLES.items():
        t = make("D3C", text)
        word = t.crop((0, 0, t.width, t.height - 7))
        word = word.crop(word.getbbox())
        out = Image.new("RGBA", (word.width, BIG_H), (0, 0, 0, 0))
        out.alpha_composite(word, (0, CAP_TOP - 1))
        out.save(OUT / ("%s_big.png" % area))
        print("%s %dx%d" % (OUT / ("%s_big.png" % area), out.width, out.height))


if __name__ == "__main__":
    if sys.argv[1] == "sheet":
        sheet()
    elif sys.argv[1] == "build":
        build(sys.argv[2])
    elif sys.argv[1] == "big":
        build_big()
