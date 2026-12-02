#!/usr/bin/env python3
"""Run 12 lane D: the sword and bow forms and the item icons, drawn in code, pre-rotated OFFLINE with the sword's RotSprite (no scaling or rotating in the game).

    python tools/r12d_weapons.py [--sheet proofs/r12d/weapon_forms.png]

Writes assets/approved/hero_pl/forms/<id>/sword.png (32 cells, the same cell and grip as sword.json), .../<id>/bow_<state>.png (the same states and cells as
bow_layer.json) and assets/ui/icons/r10/<id>.png. Colours: the swords use only the `from` colours of data/weapon_looks.json ferrum (so the tier recolour works)
plus the leather grip; the bows keep the Ash Bow's colours.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
sys.path.insert(0, str(ROOT / "assets" / "wip" / "ranger_spike"))
from sword_layer import rotsprite, CELL, GRIP, ANGLES, STEP  # noqa: E402
import bow_layer as BL  # noqa: E402

OUT = ROOT / "assets" / "approved" / "hero_pl" / "forms"
ICONS = ROOT / "assets" / "ui" / "icons" / "r10"
COLUMNS = 16
CREAM, WHITE, TAN, GOLD = (217, 203, 176), (244, 238, 224), (184, 165, 138), (176, 141, 87)
LEATHER, LEATHER_D, INK = (107, 66, 48), (59, 34, 31), (11, 9, 18)
SAPPHIRE, SAPPHIRE_D = (70, 102, 224), (46, 39, 66)  # soul_ink
BLOOD, BLOOD_D = (224, 49, 74), (154, 29, 60)  # ferrum
DRAWS = [0] + list(range(8, 33))


def canvas() -> tuple[np.ndarray, "callable"]:
    im = np.zeros((CELL, CELL, 4), np.uint8)
    gx, gy = GRIP

    def put(x: int, y: int, c: tuple[int, int, int]) -> None:
        im[gy + y, gx + x] = (*c, 255)

    return im, put


def needle() -> np.ndarray:
    """The Whisper Rapier: a 1 px blade, longer than the longsword, a cup guard."""
    im, put = canvas()
    for x in range(-3, 1):
        put(x, 0, LEATHER)
    put(-4, 0, GOLD)
    for y, x in ((-3, 3), (-2, 2), (-1, 2), (0, 2), (1, 2), (2, 2), (3, 3), (4, 3)):  # the cup: blue steel (critic b2: its own accent)
        put(x, y, SAPPHIRE if y <= 1 else SAPPHIRE_D)
    put(3, -1, SAPPHIRE_D)
    put(3, 2, SAPPHIRE_D)
    for i in range(38):  # a 2 px blade (critic b2: a 1 px line vanishes in play): the top row bright, the lower one shaded, the point 1 px
        put(4 + i, 0, WHITE)  # critic b3: a highlight line down the whole blade
        if i < 35:
            put(4 + i, 1, TAN if i % 7 else GOLD)
    put(5, 0, SAPPHIRE)  # the blue run of the fuller by the guard
    put(6, 0, SAPPHIRE)
    put(7, 0, SAPPHIRE)
    return im


def cleaver() -> np.ndarray:
    """The Grave Cleaver: a heavy 6 px blade, straight-backed, broken off square, a plain bar guard."""
    im, put = canvas()
    for x in range(-5, 1):
        put(x, 0, LEATHER)
        put(x, 1, LEATHER_D)
    put(-6, 0, GOLD)
    put(-6, 1, TAN)
    for y in range(-4, 6):
        put(2, y, BLOOD if y <= 0 else BLOOD_D)
    L = 27
    for i in range(L):
        x = 3 + i
        put(x, -2, WHITE)  # critic b3: a bright edge, then the body stepping down to a dark belly
        put(x, -1, WHITE if i % 9 < 6 else CREAM)
        put(x, 0, CREAM)
        put(x, 1, TAN)
        put(x, 2, GOLD)
        if i < L - 3:
            put(x, 3, GOLD)
    for i in range(3, L - 5):  # a blood groove down the slab (critic b2: its own accent)
        put(3 + i, 0, BLOOD)
    for i in range(0, L - 4, 5):  # the notches in its edge
        im[GRIP[1] + 3, GRIP[0] + 3 + i + 2] = (0, 0, 0, 0)
    put(3 + L, -2, WHITE)
    put(3 + L, -1, CREAM)
    put(3 + L, 0, CREAM)
    return im


def sheet(m: np.ndarray) -> np.ndarray:
    cells = [rotsprite(m, k * STEP, GRIP) for k in range(ANGLES)]
    rows = [np.concatenate(cells[r * COLUMNS:(r + 1) * COLUMNS], axis=1) for r in range(ANGLES // COLUMNS)]
    return np.concatenate(rows, axis=0)


BOW_LOOK = {  # critic b2: each its own colours: (wood dark, wood, wood light, wrap, tip)
    "recurve_bow": ((139, 165, 138), (184, 165, 138), (217, 203, 176), (70, 102, 224), (176, 180, 208)),
    "war_bow": ((74, 65, 102), (118, 108, 152), (181, 180, 208), (224, 49, 74), (255, 122, 102)),  # critic b3: lighter limbs, a bright grip and tips
}
BOW_LOOK["recurve_bow"] = ((107, 66, 48), (184, 165, 138), (217, 203, 176), (70, 102, 224), (181, 180, 208))


def bow_master(draw: int, half: int, name: str) -> np.ndarray:
    old = BL.HALF, BL.WOOD_D, BL.WOOD, BL.WOOD_L, BL.WRAP, BL.TIP
    BL.WOOD_D, BL.WOOD, BL.WOOD_L, BL.WRAP, BL.TIP = BOW_LOOK[name]
    BL.HALF = half
    back = 3 if draw == 0 else 3 + round(4 * draw / 20)
    BL.STATES["_x"] = (back, draw)
    m, _ = BL.master("_x")
    del BL.STATES["_x"]
    BL.HALF, BL.WOOD_D, BL.WOOD, BL.WOOD_L, BL.WRAP, BL.TIP = old
    return m


def state_name(draw: int) -> str:
    return "rest" if draw == 0 else f"d{draw:02d}"


BOWS = {"recurve_bow": 11, "war_bow": 20}  # limb length from the grip: the Ash Bow is 15


def icon(cells: list[tuple[int, int, tuple[int, int, int]]]) -> Image.Image:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    for x, y, c in cells:
        px[x, y] = (*c, 255)
    out = im.copy()
    o = out.load()
    for y in range(16):
        for x in range(16):
            if px[x, y][3] == 0 and any(0 <= x + a < 16 and 0 <= y + b < 16 and px[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                o[x, y] = (*INK, 255)
    return out


def diag(n: int, x0: int, y0: int, c: tuple[int, int, int], w: int = 1) -> list:
    return [(x0 + i + d, y0 - i, c) for i in range(n) for d in range(w)]


ARC = [(0x2e, 0x22, 0x73), (0x5b, 0x47, 0xc9), (0x8f, 0x80, 0xf0), (0xd0, 0xc8, 0xff)]
TEAL = (46, 208, 190)
WOOD, WOOD_L = (107, 66, 48), (156, 106, 66)


def icons() -> dict[str, Image.Image]:
    out: dict[str, Image.Image] = {}
    out["whisper_rapier"] = icon(diag(11, 3, 12, CREAM) + [(2, 13, LEATHER), (1, 14, GOLD), (3, 11, GOLD), (2, 12, GOLD), (4, 13, GOLD), (14, 1, WHITE)])
    out["grave_cleaver"] = icon(diag(8, 5, 11, CREAM, 3) + diag(8, 4, 11, WHITE) + [(3, 12, LEATHER), (2, 13, LEATHER), (1, 14, GOLD), (3, 10, GOLD), (5, 12, GOLD), (4, 11, GOLD)])
    for name, half in (("recurve_bow", 4), ("war_bow", 7)):
        cells = [(8 - round(3 * (abs(y) / half) ** 2), 8 + y, WOOD_L if abs(y) < half - 1 else TEAL) for y in range(-half, half + 1)]
        cells += [(9 - round(3 * (abs(y) / half) ** 2), 8 + y, WOOD) for y in range(-half, half + 1)]
        cells += [(5, 8 + y, TAN) for y in range(-half, half + 1)]
        out[name] = icon(cells)
    circle = [(x, y) for y in range(16) for x in range(16)]
    orb = [(x, y, ARC[2] if (x - 8) ** 2 + (y - 8) ** 2 < 10 else ARC[1]) for x, y in circle if (x - 8) ** 2 + (y - 8) ** 2 < 22]
    out["moon_orb"] = icon(orb + [(6, 6, ARC[3]), (7, 6, ARC[3]), (6, 7, ARC[3])])
    ring = [(x, y, ARC[2]) for x, y in circle if 18 < (x - 8) ** 2 + (y - 8) ** 2 < 34]
    out["iron_sigil"] = icon(ring + [(8, y, ARC[3]) for y in range(5, 12)] + [(x, 8, ARC[3]) for x in range(5, 12)])
    dia = [(x, y, ARC[3] if x < 8 else ARC[2]) for x, y in circle if abs(x - 8) * 2 + abs(y - 8) <= 10]
    out["prism_shard"] = icon(dia + [(8, y, ARC[1]) for y in range(4, 13)])
    star = [(x, y, ARC[2] if abs(x - 8) + abs(y - 8) < 3 else ARC[1]) for x, y in circle if abs(x - 8) * abs(y - 8) < 3 and abs(x - 8) + abs(y - 8) < 7]
    for i in (1, 2, 3):
        out[f"well_stone_{i}"] = icon(star + [(8, 8, ARC[3])] + [(2 + 2 * k, 14, ARC[3]) for k in range(i)])
    return out


CLOAK_ICONS = {"apprentice_cloak": (0x4a, 0x41, 0x66), "warden_cloak": (0x0c, 0x3f, 0x4c), "sovereign_cloak": (0x4e, 0x10, 0x30)}


def cloak_icon(c: tuple[int, int, int]) -> Image.Image:
    hi = tuple(min(255, v + 60) for v in c)
    cells = []
    for y in range(3, 14):
        half = 2 + (y - 3) // 2
        for x in range(8 - half, 8 + half):
            cells.append((x, y, hi if x < 8 - half + 2 else c))
    cells += [(7, 2, GOLD), (8, 2, GOLD)]
    return icon(cells)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", default="proofs/r12d/weapon_forms.png")
    ap.add_argument("--icons-only", action="store_true")
    a = ap.parse_args()
    ICONS.mkdir(parents=True, exist_ok=True)
    for k, im in icons().items():
        im.save(ICONS / f"{k}.png")
    for k, c in CLOAK_ICONS.items():
        cloak_icon(c).save(ICONS / f"{k}.png")
    if a.icons_only:
        return 0
    proof = []
    for name, fn in (("whisper_rapier", needle), ("grave_cleaver", cleaver)):
        d = OUT / name
        d.mkdir(parents=True, exist_ok=True)
        m = fn()
        sh = sheet(m)
        Image.fromarray(sh, "RGBA").save(d / "sword.png")
        proof.append(m)
        print("sword", name, sh.shape)
    for name, half in BOWS.items():
        d = OUT / name
        d.mkdir(parents=True, exist_ok=True)
        for dr in DRAWS:
            m = bow_master(dr, half, name)
            Image.fromarray(sheet(m), "RGBA").save(d / f"bow_{state_name(dr)}.png")
            if dr == 0:
                proof.append(m)
        print("bow", name, len(DRAWS))
    row = np.concatenate(proof, axis=1)
    im = Image.fromarray(row, "RGBA")
    bg = Image.new("RGBA", im.size, (26, 21, 38, 255))
    bg.alpha_composite(im)
    bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST).save(ROOT / a.sheet)
    return 0


if __name__ == "__main__":
    sys.exit(main())
