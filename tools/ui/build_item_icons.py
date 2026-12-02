"""Run 10 lane D: every Grimoire item icon redrawn in ONE style (GG: "the icons are a little confusing at times").

  python tools/ui/build_item_icons.py

Style: 16x16, a 1 px ink outline, light from the top left, at most 4 tones of the item's OWN ramp (the dye it puts on him, its
layer's colours), the shape centred in 14x14 so every icon has the same weight. Armour is the hero's own coat silhouette in the
armour's dye, with one detail that names it (plate pauldrons, a ranger's hood and belt, the long violet robe, the gold rim);
weapons and socket items are their layer sprite's shape (sword, bow, the casting hand, the wings).
Writes assets/ui/icons/r10/<item id>.png, and the critic sheets proofs/r10/d/icons.png (names under) and icons_blind.png (no names,
shuffled order, a number under each: the key is printed).
"""
from __future__ import annotations

import json
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "ui" / "icons" / "r10"
PROOF = ROOT / "proofs" / "r10" / "d"
PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
MASTER = {c["name"]: c["hex"] for c in PAL["master"]}
ALLOWED = {c["hex"].lower() for c in PAL["master"]}


def rgb(name: str) -> tuple[int, int, int, int]:
    h = MASTER[name].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def ramp(name: str) -> list:
    return [(int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255) for h in PAL["ramps"][name]]


INK = rgb("ink")
STEEL = ramp("steel")  # cloth_mid, lavender, steel, white
CLOTH = ramp("hero_cloth")  # night, dusk, cloth_mid, lavender
LEATHER = ramp("hero_leather")
FERRUM, SAGITTA, ARCANUM, UMBRA, ICHOR, ENEMY = (ramp(n) for n in ("ferrum", "sagitta", "arcanum", "umbra", "ichor", "enemy"))
SKIN = ramp("hero_skin")

# ------------------------------------------------------------------ drawings: 16 rows of 16; '.' = clear, 'o' = ink
ICONS: dict[str, tuple[list[str], dict]] = {}

ICONS["ferrum"] = ([  # the Ferrum sword: steel blade up-right, red guard, leather grip, a red pommel gem
    "............ooo.",
    "...........o44o.",
    "..........o432o.",
    ".........o432o..",
    "........o432o...",
    ".......o432o....",
    "......o432o.....",
    "..oo.o432o......",
    "..oRoo32o.......",
    "...oRRoo........",
    "....oRRo........",
    "...oLooRo.......",
    "..oLLo.oRo......",
    ".oLLo...oo......",
    "oGLo............",
    ".oo.............",
], {"2": STEEL[0], "3": STEEL[2], "4": STEEL[3], "R": FERRUM[2], "L": LEATHER[1], "G": FERRUM[3]})

ICONS["sagitta"] = ([  # the Sagitta bow: a recurve, teal tips, a pale string, an arrow nocked
    ".....oo.........",
    "....o44o........",
    "....o3o.o.......",
    "...o3o..so......",
    "...o2o...so.....",
    "..o2o.....so....",
    "..oLo......so...",
    "..oLo..oooooso..",
    "..oLo.oAAAAAAAo.",
    "..oLo..oooooso..",
    "..o2o......so...",
    "...o2o....so....",
    "...o3o...so.....",
    "....o3o.so......",
    "....o44o........",
    ".....oo.........",
], {"2": SAGITTA[1], "3": SAGITTA[2], "4": SAGITTA[3], "L": LEATHER[1], "s": STEEL[2], "A": LEATHER[2]})

ICONS["arcanum"] = ([  # Arcanum: a raised open hand with a violet flame over the palm
    "......o44o......",
    ".....o4334o.....",
    "....o433334o....",
    "....o432234o....",
    ".....o4224o.....",
    "......oooo......",
    "...o.o.o.o......",
    "..oSoSoSoSo.....",
    "..oSoSoSoSo.....",
    "..oSoSoSoSo.oo..",
    "..oSSSSSSSSoSSo.",
    "..oSSSSSSSSSSo..",
    "..osSSSSSSSSo...",
    "...osSSSSSso....",
    "....ossssso.....",
    ".....ooooo......",
], {"2": ARCANUM[1], "3": ARCANUM[2], "4": ARCANUM[3], "S": SKIN[1], "s": SKIN[0]})


def coat(detail: str) -> list[str]:
    """The hero's coat silhouette (collar, shoulders, a coat skirt with a split) with one naming detail."""
    base = [
        "................",
        ".....oooooo.....",
        "....oHhhhhHo....",
        "..ooH2o..o2Hoo..",
        ".o332o.oo.o233o.",
        ".o33o2o22o2o33o.",
        ".o32o222222o23o.",
        ".o32o222222o23o.",
        ".o2oo222222oo2o.",
        ".oo.o2222222o.o.",
        "....o2222o22o...",
        "....o2221o21o...",
        "...o2221oo221o..",
        "...o2221oo221o..",
        "...o1111oo1111o.",
        "...oooooooooooo.",
    ]
    rows = [list(r) for r in base]
    if detail == "trim":  # Academy Coat: gold trim down the front and on the hem
        for y in range(5, 14):
            if rows[y][7] == "2":
                rows[y][7] = "T"
        for x in range(4, 15):
            if rows[14][x] == "1":
                rows[14][x] = "T"
    if detail == "plate":  # Ferrum Plate: big steel pauldrons and a breastplate ridge, red tassets
        for y, x in ((3, 3), (3, 4), (3, 11), (3, 12), (4, 2), (4, 3), (4, 12), (4, 13)):
            rows[y][x] = "P"
        for y in (5, 6, 7):
            rows[y][7] = "P"
            rows[y][8] = "4"
        for x in range(4, 15):
            if rows[11][x] in "12":
                rows[11][x] = "R"
    if detail == "hood":  # Ranger Leathers: a hood behind the collar and a leather belt with a buckle
        rows[0] = list("....oooooooo....")
        rows[1] = list("...oHHHHHHHHo...")
        rows[2] = list("...oHhhhhhhHo...")
        for x in range(5, 12):
            rows[8][x] = "B"
        rows[8][8] = "b"
    if detail == "robe":  # Arcanum Vestments: a long robe (no split) and a pale star on the chest
        for y in (10, 11, 12, 13):
            rows[y] = list("....o222222222o." if y < 12 else "...o22222222222o")
        rows[14] = list("...o11111111111o")
        rows[6][7] = "4"
        rows[5][7] = "3"
        rows[7][7] = "3"
        rows[6][6] = "3"
        rows[6][8] = "3"
    if detail == "rim":  # Ichor-Touched: a bright rim down the edges (the glow) and gold drips
        for y in range(4, 15):
            for x in range(16):
                if rows[y][x] in "123" and (rows[y][x - 1] == "o" or rows[y][x + 1] == "o"):
                    rows[y][x] = "4"
    return ["".join(r) for r in rows]


def coat_map(r: list, collar, extra: dict) -> dict:
    m = {"1": r[0], "2": r[1], "3": r[2], "4": r[3], "H": collar[1], "h": collar[2]}
    m.update(extra)
    return m


# Run 10 (critic, b1): each armour has its OWN silhouette, not one torso in five colours.
ICONS["academy_robes"] = ([  # Academy Coat: a long open coat, a turned-down collar, gold trim down both lapels, the skirt split
    "................",
    "....oooooooo....",
    "...o4o3333o4o...",
    "..o43oTooTo34o..",
    ".o433oT33To334o.",
    ".o33o3T33T3o33o.",
    ".o32o3T33T3o23o.",
    ".o32o3T33T3o23o.",
    ".ooo.3T33T3.ooo.",
    "....o3T33T3o....",
    "....o3T3oT3o....",
    "...o32T3oT23o...",
    "...o32T3oT23o...",
    "...o22T2oT22o...",
    "...oTTTooTTTo...",
    "...ooooooooooo..",
], {"2": CLOTH[2], "3": CLOTH[3], "4": STEEL[2], "T": ICHOR[2]})

ICONS["ferrum_plate"] = ([  # Ferrum Plate: wide round pauldrons, a ridged breastplate, a red skirt of tassets; short, no coat
    "................",
    "................",
    ".oooo.oooo.oooo.",
    "o4443o4444o3444o",
    "o4332o4334o2334o",
    "o3322o3443o2233o",
    ".ooo.o3443o.ooo.",
    ".....o3443o.....",
    ".....o2332o.....",
    "....oooooooo....",
    "....oRrRrRrRo...",
    "....oRrRrRrRo...",
    "....orRrooRro...",
    "....oooo..oooo..",
    "................",
    "................",
], {"2": STEEL[0], "3": STEEL[1], "4": STEEL[3], "R": FERRUM[2], "r": FERRUM[1]})

ICONS["ranger_leathers"] = ([  # Ranger Leathers: a pointed hood up, a short teal tunic, a leather belt and buckle, a quiver strap
    ".......oo.......",
    "......o33o......",
    ".....o3223o.....",
    "....o32oo23o....",
    "....o2o..o2o....",
    "...oo2oooo2oo...",
    "..o2222L22222o..",
    ".o222222L2222o..",
    ".o2o1222L22o2o..",
    ".ooo12222L2oooo.",
    "...oBBBBbBBBo...",
    "...o1222222Lo...",
    "...o11222221o...",
    "...o1o1oo1o1o...",
    "...oooooooooo...",
    "................",
], {"1": SAGITTA[0], "2": SAGITTA[1], "3": SAGITTA[2], "L": LEATHER[2], "B": LEATHER[1], "b": ICHOR[3]})

ICONS["arcanum_vestments"] = ([  # Arcanum Vestments: a tall pointed collar, narrow shoulders, a bell robe to the floor, a pale star
    "......o..o......",
    ".....o3oo3o.....",
    ".....o32233o....",
    "....o322223o....",
    "...o32224223o...",
    "...o3224442o....",
    "...o32224223o...",
    "..o3222242223o..",
    "..o3222222223o..",
    "..o32222222223o.",
    ".o322222222223o.",
    ".o322222222223o.",
    ".o3222222222223o",
    "o32111111111123o",
    "oooooooooooooooo",
    "................",
], {"1": ARCANUM[0], "2": ARCANUM[1], "3": ARCANUM[2], "4": ARCANUM[3]})

ICONS["ichor_touched"] = ([  # Ichor-Touched: a coat with a spiked gold collar, a glowing rim, gold drops falling from the hem
    "...o.o....o.o...",
    "..o4o4oooo4o4o..",
    "..o44433334444o.",
    ".o4322o22o2234o.",
    ".o43o2222222o34o",
    ".o4o222222222o4o",
    ".o4o222222222o4o",
    ".oo.o2222222o.oo",
    "....o4222224o...",
    "....o4222224o...",
    "...o42221222o...",
    "...o42221224o...",
    "...o44441444o...",
    "...oooo.o.ooo...",
    "....o4o..o4o....",
    ".....o....o.....",
], {"1": ICHOR[0], "2": ICHOR[1], "3": ICHOR[2], "4": ICHOR[3]})

ICONS["ember_greaves"] = ([  # the boots in their orange dye, a glowing sole, a flame tongue at the heel
    "................",
    "....oooooo......",
    "....o4333o......",
    "....o3222o......",
    "....o3222o......",
    "....o3222o......",
    "....oGGGGo......",
    "....o3222o......",
    "...Fo3222o......",
    "..F4o32222ooo...",
    "..oFo322222220o.",
    "...o3222222222o.",
    "...o2222222221o.",
    "...oSSSSSSSSSSo.",
    "....oooooooooo..",
    "................",
], {"2": UMBRA[1], "3": UMBRA[2], "4": UMBRA[3], "1": UMBRA[0], "0": UMBRA[0], "G": ICHOR[2], "S": ICHOR[3], "F": ICHOR[2]})

# Run 16 D: Run 15's three boots in the one style (the same boot as the Ember Greaves, each in its own dye, one detail that names it)
ICONS["gale_boots"] = ([  # teal boots, a pale band, a small white wing at the heel
    "................",
    "....oooooo......",
    "....o4333o......",
    "....o3222o......",
    "....o3222o......",
    "....o3222o......",
    "....oGGGGo......",
    ".oo.o3222o......",
    "oWWoo3222o......",
    ".oWWo32222ooo...",
    "..ooo322222220o.",
    "...o3222222222o.",
    "...o2222222221o.",
    "...oSSSSSSSSSSo.",
    "....oooooooooo..",
    "................",
], {"2": SAGITTA[1], "3": SAGITTA[2], "4": SAGITTA[3], "1": SAGITTA[0], "0": SAGITTA[0], "G": STEEL[3], "S": SAGITTA[3], "W": STEEL[3]})

ICONS["anchor_greaves"] = ([  # heavy iron greaves: a wide shaft, a riveted band, a thick dark sole two pixels deep
    "................",
    "...oooooooo.....",
    "...o443333o.....",
    "...o432222o.....",
    "...o432222o.....",
    "...oBoBoBoo.....",
    "...o432222o.....",
    "...o432222o.....",
    "...o432222oooo..",
    "...o4322222222o.",
    "...o3222222222o.",
    "..oDDDDDDDDDDDDo",
    "..oDDDDDDDDDDDDo",
    "..oooooooooooooo",
    "................",
    "................",
], {"2": STEEL[1], "3": STEEL[2], "4": STEEL[3], "B": STEEL[3], "D": STEEL[0]})

ICONS["veilwalkers"] = ([  # violet boots whose sole comes apart into the air they walk on
    "................",
    "....oooooo......",
    "....o4333o......",
    "....o3222o......",
    "....o3222o......",
    "....o3222o......",
    "....oVVVVo......",
    "....o3222o......",
    "....o3222o......",
    "....o32222ooo...",
    "...oo322222220o.",
    "...o3222222222o.",
    "...o2222222221o.",
    "....o1o1o1o1o1..",
    "...1...1...1....",
    "................",
], {"2": ARCANUM[1], "3": ARCANUM[2], "4": ARCANUM[3], "1": ARCANUM[0], "0": ARCANUM[0], "V": STEEL[3]})

ICONS["seraph_wings"] = ([  # a pair of white wings, feathers hanging
    "................",
    ".oo..........oo.",
    "o44oo......oo44o",
    "o3444oo..oo4443o",
    ".o33444oo44433o.",
    ".o233344443332o.",
    "..o2333oo3332o..",
    "..o2o23oo32o2o..",
    "...oo2o..o2oo...",
    "...o2o....o2o...",
    "...oo......oo...",
    "................",
    "................",
    "................",
    "................",
    "................",
], {"2": STEEL[1], "3": STEEL[2], "4": STEEL[3]})

ICONS["veil_hollow"] = ([  # Veil of the Hollow: a deep hood, a void inside with two pale eyes, a ragged hem
    ".....oooooo.....",
    "....o233332o....",
    "...o23oooo32o...",
    "..o23o....o32o..",
    "..o2o.e..e.o2o..",
    "..o2o......o2o..",
    "..o23o....o32o..",
    "..o223oooo322o..",
    "..o2223333222o..",
    "..o1222222221o..",
    "..o1222222221o..",
    "..o1122222211o..",
    "..o1121221211o..",
    "..oo1o1oo1o1oo..",
    "...o.o.oo.o.o...",
    "................",
], {"1": ARCANUM[1], "2": CLOTH[2], "3": ARCANUM[2], "e": ARCANUM[3]})

ICONS["storm_choker"] = ([  # Storm Choker: a stiff collar seen from the front (a neck band), a yellow lightning bolt at the throat
    "................",
    "...oooooooooo...",
    "..o3ssssssss3o..",
    ".o32oooooooo23o.",
    ".o2o........o2o.",
    ".o32o......o23o.",
    "..o32oooooo23o..",
    "...oo333333oo...",
    ".....oo44oo.....",
    "......o44o......",
    ".....o44oo......",
    "....o4444o......",
    "....ooo44o......",
    "......o4o.......",
    "......oo........",
    "................",
], {"2": SAGITTA[0], "3": SAGITTA[1], "s": STEEL[2], "4": ICHOR[3]})

ICONS["grave_lantern"] = ([  # Grave Lantern: an iron lantern with a green grave-fire inside
    "......oooo......",
    ".....o.oo.o.....",
    "......oooo......",
    ".....o3333o.....",
    "....oooooooo....",
    "....o2o..o2o....",
    "....o2oGGo2o....",
    "....o2GggGo2....",
    "....o2GgWgG2o...",
    "....o2GgggG2o...",
    "....o2oGGGo2o...",
    "....oooooooo....",
    ".....o3333o.....",
    "......oooo......",
    "................",
    "................",
], {"2": STEEL[0], "3": STEEL[1], "G": ENEMY[1], "g": ENEMY[2], "W": ENEMY[3]})

ICONS["quick_draw_cord"] = ([  # Quick-Draw Cord: a coiled bowstring, its loop end, a teal speed tick
    "................",
    "......oooo......",
    "....oo3333oo....",
    "...o33oooo33o...",
    "..o3oo3333oo3o..",
    "..o3o3oooo3o3o..",
    "..o3o3o..o3o3o..",
    "..o3o3oo.o3o3o..",
    "..o3oo33oo3o3o..",
    "...o33ooo33oo3o.",
    "....oo3333oo.o3o",
    "......oooo....oo",
    "..oo.oo.........",
    ".o44o44o........",
    "..oo.oo.........",
    "................",
], {"3": LEATHER[2], "4": SAGITTA[2]})

# ICONS["ropemakers_fletching"] is drawn by feather_icons() below

# ICONS["gale_quill"] is drawn by feather_icons() below

ICONS["skystep_anklet"] = ([  # Skystep Anklet: a bare foot and ankle (side view), a teal band round the ankle, a white wing at the heel
    "......oooo......",
    "......oSSo......",
    "......oSso......",
    "......oSso......",
    "..oo.oTTTTo.....",
    ".oWWooTttTo.....",
    "oWWWWoTTTTo.....",
    ".ooWWoSSsso.....",
    "...ooSSSSso.....",
    ".....oSSSSsoo...",
    ".....oSSSSSsso..",
    ".....oSSSSSSSsoo",
    "......osssssssso",
    ".......oooooooo.",
    "................",
    "................",
], {"S": SKIN[1], "s": SKIN[0], "T": SAGITTA[2], "t": SAGITTA[3], "W": STEEL[3]})


def outline(cells: dict) -> list[str]:
    """cells {(x, y): key} -> 16 rows with an ink outline round every filled cell (4-neighbours)."""
    rows = [["."] * 16 for _ in range(16)]
    for (x, y), k in cells.items():
        if 0 <= x < 16 and 0 <= y < 16:
            rows[y][x] = k
    for (x, y) in list(cells):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < 16 and 0 <= ny < 16 and rows[ny][nx] == ".":
                rows[ny][nx] = "o"
    return ["".join(r) for r in rows]


def raster(polys: list[tuple[str, list[tuple[float, float]]]], lines: list[tuple[str, tuple[int, int, int, int]]]) -> dict:
    """Polygons then 1 px lines, rasterised on a 16x16 grid -> cells {(x, y): key} (later items win)."""
    cells: dict = {}
    for key, pts in polys:
        im = Image.new("L", (16, 16), 0)
        ImageDraw.Draw(im).polygon(pts, fill=255)
        for y in range(16):
            for x in range(16):
                if im.getpixel((x, y)):
                    cells[(x, y)] = key
    for key, (x0, y0, x1, y1) in lines:
        im = Image.new("L", (16, 16), 0)
        ImageDraw.Draw(im).line([(x0, y0), (x1, y1)], fill=255)
        for y in range(16):
            for x in range(16):
                if im.getpixel((x, y)):
                    cells[(x, y)] = key
    return cells


def feather_icons() -> None:
    # Gale Quill: a broad white feather on a diagonal (light side up-left), its grey shaft, a leather nib, a teal wind curl
    cells = raster([("4", [(3, 10), (6, 4), (11, 1), (13, 1), (12, 5), (9, 9)]),
                    ("3", [(4, 11), (9, 9), (12, 5), (13, 2), (14, 3), (12, 8), (7, 12)])],
                   [("s", (3, 12, 13, 2)), ("L", (1, 14, 3, 12))])
    rows = [list(r) for r in outline(cells)]
    for (x, y) in ((9, 13), (10, 14), (11, 14), (12, 13), (12, 12), (11, 11)):
        if rows[y][x] == ".":
            rows[y][x] = "w"
    ICONS["gale_quill"] = (["".join(r) for r in rows], {"3": STEEL[2], "4": STEEL[3], "s": STEEL[0], "L": LEATHER[1], "w": SAGITTA[2]})
    # Rope-Maker's Fletching: a whole arrow on a diagonal, its tail with two oversized red vanes and a rope binding, a small head
    cells = raster([("4", [(1, 10), (4, 7), (8, 7), (5, 10)]), ("3", [(5, 14), (8, 11), (8, 7), (5, 10)]),
                    ("H", [(12, 1), (15, 0), (14, 4)])],
                   [("A", (2, 13, 13, 2)), ("R", (6, 9, 7, 8)), ("n", (1, 14, 2, 13))])
    ICONS["ropemakers_fletching"] = (outline(cells), {"3": FERRUM[1], "4": FERRUM[2], "A": LEATHER[2], "R": ICHOR[2], "H": STEEL[2], "n": STEEL[3]})


feather_icons()


SKY_WING: set = set()  # Run 10: the anklet carries its own colours now


def draw(id_: str) -> Image.Image:
    rows, cmap = ICONS[id_]
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r[:16]):
            if ch == ".":
                continue
            c = INK if ch == "o" else cmap.get(ch)
            if c is None:
                raise ValueError(f"{id_}: unknown key {ch!r}")
            if id_ == "skystep_anklet" and (x, y) in SKY_WING and ch != "o":
                c = SAGITTA[2] if ch in "34" else SAGITTA[1]
            im.putpixel((x, y), c)
    return im


def ring() -> Image.Image:
    """A generic accessory for the empty accessory slots' silhouette: a ring with a gem."""
    rows = [
        "................", "......oooo......", ".....o3333o.....", "......o33o......", "....oooooooo....", "...o33oooo33o...",
        "..o3o......o3o..", "..o3o......o3o..", "..o3o......o3o..", "..o3o......o3o..", "...o33oooo33o...", "....oooooooo....",
        "................", "................", "................", "................",
    ]
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x, y), INK if ch == "o" else STEEL[1])
    return im


def _rows_img(rows: list[str]) -> Image.Image:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x, y), INK if ch == "o" else STEEL[1])
    return im


def amulet() -> Image.Image:
    """An amulet: a cord in a V and a round pendant."""
    return _rows_img([
        "..o..........o..", "..o3o......o3o..", "...o3o....o3o...", "....o3o..o3o....", ".....o3oo3o.....", "......o33o......",
        ".....oooooo.....", "....o333333o....", "...o33oooo33o...", "...o3o3333o3o...", "...o3o3333o3o...", "...o33oooo33o...",
        "....o333333o....", ".....oooooo.....", "................", "................"])


def charm() -> Image.Image:
    """A charm: a small hanging bell / talisman on a ring."""
    return _rows_img([
        "................", "......oooo......", ".....o3oo3o.....", "......oooo......", ".......oo.......", "......o33o......",
        ".....o3333o.....", "....o333333o....", "....o33oo33o....", "....o33oo33o....", "...o33333333o...", "...oooooooooo...",
        "......o33o......", ".......oo.......", "................", "................"])


def check(name: str, im: Image.Image) -> list[str]:
    errs = []
    for p in im.get_flattened_data():
        if p[3] not in (0, 255):
            errs.append(f"{name}: alpha {p[3]}")
            break
        if p[3] == 255 and ("#%02x%02x%02x" % p[:3]) not in ALLOWED:
            errs.append(f"{name}: off palette {p[:3]}")
            break
    return errs


def sheet(ims: list[tuple[str, Image.Image]], labels: list[str], path: Path, scale: int = 4) -> None:
    cell_w, cell_h = 96, 30
    cols = 6
    rows = (len(ims) + cols - 1) // cols
    bg = rgb("dusk")
    big = Image.new("RGBA", (cols * cell_w * scale // 4 * 1, 1), bg)
    out = Image.new("RGBA", (cols * cell_w, rows * (16 * scale + 22) + 8), bg)
    d = ImageDraw.Draw(out)
    try:
        font = ImageFont.truetype("arial.ttf", 11)
    except OSError:
        font = ImageFont.load_default()
    for i, ((_, im), lab) in enumerate(zip(ims, labels)):
        cx = (i % cols) * cell_w + (cell_w - 16 * scale) // 2
        cy = (i // cols) * (16 * scale + 22) + 6
        well = Image.new("RGBA", (16 * scale + 8, 16 * scale + 8), rgb("night"))
        out.paste(well, (cx - 4, cy - 4))
        out.paste(im.resize((16 * scale, 16 * scale), Image.NEAREST), (cx, cy), im.resize((16 * scale, 16 * scale), Image.NEAREST))
        tw = d.textlength(lab, font=font)
        d.text(((i % cols) * cell_w + (cell_w - tw) / 2, cy + 16 * scale + 5), lab, fill=(248, 242, 224, 255), font=font)
    del big
    out.save(path)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    gear = json.loads((ROOT / "data" / "gear.json").read_text(encoding="utf-8"))
    names = {r["id"]: r["name"] for r in gear["items"]}
    errs: list[str] = []
    made: list[tuple[str, Image.Image]] = []
    for r in gear["items"]:
        if r["id"] not in ICONS:
            errs.append(f"{r['id']}: no drawing")
            continue
        im = draw(r["id"])
        errs += check(r["id"], im)
        im.save(OUT / f"{r['id']}.png")
        made.append((r["id"], im))
    # empty-slot silhouettes: the shape of what fits, flat grey (cloth_mid) with a dusk edge, no detail
    sil_of = {"weapon_main": "ferrum", "weapon_alt": "arcanum", "armor": "academy_robes", "boots": "ember_greaves",
              "acc1": "_ring", "acc2": "_amulet", "acc3": "_charm", "acc": "_ring"}
    mid, edge = CLOTH[3], CLOTH[2]  # Run 10 (critic b2): ~30 % lighter (lavender on cloth_mid)
    for kind, src in sil_of.items():
        im = {"_ring": ring, "_amulet": amulet, "_charm": charm}[src]() if src.startswith("_") else draw(src)
        out = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        for y in range(16):
            for x in range(16):
                p = im.getpixel((x, y))
                if p[3] == 255:
                    out.putpixel((x, y), edge if p[:3] == INK[:3] else mid)
        errs += check("sil_" + kind, out)
        out.save(OUT / f"sil_{kind}.png")
    sheet(made, [names[i] for i, _ in made], PROOF / "icons.png")
    order = list(range(len(made)))
    random.Random(10).shuffle(order)
    blind = [made[i] for i in order]
    sheet(blind, [f"#{n + 1}" for n in range(len(blind))], PROOF / "icons_blind.png")
    (PROOF / "icons_blind_key.txt").write_text("\n".join(f"#{n + 1} = {names[made[i][0]]}" for n, i in enumerate(order)) + "\n", encoding="utf-8")
    print(f"{len(made)} icons -> {OUT}; problems: {errs if errs else 0}")


if __name__ == "__main__":
    main()
