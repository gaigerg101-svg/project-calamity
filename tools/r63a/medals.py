"""Run 63 A (G2 art for lane G, STORY > R63 GRADES): the three area medals BONE / SILVER / OPAL and the results card's frame.

python tools/r63a/medals.py  ->  art/ui/r63/grades/medal_{bone,silver,opal}_32.png  (32x32, the card's stamp; PixelLab job 70efaaab pick PICK,
                                   drawn in the steel ramp, recoloured here per medal)
                                 art/ui/r63/grades/medal_{bone,silver,opal}_32_hit.png (the stamp's first frames: every step one brighter, a white star)
                                 art/ui/r63/grades/medal_{bone,silver,opal}_8.png (8x8, the tally's pip, drawn by hand below)
                                 art/ui/r63/grades/card_frame.png (256x160: an ink plate, a steel frame with stepped corners, wine lozenges,
                                   a header rule 24 px down; text area inset 12 px: G draws the words)
                                 proofs/r63/a/medals_3x.png (all of it at 3x on the card)
OPAL = the hero's eye cycle (silver-white, cyan, violet, rose: the map's OPAL), laid round the medal by angle. Never gold (ffc934 / fff08a).
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "proofs/r63/a/cands/medal"
PICK = 0
OUT = ROOT / "art/ui/r63/grades"

STEEL = ["0b0912", "1a1526", "2e2742", "4a4166", "766c98", "b5b4d0", "f8f2e0"]
BONE = ["0b0912", "2a1712", "4e3020", "7a5638", "b8a58a", "e4d6b6", "fbf4e2"]
OPAL = ["e8ecf4", "8ef0f0", "b48cff", "ff9ec4"]
OPAL_DIM = ["8a94a6", "3f8a96", "5e4a96", "96506a"]
INK, NIGHT, DUSK, STEEL_C, WHITE, WINE, WINE_D, LAV = "0b0912", "1a1526", "2e2742", "b5b4d0", "f8f2e0", "9a1d3c", "7a2e3a", "766c98"


def rgb(h: str) -> tuple[int, int, int, int]:
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def mix(a: str, b: str, k: float) -> tuple[int, int, int, int]:
    ca, cb = rgb(a), rgb(b)
    return (round(ca[0] + (cb[0] - ca[0]) * k), round(ca[1] + (cb[1] - ca[1]) * k), round(ca[2] + (cb[2] - ca[2]) * k), 255)


def base() -> Image.Image:
    im = Image.open(SRC / f"c{PICK:02d}.png").convert("RGBA")
    im.putalpha(im.getchannel("A").point(lambda v: 255 if v >= 128 else 0))
    return im


def steps(im: Image.Image) -> dict[tuple[int, int], int]:
    px = im.load()
    st = [rgb(s)[:3] for s in STEEL]
    out = {}
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] and c[:3] in st:
                out[(x, y)] = st.index(c[:3])
    return out


def colour(kind: str, s: int, x: int, y: int, cx: float, cy: float, hit: bool) -> tuple[int, int, int, int]:
    if hit and s > 0:
        s = min(6, s + 1)
    if kind == "silver":
        return rgb(STEEL[s])
    if kind == "bone":
        return rgb(BONE[s])
    # opal: the hue by angle (four quarters, turned so silver sits top-left where the light is), the step by the steel step
    if s == 0:
        return rgb(INK)
    if s == 6:
        return rgb(OPAL[0]) if not hit else rgb(WHITE)
    ang = (math.atan2(y - cy, x - cx) + math.pi * 1.25) % (2 * math.pi)
    h = int(ang / (2 * math.pi) * 4) % 4
    return [rgb(NIGHT), mix(NIGHT, OPAL_DIM[h], 0.6), rgb(OPAL_DIM[h]), mix(OPAL_DIM[h], OPAL[h], 0.55), rgb(OPAL[h])][s - 1]


def medal(kind: str, hit: bool) -> Image.Image:
    im = base()
    st = steps(im)
    xs = [p[0] for p in st]
    ys = [p[1] for p in st]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    px = im.load()
    for (x, y), s in st.items():
        px[x, y] = colour(kind, s, x, y, cx, cy, hit)
    return im


PIP = ["..1111..",
       ".123321.",
       "12344321",
       "13455431",
       "13455431",
       "12344321",
       ".123321.",
       "..1111.."]


def pip(kind: str) -> Image.Image:
    im = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(PIP):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            s = int(ch)
            if kind == "silver":
                c = rgb([INK, "4a4166", "766c98", "b5b4d0", WHITE][s - 1])
            elif kind == "bone":
                c = rgb([INK, BONE[3], BONE[4], BONE[5], BONE[6]][s - 1])
            else:
                h = 0 if x + y < 6 else (1 if x >= y and x + y < 10 else (3 if y > x else 2))
                c = rgb([INK, OPAL_DIM[h], OPAL_DIM[h], OPAL[h], OPAL[0]][s - 1])
            px[x, y] = c
    return im


def scale2x(im: Image.Image) -> Image.Image:
    """EPX / Scale2x: 2x the size with every diagonal re-stepped (1 image px = 1 game px, no blocks), colours kept."""
    a = im.load()
    w, h = im.size
    out = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    o = out.load()

    def p(x: int, y: int) -> tuple[int, int, int, int]:
        return a[x, y] if 0 <= x < w and 0 <= y < h else (0, 0, 0, 0)

    for y in range(h):
        for x in range(w):
            P = p(x, y)
            A, B, Cc, D = p(x, y - 1), p(x + 1, y), p(x - 1, y), p(x, y + 1)
            o[2 * x, 2 * y] = A if (Cc == A and Cc != D and A != B) else P
            o[2 * x + 1, 2 * y] = B if (A == B and A != Cc and B != D) else P
            o[2 * x, 2 * y + 1] = Cc if (D == Cc and D != B and Cc != A) else P
            o[2 * x + 1, 2 * y + 1] = D if (B == D and B != A and D != Cc) else P
    return out


def pip14(kind: str) -> Image.Image:
    """The tally's 14 px pip: a round medal, a 2 px rim lit from the top left, a four-pointed star in the middle."""
    im = Image.new("RGBA", (14, 14), (0, 0, 0, 0))
    px = im.load()
    cx = cy = 6.5
    for y in range(14):
        for x in range(14):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d > 6.9:
                continue
            lit = (x + y) < 12  # the top-left half of the rim catches the light
            if d > 5.9:
                s = 1  # ink outline
            elif d > 4.4:
                s = 4 if lit else 3  # the rim
            else:
                s = 3 if lit else 2  # the face
            px[x, y] = _step(kind, s, x, y)
    for k in range(-3, 4):  # the star: arms 3 px each way, brightest at the middle
        for (x, y) in ((6 + k, 6), (6, 6 + k)):
            px[x, y] = _step(kind, 5 if abs(k) <= 1 else 4, x, y)
    px[7, 7] = _step(kind, 4, 7, 7)  # a 1 px shadow under the star's middle (light from the top left)
    return im


def _step(kind: str, s: int, x: int, y: int) -> tuple[int, int, int, int]:
    """Steps 1 (ink) .. 5 (brightest) in the medal's ramp; opal picks its hue by angle round the 14 px pip's centre."""
    if kind == "silver":
        return rgb([INK, "4a4166", "766c98", "b5b4d0", WHITE][s - 1])
    if kind == "bone":
        return rgb([INK, BONE[3], BONE[4], BONE[5], BONE[6]][s - 1])
    ang = (math.atan2(y - 6.5, x - 6.5) + math.pi * 1.25) % (2 * math.pi)
    h = int(ang / (2 * math.pi) * 4) % 4
    return rgb([INK, OPAL_DIM[h], OPAL_DIM[h], OPAL[h], OPAL[0]][s - 1])


def card(w: int = 256, h: int = 160, rule_y: int = 24) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y in range(h):
        for x in range(w):
            # stepped corners: 3 px cut, the plate inside
            cut = min(x, y, w - 1 - x, h - 1 - y)
            corner = min(x, w - 1 - x) + min(y, h - 1 - y)
            if corner < 3:
                continue
            if cut == 0 or corner == 3:
                px[x, y] = rgb(INK)
            elif cut == 1 or corner == 4:
                px[x, y] = rgb(STEEL_C) if (y <= 1 or x <= 1) else rgb(LAV)  # light from the top left
            elif cut == 2:
                px[x, y] = rgb(INK)
            else:
                # the plate: night, a dusk ordered-dither band at the top (the header), no alpha
                if y < rule_y and (x + y) % 2 == 0 and y > 3:
                    px[x, y] = rgb(DUSK)
                else:
                    px[x, y] = rgb(NIGHT)
    # the header rule rule_y px down, steel over lavender, inset 12 px, with a wine lozenge at each end
    for x in range(14, w - 14):
        px[x, rule_y] = rgb(STEEL_C)
        px[x, rule_y + 1] = rgb(LAV)
    for lx in (12, w - 13):
        for dy, half in ((-2, 0), (-1, 1), (0, 2), (1, 1), (2, 0)):
            for dx in range(-half, half + 1):
                px[lx + dx, rule_y + 1 + dy] = rgb(WINE) if dy < 0 else rgb(WINE_D)
    # four small corner studs inside the frame
    for sx, sy in ((5, 5), (w - 6, 5), (5, h - 6), (w - 6, h - 6)):
        px[sx, sy] = rgb(STEEL_C)
    return im


def check(im: Image.Image, name: str) -> None:
    a = set(im.getchannel("A").tobytes())
    assert a <= {0, 255}, (name, a)
    cols = {im.getpixel((x, y))[:3] for y in range(im.height) for x in range(im.width) if im.getpixel((x, y))[3]}
    for g in ((255, 201, 52), (255, 240, 138)):
        assert g not in cols, (name, "gold")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    made = []
    for kind in ("bone", "silver", "opal"):
        for hit in (False, True):
            m = medal(kind, hit)
            n = f"medal_{kind}_32{'_hit' if hit else ''}.png"
            check(m, n)
            m.save(OUT / n)
            made.append((n, m))
        p = pip(kind)
        check(p, kind)
        p.save(OUT / f"medal_{kind}_8.png")
        made.append((f"medal_{kind}_8.png", p))
        # G (03:10): the bigger tally pip (14) and the card's 64 px stamp (the 32 redrawn at 2x by Scale2x: re-stepped, never blocks)
        p14 = pip14(kind)
        check(p14, kind + "14")
        p14.save(OUT / f"medal_{kind}_14.png")
        for hit in (False, True):
            m64 = scale2x(medal(kind, hit))
            check(m64, kind + "64")
            m64.save(OUT / f"medal_{kind}_64{'_hit' if hit else ''}.png")
    c = card()
    check(c, "card")
    c.save(OUT / "card_frame.png")
    cb = card(520, 260, 40)  # G: the results card as a moment, about 2x: native, the header rule 40 px down
    check(cb, "card_big")
    cb.save(OUT / "card_frame_big.png")
    pb_ = cb.copy()
    for i, kind in enumerate(("bone", "silver", "opal")):
        pb_.alpha_composite(Image.open(OUT / f"medal_{kind}_64.png"), (60 + i * 150, 90))
        pb_.alpha_composite(Image.open(OUT / f"medal_{kind}_64_hit.png"), (60 + i * 150, 170))
        pb_.alpha_composite(Image.open(OUT / f"medal_{kind}_14.png"), (24 + i * 20, 14))
    pb_.resize((520 * 2, 260 * 2), Image.NEAREST).save(ROOT / "proofs/r63/a/medals_big_2x.png")
    # the proof: the card with the three stamps on it and the pips beside, at 3x
    proof = c.copy()
    for i, kind in enumerate(("bone", "silver", "opal")):
        proof.alpha_composite(Image.open(OUT / f"medal_{kind}_32.png"), (40 + i * 64, 60))
        proof.alpha_composite(Image.open(OUT / f"medal_{kind}_32_hit.png"), (40 + i * 64, 100))
        proof.alpha_composite(Image.open(OUT / f"medal_{kind}_8.png"), (20 + i * 12, 8))
    proof.resize((256 * 3, 160 * 3), Image.NEAREST).save(ROOT / "proofs/r63/a/medals_3x.png")
    print("wrote", OUT, ROOT / "proofs/r63/a/medals_3x.png")


if __name__ == "__main__":
    main()
