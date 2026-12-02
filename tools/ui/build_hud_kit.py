"""Run 10 lane D: the HUD art kit, drawn in code with palette colours only (our own art, the same leather-and-gold look as the
Grimoire kit in tools/ui/build_ui_kit.py).

  python tools/ui/build_hud_kit.py

Writes assets/ui/hud/*.png (1 image px = 1 game px, alpha 0/255) and look sheets proofs/r10/d/hud_kit_1x.png / _3x.png.
Checks it prints: 0 off-palette pixels, alpha only 0/255.

Pieces (the HUD draws them at native size, fills by texture REGION, never scaled):
  bar_hp (96x12): a leather heart medallion, then an 80x6 well at (12,3). bar_hp_hit (cream rim, the hit flash), bar_hp_low (red rim).
  bar_mana (96x10): a violet gem, then an 80x4 well at (12,3). bar_mana_warn (red rim: a refused cast).
  fill_hp (80x6), fill_hp_ghost (the chunk just lost), fill_mana (80x4), fill_mana_flash.
  bar_flight (56x8): a small wing, a 44x3 well at (10,3); fill_flight (44x3).
  slot_weapon / slot_special (22x22, icon at 3,3), slot_ready (gold ring: the special is ready again).
  sp_<school> (16x16): the right-click glyph of each school; sp_locked.
  key_1..key_4, key_rmb: tiny key marks in the slots' corners.
  plate_9s (12x12, margin 4): toasts, prompts, name tags. badge_equipped (8x8). padlock (7x9). pip_on / pip_off (5x5).
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "ui" / "hud"
PROOF = ROOT / "proofs" / "r10" / "d"
PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
MASTER = {c["name"]: c["hex"] for c in PAL["master"]}
ALLOWED = {c["hex"].lower() for c in PAL["master"]} | {c["hex"].lower() for c in PAL["extended"]}
BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
CLEAR = (0, 0, 0, 0)


def rgb(name: str) -> tuple[int, int, int, int]:
    h = MASTER[name].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


INK, NIGHT, DUSK, MID, LAV, STEEL, WHITE = (rgb(n) for n in ("ink", "night", "dusk", "cloth_mid", "lavender", "steel", "white"))
G1, G2, G3, G4 = (rgb(f"ichor_{i}") for i in range(1, 5))
F1, F2, F3, F4 = (rgb(f"ferrum_{i}") for i in range(1, 5))
A1, A2, A3, A4 = (rgb(f"arcanum_{i}") for i in range(1, 5))
S1, S2, S3, S4 = (rgb(f"sagitta_{i}") for i in range(1, 5))
U2, U3, U4 = rgb("umbra_2"), rgb("umbra_3"), rgb("umbra_4")
L1, L2, L3 = rgb("leather_dark"), rgb("leather_mid"), rgb("leather_tan")


def put(im: Image.Image, rows: list[str], cmap: dict, ox: int = 0, oy: int = 0) -> None:
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in cmap:
                im.putpixel((ox + x, oy + y), cmap[ch])


def dither(im: Image.Image, box: tuple[int, int, int, int], base, grain, level: int) -> None:
    x0, y0, x1, y1 = box
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            im.putpixel((x, y), grain if BAYER4[y % 4][x % 4] < level else base)


def bevel(im: Image.Image, x0: int, y0: int, x1: int, y1: int, light, dark) -> None:
    d = ImageDraw.Draw(im)
    d.line([(x0, y0), (x1 - 1, y0)], fill=light)
    d.line([(x0, y0), (x0, y1 - 1)], fill=light)
    d.line([(x0 + 1, y1), (x1, y1)], fill=dark)
    d.line([(x1, y0 + 1), (x1, y1)], fill=dark)


# ------------------------------------------------------------------ bars
def bar(kind: str, rim: str = "normal") -> Image.Image:
    """A bar frame: a medallion cap (12 px) on the left, a leather strap round an 80 px well, a gold stud at the right end."""
    well_h = 6 if kind == "hp" else 4
    h = well_h + 6
    w = 96
    im = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(im)
    out = INK
    rim_c = {"normal": None, "hit": WHITE, "low": F3, "warn": F3}[rim]
    # the strap: ink outline, leather band, ink line round the well
    d.rectangle([9, 0, w - 2, h - 1], fill=out)
    d.rectangle([10, 1, w - 3, h - 2], fill=L2)
    d.line([(10, 1), (w - 4, 1)], fill=L3)
    d.line([(10, h - 2), (w - 3, h - 2)], fill=L1)
    d.rectangle([11, 2, w - 4, h - 3], fill=INK)
    well = (F1 if kind == "hp" else A1)
    dither(im, (12, 3, 91, 2 + well_h), INK, well, 6)
    # right end: a gold stud
    d.line([(w - 1, 2), (w - 1, h - 3)], fill=out)
    im.putpixel((w - 3, h // 2 - 1), G3)
    im.putpixel((w - 3, h // 2), G2)
    if rim_c is not None:
        d.line([(10, 0), (w - 2, 0)], fill=rim_c)
        d.line([(10, h - 1), (w - 2, h - 1)], fill=rim_c)
    # the medallion
    if kind == "hp":
        med = [
            "..oooooo...",
            ".oLLLLLLo..",
            "oLlo.o.oLo.",
            "oLo4o3oo2o.",
            "oLo4333o1o.",
            "oLo3332o1o.",
            "oLoo32oo1o.",
            "oLlLo1oL1o.",
            ".o1LLoLL1o.",
            "..o11111o..",
            "...ooooo...",
            "...........",
        ]
        cmap = {"o": INK, "L": L2, "l": L3, "1": L1, "2": F2, "3": F3, "4": F4, ".": None}
        cm = {k: v for k, v in cmap.items() if v is not None}
        if rim == "hit":
            cm.update({"3": WHITE, "4": WHITE, "2": F4})
        if rim == "low":
            cm.update({"L": F1, "l": F2, "1": INK})
        put(im, med, cm, 0, 0)
    else:
        med = [
            "....oo....",
            "...o44o...",
            "..o4433o..",
            ".oL3322Lo.",
            "..o3221o..",
            "...o11o...",
            "....oo....",
            "..........",
        ]
        cm = {"o": INK, "L": L3, "1": A1, "2": A2, "3": A3, "4": A4}
        if rim == "warn":
            cm.update({"1": F1, "2": F2, "3": F3, "4": F4})
        put(im, med, cm, 1, 1)
    return im


def fill(kind: str, variant: str = "normal") -> Image.Image:
    if kind == "flight":
        w, h, ramp = 44, 3, (S1, S2, S3, S4)
    elif kind == "hp":
        w, h, ramp = 80, 6, (F1, F2, F3, F4)
    else:
        w, h, ramp = 80, 4, (A1, A2, A3, A4)
    if variant == "ghost":
        ramp = (G2, G3, G4, WHITE)
    if variant == "flash":
        ramp = (STEEL, WHITE, WHITE, WHITE)
    im = Image.new("RGBA", (w, h), ramp[2])
    d = ImageDraw.Draw(im)
    d.line([(0, 0), (w - 1, 0)], fill=ramp[3])
    if h >= 4:
        d.line([(0, h - 1), (w - 1, h - 1)], fill=ramp[1])
    if h >= 6:
        dither(im, (0, h - 2, w - 1, h - 2), ramp[2], ramp[1], 8)
        for x in range(0, w, 3):  # a faint sheen under the light row
            if (x // 3) % 2 == 0:
                im.putpixel((x, 1), ramp[3])
    if kind == "hp" and variant == "normal":
        # Run 35 U item 4 (colour-blind health bar): under protanopia / deuteranopia the crimson body reads a dull khaki next to the leather and brass trim. A cream gloss row on top and
        # the light red row under it make the fill the brightest thing in the cluster (luminance 3x the trim, 17x the well) in every view; the ticks stay (shape). Palette colours only, never gold.
        d.line([(0, 0), (w - 1, 0)], fill=WHITE)
        d.line([(0, 1), (w - 1, 1)], fill=ramp[3])
    return im


def bar_flight() -> Image.Image:
    w, h = 56, 8
    im = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(im)
    d.rectangle([8, 1, w - 1, h - 2], fill=INK)
    d.rectangle([9, 2, w - 2, h - 3], fill=L2)
    d.rectangle([10, 3, 53, 5], fill=INK)
    dither(im, (10, 3, 53, 5), INK, S1, 6)
    wing = [
        "oo......",
        "o4oo....",
        ".o34oo..",
        ".o334oo.",
        "..o2334o",
        "..o1223o",
        "...o112o",
        "....ooo.",
    ]
    put(im, wing, {"o": INK, "1": S1, "2": S2, "3": S3, "4": S4}, 0, 0)
    return im


# ------------------------------------------------------------------ slots
def slot(kind: str) -> Image.Image:
    """22x22: ink edge, leather ring, gold corner studs, a dark dithered well (the icon sits at 3,3)."""
    w = h = 22
    im = Image.new("RGBA", (w, h), INK)
    d = ImageDraw.Draw(im)
    if kind == "ready":
        im = Image.new("RGBA", (w, h), CLEAR)
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, w - 1, h - 1], outline=G3)
        d.rectangle([1, 1, w - 2, h - 2], outline=G4)
        for cx, cy in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
            im.putpixel((cx, cy), CLEAR)
        return im
    bevel(im, 1, 1, w - 2, h - 2, L3, L1)
    d.rectangle([2, 2, w - 3, h - 3], fill=INK)
    dither(im, (3, 3, w - 4, h - 4), NIGHT, DUSK, 3)
    for cx, cy in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        im.putpixel((cx, cy), CLEAR)
    stud = G3 if kind == "weapon" else A3
    for cx, cy in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
        im.putpixel((cx, cy), stud)
    return im


DIGITS = {
    "1": [".o.", "oo.", ".o.", ".o.", "ooo"],
    "2": ["oo.", "..o", ".o.", "o..", "ooo"],
    "3": ["oo.", "..o", ".o.", "..o", "oo."],
    "4": ["o.o", "o.o", "ooo", "..o", "..o"],
}


def key_mark(ch: str) -> Image.Image:
    """A 5x7 key cap (gold-low face, cream digit) for the weapon slot's corner."""
    im = Image.new("RGBA", (5, 7), INK)
    ImageDraw.Draw(im).rectangle([1, 1, 3, 5], fill=G1)
    put(im, DIGITS[ch], {"o": WHITE}, 1, 1)
    return im


def key_rmb() -> Image.Image:
    """A 6x8 mouse with its right button lit."""
    rows = [
        ".oooo.",
        "oso44o",
        "oso44o",
        "oooooo",
        "osssso",
        "osssso",
        ".osso.",
        "..oo..",
    ]
    im = Image.new("RGBA", (6, 8), CLEAR)
    put(im, rows, {"o": INK, "s": STEEL, "4": G3})
    return im


# ------------------------------------------------------------------ right-click glyphs (16x16, one per school)
SP = {
    "ferrum": [  # a crescent slash with a spark
        "................",
        "..........oo....",
        "........oo44o...",
        "......oo433o....",
        ".....o4332o.....",
        "....o4322o......",
        "...o432o..o.....",
        "...o32o..o4o....",
        "..o432o...o.....",
        "..o32o..........",
        "..o32o..........",
        "..o321o.........",
        "...o21o.........",
        "...o211oo.......",
        "....oo11o.......",
        "......oo........",
    ],
    "arcanum": [  # a four-point star in a ring
        "................",
        ".......oo.......",
        ".....oo44oo.....",
        "....o2.44.2o....",
        "...o2..43..2o...",
        "...o..o43o..o...",
        "..o.oo4433oo.o..",
        "..o4444333332o..",
        "..o2223332221o..",
        "..o.oo3322oo.o..",
        "...o..o32o..o...",
        "...o1..32..1o...",
        "....o1.22.1o....",
        ".....oo22oo.....",
        ".......oo.......",
        "................",
    ],
    "sagitta": [  # a charged arrow, point up-right
        "................",
        "...........oooo.",
        "..........o444o.",
        "...........o43o.",
        "..........o4o3o.",
        ".........o4o.oo.",
        "........o3o.....",
        ".......o3o......",
        "......o3o.......",
        ".....o2o........",
        "..o.o2o.........",
        ".o2o2o..........",
        "..o21o..........",
        ".o2oo2o.........",
        "o1o..o1o........",
        ".o....o.........",
    ],
    "umbra": [  # a dagger-cut X
        "................",
        ".oo..........oo.",
        ".o4o........o4o.",
        "..o3o......o3o..",
        "...o3o....o3o...",
        "....o3o..o3o....",
        ".....o3oo3o.....",
        "......o44o......",
        "......o32o......",
        ".....o2oo2o.....",
        "....o2o..o2o....",
        "...o2o....o2o...",
        "..o1o......o1o..",
        ".o1o........o1o.",
        ".oo..........oo.",
        "................",
    ],
}


def sp_glyph(school: str) -> Image.Image:
    ramps = {"ferrum": (F1, F2, F3, F4), "arcanum": (A1, A2, A3, A4), "sagitta": (S1, S2, S3, S4), "umbra": (rgb("umbra_2"), U2, U3, U4)}
    r = ramps[school]
    im = Image.new("RGBA", (16, 16), CLEAR)
    put(im, SP[school], {"o": INK, "1": r[0], "2": r[1], "3": r[2], "4": r[3]})
    return im


def padlock() -> Image.Image:
    rows = [
        "..ooo..",
        ".o.s.o.",
        ".os.so.",
        "ooooooo",
        "oG4G4Go",
        "o4GoG4o",
        "oGGoGGo",
        "o11111o",
        "ooooooo",
    ]
    im = Image.new("RGBA", (7, 9), CLEAR)
    put(im, rows, {"o": INK, "s": STEEL, "G": G2, "4": G3, "1": G1})
    im.putpixel((2, 1), STEEL)
    im.putpixel((4, 1), STEEL)
    im.putpixel((3, 1), INK)
    return im


def sp_locked() -> Image.Image:
    im = Image.new("RGBA", (16, 16), CLEAR)
    lock = padlock()
    im.paste(lock, (4, 3), lock)
    return im


def badge() -> Image.Image:
    """8x8 corner tab: gold with an ink tick (equipped)."""
    rows = [
        "oooooooo",
        "o444444o",
        "o3333o3o",
        "o333o33o",
        "oo3o333o",
        "o3o3333o",
        "o222222o",
        "oooooooo",
    ]
    im = Image.new("RGBA", (8, 8), CLEAR)
    put(im, rows, {"o": INK, "4": G4, "3": G3, "2": G2})
    return im


def plate() -> Image.Image:
    """12x12 9-slice, margin 4: ink edge, leather ring, a night face; gold studs in the corners."""
    w = h = 12
    im = Image.new("RGBA", (w, h), INK)
    d = ImageDraw.Draw(im)
    bevel(im, 1, 1, w - 2, h - 2, L3, L1)
    d.rectangle([2, 2, w - 3, h - 3], fill=INK)
    d.rectangle([3, 3, w - 4, h - 4], fill=NIGHT)
    for cx, cy in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        im.putpixel((cx, cy), CLEAR)
    for cx, cy in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
        im.putpixel((cx, cy), G3)
    return im


def pip(on: bool) -> Image.Image:
    rows = ["..o..", ".o4o.", "o433o", ".o2o.", "..o.."] if on else ["..o..", ".omo.", "omddo", ".odo.", "..o.."]
    im = Image.new("RGBA", (5, 5), CLEAR)
    put(im, rows, {"o": INK, "4": A4, "3": A3, "2": A2, "m": MID, "d": DUSK})
    return im


# ------------------------------------------------------------------ Run 10 (lead, b3): one glyph per special (skill node id)
def _cells(shapes: list, size: int = 16) -> dict:
    """shapes: [(key, kind, args)] kind poly / line / ellipse / ring / dot, on a 16 grid, drawn in order at `size` px -> {(x, y): key}."""
    cells: dict = {}
    k = size / 16.0

    def sc(v):
        return [round(c * k) for c in v]
    for key, kind, args in shapes:
        im = Image.new("L", (size, size), 0)
        d = ImageDraw.Draw(im)
        if kind == "poly":
            args = [(round(x * k), round(y * k)) for (x, y) in args]
        elif kind in ("line",):
            args = tuple(sc(args[:4])) + ((max(1, round(args[4] * k)),) if len(args) > 4 else ())
        elif kind in ("ellipse", "ring"):
            args = tuple(sc(args))
        elif kind == "dot":
            args = [(min(size - 1, round(x * k)), min(size - 1, round(y * k))) for (x, y) in args]
        if kind == "poly":
            d.polygon(args, fill=255)
        elif kind == "line":
            d.line(args[:4], fill=255, width=args[4] if len(args) > 4 else 1)
        elif kind == "ellipse":
            d.ellipse(args, fill=255)
        elif kind == "ring":
            d.ellipse(args, outline=255)
        elif kind == "dot":
            for (x, y) in args:
                im.putpixel((x, y), 255)
        for y in range(size):
            for x in range(size):
                if im.getpixel((x, y)):
                    cells[(x, y)] = key
    return cells


def _glyph(cells: dict, ramp: tuple, size: int = 16) -> Image.Image:
    im = Image.new("RGBA", (size, size), CLEAR)
    for (x, y) in cells:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < size and 0 <= ny < size and (nx, ny) not in cells:
                im.putpixel((nx, ny), INK)
    cmap = {"1": ramp[0], "2": ramp[1], "3": ramp[2], "4": ramp[3], "w": WHITE, "s": STEEL}
    for (x, y), k in cells.items():
        im.putpixel((x, y), cmap[k])
    return im


SPECIALS = {
    # sword (ferrum)
    "sword_dash_slash": ("ferrum", [("s", "line", (5, 8, 14, 8)), ("w", "line", (6, 7, 13, 7)), ("2", "line", (3, 9, 5, 9)), ("3", "dot", [(4, 8), (3, 8)]),
                                    ("2", "line", (0, 4, 4, 4)), ("2", "line", (0, 12, 3, 12)), ("3", "line", (1, 6, 3, 6))]),
    "sword_spin": ("ferrum", [("3", "poly", [(2, 9), (1, 6), (3, 3), (6, 1), (10, 1), (13, 3), (11, 4), (9, 3), (6, 3), (4, 5), (4, 8)]),
                              ("4", "poly", [(15, 5), (14, 0), (10, 4)]), ("2", "poly", [(2, 9), (5, 9), (3, 13)]), ("s", "line", (6, 13, 13, 7, 2))]),
    "sword_cleave": ("ferrum", [("s", "poly", [(1, 1), (4, 1), (12, 9), (10, 11)]), ("w", "line", (3, 2, 10, 9)), ("2", "line", (0, 3, 2, 5, 2)),
                                ("4", "line", (12, 12, 15, 15)), ("4", "line", (13, 11, 15, 10)), ("4", "line", (11, 13, 10, 15))]),
    "sword_reaper": ("ferrum", [("2", "line", (4, 15, 11, 2, 2)), ("s", "poly", [(11, 1), (7, 0), (2, 1), (0, 5), (3, 3), (7, 2), (11, 3)]),
                                ("w", "line", (2, 2, 7, 1)), ("4", "dot", [(0, 5)])]),
    # magic (arcanum)
    "magic_beam": ("arcanum", [("3", "ellipse", (0, 5, 5, 10)), ("4", "dot", [(2, 7), (2, 8)]), ("3", "line", (5, 7, 15, 7)), ("w", "line", (5, 8, 15, 8)),
                               ("2", "line", (5, 9, 15, 9))]),
    "magic_pillar": ("arcanum", [("2", "poly", [(4, 1), (11, 1), (11, 3), (4, 3)]), ("3", "poly", [(6, 3), (9, 3), (9, 12), (6, 12)]), ("w", "line", (7, 4, 7, 11)),
                                 ("2", "poly", [(3, 12), (12, 12), (14, 15), (1, 15)]), ("4", "dot", [(2, 14), (13, 14)])]),
    "magic_starfall": ("arcanum", [("2", "line", (0, 0, 7, 7, 2)), ("4", "poly", [(10, 4), (11, 8), (15, 10), (11, 12), (10, 15), (9, 12), (5, 10), (9, 8)]),
                                   ("w", "dot", [(10, 10)])]),
    "magic_void": ("arcanum", [("3", "ellipse", (1, 1, 14, 14)), ("1", "ellipse", (3, 3, 12, 12)), ("2", "poly", [(7, 5), (10, 6), (9, 9), (7, 8)]),
                               ("4", "dot", [(4, 3), (3, 4)])]),
    # bow (sagitta)
    "bow_laser": ("sagitta", [("2", "line", (0, 12, 4, 8)), ("3", "line", (4, 8, 15, 8)), ("w", "line", (5, 7, 15, 7)), ("3", "line", (5, 6, 15, 6)),
                              ("4", "poly", [(2, 7), (5, 5), (5, 9)])]),
    "bow_ice": ("sagitta", [("3", "poly", [(2, 13), (11, 2), (14, 1), (13, 4), (4, 14)]), ("w", "line", (4, 12, 12, 3)), ("4", "dot", [(13, 2)])]),
    "bow_spirit": ("sagitta", [("3", "line", (1, 14, 12, 3)), ("2", "line", (1, 10, 9, 2)), ("2", "line", (5, 14, 13, 6)),
                               ("4", "poly", [(12, 1), (15, 0), (14, 3)]), ("4", "dot", [(9, 1), (14, 5)])]),
}


SPECIAL_DIR = ROOT / "assets" / "ui" / "icons" / "specials"


def special_glyphs() -> dict:
    """The MASTER set (lead, b3): assets/ui/icons/specials/<node id>_16.png (the HUD slot) and _12.png (the skill pages); the HUD kit
    keeps a copy as sp_<node id>.png."""
    ramps = {"ferrum": (F1, F2, F3, F4), "arcanum": (A1, A2, A3, A4), "sagitta": (S1, S2, S3, S4)}
    SPECIAL_DIR.mkdir(parents=True, exist_ok=True)
    out = {}
    for k, (school, shapes) in SPECIALS.items():
        for size in (16, 12):
            g = _glyph(_cells(shapes, size), ramps[school], size)
            g.save(SPECIAL_DIR / f"{k}_{size}.png")
            if size == 16:
                out["sp_" + k] = g
    return out


def check(name: str, im: Image.Image) -> list[str]:
    errs = []
    for p in im.getdata():
        if p[3] not in (0, 255):
            errs.append(f"{name}: alpha {p[3]}")
            break
        if p[3] == 255 and ("#%02x%02x%02x" % p[:3]) not in ALLOWED:
            errs.append(f"{name}: off palette {p[:3]}")
            break
    return errs


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    parts: dict[str, Image.Image] = {
        "bar_hp": bar("hp"), "bar_hp_hit": bar("hp", "hit"), "bar_hp_low": bar("hp", "low"),
        "bar_mana": bar("mana"), "bar_mana_warn": bar("mana", "warn"),
        "fill_hp": fill("hp"), "fill_hp_ghost": fill("hp", "ghost"), "fill_mana": fill("mana"), "fill_mana_flash": fill("mana", "flash"),
        "bar_flight": bar_flight(), "fill_flight": fill("flight"),
        "slot_weapon": slot("weapon"), "slot_special": slot("special"), "slot_ready": slot("ready"),
        "key_1": key_mark("1"), "key_2": key_mark("2"), "key_3": key_mark("3"), "key_4": key_mark("4"), "key_rmb": key_rmb(),
        "sp_ferrum": sp_glyph("ferrum"), "sp_arcanum": sp_glyph("arcanum"), "sp_sagitta": sp_glyph("sagitta"), "sp_umbra": sp_glyph("umbra"),
        "sp_locked": sp_locked(), "padlock": padlock(), "badge_equipped": badge(), "plate_9s": plate(),
        "pip_on": pip(True), "pip_off": pip(False),
    }
    parts.update(special_glyphs())
    errs: list[str] = []
    for name, im in parts.items():
        errs += check(name, im)
        im.save(OUT / f"{name}.png")
    # look sheet
    pad = 4
    sw = sum(im.width + pad for im in parts.values()) + pad
    sheet = Image.new("RGBA", (min(sw, 640), 200), rgb("dusk"))
    x, y, rowh = pad, pad, 0
    for im in parts.values():
        if x + im.width + pad > sheet.width:
            x, y = pad, y + rowh + pad
            rowh = 0
        sheet.paste(im, (x, y), im)
        x += im.width + pad
        rowh = max(rowh, im.height)
    sheet = sheet.crop((0, 0, sheet.width, y + rowh + pad))
    sheet.save(PROOF / "hud_kit_1x.png")
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(PROOF / "hud_kit_3x.png")
    print(f"{len(parts)} parts -> {OUT}; errors: {errs if errs else 0}")


if __name__ == "__main__":
    main()
