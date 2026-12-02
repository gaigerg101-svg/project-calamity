#!/usr/bin/env python3
"""Run 22 lane C (P0): the landing room's far plate with a LIGHTER fight band (a copy of Run 21 B's tools/r21/b_landing.py far(), its dado redrawn: lit bevelled
panels, a lit rail, a skirting). Writes art/arenas/landing/far_r22.png.

Run 21 lane B (P3): the landing room, no longer one bay copy-pasted: six different bays, a drawn floor, a pit of real broken stone.

  art/arenas/landing/far.png   960 x 360  the far wall at 50%: the vault and cornice over six bays, no two neighbours alike (the hall's
                                          great door, a tall lancet, a saint's niche, a rose window, a statue between banners, the
                                          academy's bookshelves), iron candelabra on the piers; a dark panelled dado behind the fighters
                                          (a calm band, rows 268-320)
  art/arenas/landing/floor.png 1440 x 40  the floor's face (worn flagstones on top, foundation stones below): PixelLab text-only strips
                                          (pl21_floor_a/b), a/b/a/a/b/a so it never reads as one tile; the room draws it from world x -160
  art/arenas/landing/pit.png    112 x 40  the gap: the floor broken off on both sides (torn edges of the same strip), a dark shaft, real
                                          broken stone from the kit (pl19_rubble) wedged in it

    python tools/r21/b_landing.py
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r18"))
sys.path.insert(0, str(ROOT / "tools" / "r21"))
import kit  # noqa: E402
from kit import Canvas, c  # noqa: E402
from b_opening_sky import pal, alpha01  # noqa: E402

OUT = ROOT / "art" / "arenas" / "landing"
PROOF = ROOT / "proofs" / "r22" / "c"
W, H, FL = 960, 360, 320
DADO = 268
FLOOR_X0 = -160  ## world x of the floor strip's first column


def dim(name: str, gain: float, keep_largest: bool = False, flip: bool = False) -> Image.Image:
    im = kit.load_piece(name, keep_largest=keep_largest)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return kit.snap(im, gain=gain, gamma=1.1)


def far() -> Canvas:
    cv = Canvas(W, H, c("gate_01"))
    kit.ashlar(cv, 0, 0, W, H, ["gate_01", "yard_01", "yard_01", "gate_02"], course=12, seed=91, base=1, quiet=True)
    vault = kit.snap(kit.load_piece("pl_vault"), gain=0.6, gamma=1.1)
    for i, x in enumerate(range(-60, W, 320)):  # every other bay of the vault mirrored (no copy-paste run along the top)
        cv.paste(vault if i % 2 == 0 else vault.transpose(Image.FLIP_LEFT_RIGHT), x, -40)
    vb = -40 + vault.height
    cv.rect(0, vb - 2, W, 1, c("gate_02"))
    cv.rect(0, vb - 1, W, 2, c("yard_02"))
    cv.rect(0, vb + 1, W, 2, c("ink"))
    for x in range(0, W, 8):
        cv.rect(x, vb + 3, 4, 2, c("gate_01"))
    top = vb + 6
    arch = kit.clear_region(kit.load_piece("pl_arch", keep_largest=True), [(100, 120), (100, 60), (100, 170)], tol=0.08)
    arch = kit.snap(arch, gain=0.78, gamma=1.05).crop((40, 0, 160, 189))
    lan = kit.lancet(26, 110, ["bt_02", "bt_03", "dream_02", "yard_03"], ["gate_01", "yard_01", "dream_01"], seed=5, mullions=0, lit=0.4, rose=False)
    cand = dim("pl_candelabra", 0.62)
    bays = ["door", "lancet", "niche", "rose", "statue", "books"]  # 19:25: the arch bay (ghost lines round its PixelLab cut) -> the hall's great door
    for k, kind in enumerate(bays):
        x = 20 + k * 160  # the bay's left edge; piers at x - 20 .. x
        cx = x + 60
        if kind == "arch":  # the aisle seen through an arch, a dim lancet in it
            for y in range(FL - 180, FL):
                for xx in range(x + 12, x + 108):
                    cv.put(xx, y, c("ink") if (xx + y) % 3 else c("gate_01"))
            cv.paste(lan, x + 47, FL - 160)
            cv.paste(arch, x, FL - 189)
        elif kind == "lancet":  # a tall stained lancet in the wall (its sill under the dado)
            g = dim("pl_lancet", 0.55)
            g = g.crop((0, 8, 96, 8 + (DADO - top - 4)))
            cv.paste(g, cx - 48, top + 4)
        elif kind == "niche":  # a saint in a lit niche, ivy on the wall beside it
            n = dim("pl_niche", 0.5).crop((10, 13, 86, 185))
            cv.paste(n, cx - 38, DADO - 172 - 6)
            ivy = dim("pl_ivy", 0.38)
            cv.paste(ivy, cx - 92, top - 2)
        elif kind == "rose":  # a rose window high in the bay, a small blind arcade under it
            r = dim("pl_rose", 0.45).crop((7, 8, 185, 185))
            cv.paste(r, cx - 89, DADO - 177 - 8)
        elif kind == "statue":  # a saint on a plinth between two banners
            st = dim("pl_statue", 0.55).crop((9, 3, 52, 173))
            cv.paste(st, cx - 21, DADO - 170)
            for bx, fl in ((cx - 70, False), (cx + 26, True)):
                cv.paste(dim("pl_banner", 0.55, flip=fl), bx, top + 4)
        elif kind == "books":  # the academy's library: two tall bookcases
            b = dim("pl_books", 0.6).crop((13, 3, 86, 187))
            cv.paste(b, cx - 76, DADO - 184)
            cv.paste(b.transpose(Image.FLIP_LEFT_RIGHT), cx + 4, DADO - 184)
        if k > 0:  # an iron candelabra on the pier before every other bay
            if k % 2 == 1:
                cv.paste(cand, x - 10 - cand.width // 2, DADO - cand.height + 4)
    # the dado (Run 22 P0, the critic: "the landing room's fighting band is a plain dark wall"): a lighter step. Lit wainscot panels: each a bevelled
    # face one or two steps up from the old near-black (the candelabra's light falls from the rail down), a lit moulded rail, a skirting at the
    # floor; fighters (dark bodies, green / violet rims) now read against stone instead of against black
    for y in range(DADO, FL):
        for x in range(W):
            t = (y - DADO) / (FL - DADO)
            cv.put(x, y, kit.ramp_at(["gate_01", "gate_02", "gate_03"], 0.78 - 0.4 * t, x, y))
    cv.rect(0, DADO, W, 1, c("gate_06"))
    cv.rect(0, DADO + 1, W, 1, c("gate_05"))
    cv.rect(0, DADO + 2, W, 1, c("gate_03"))
    cv.rect(0, DADO + 3, W, 1, c("ink"))
    for x in range(8, W, 40):  # panels: a bevelled face, lit left / top, shadowed right / bottom
        top, bot = DADO + 8, FL - 9
        cv.rect(x, top, 32, bot - top, c("gate_03"))
        for yy in range(top + 1, bot - 1):  # the face a step lighter toward its top (the light falls from the rail)
            if (yy - top) < (bot - top) * 0.45:
                for xx in range(x + 2, x + 30):
                    if (xx + yy) % 2 == 0 or (yy - top) < 6:
                        cv.put(xx, yy, c("gate_04"))
        cv.rect(x, top, 32, 1, c("gate_05"))
        cv.rect(x, top, 1, bot - top, c("gate_04"))
        cv.rect(x + 31, top, 1, bot - top, c("gate_02"))
        cv.rect(x + 1, bot - 1, 31, 1, c("gate_02"))
        cv.rect(x, bot, 33, 1, c("ink"))
    cv.rect(0, FL - 7, W, 5, c("gate_03"))  # the skirting
    cv.rect(0, FL - 7, W, 1, c("gate_04"))
    cv.rect(0, FL - 2, W, 2, c("ink"))
    # the great door of the hall in the first bay, through the dado down to the floor (the way he came in), a sconce either side
    door = dim("pl19_door_leaf", 0.62)
    dx = 20 + 60 - 48
    cv.paste(door, dx, FL - door.height)
    sc = dim("pl_sconce", 0.5)
    for sx in (dx - 26,):  # (the right one crowded the candelabra)
        cv.paste(sc, sx, FL - door.height + 20)
    kit.calm_band(cv, DADO - 40, DADO, dark=0.8, desat=0.4, fade=40)
    cv.im = cv.im.copy()
    cv.px = cv.im.load()
    cv.rect(0, FL, W, H - FL, c("ink"))
    return cv


def floor_strip() -> Image.Image:
    a = kit.snap(kit.load_piece("pl21_floor_a"), gain=0.8)
    b = kit.snap(kit.load_piece("pl21_floor_b"), gain=0.8)
    out = Image.new("RGBA", (1440, 40))
    seq = [a, b, a, a, b, a, b, a, a, b, a, b]
    x = 0
    for i, t in enumerate(seq):
        out.alpha_composite(t.crop((0, 0, 128, 40)), (x, 0))
        x += 128
    # where the frieze strip meets the ringed one, a plain pier stone frames the frieze's cut end (it stopped mid-arc)
    px = out.load()
    for i in range(1, len(seq)):
        if seq[i] is not seq[i - 1]:
            bx = i * 128
            for y in range(6, 40):
                for dx, col in ((-2, "ink"), (-1, "gate_04"), (0, "gate_03"), (1, "gate_03"), (2, "gate_02"), (3, "ink")):
                    px[bx + dx, y] = pal(col)
    return alpha01(out)


def pit(strip: Image.Image) -> Image.Image:
    """The floor broken off on both sides of the gap (world x 600..712), the shaft dark, rubble wedged in it."""
    w = 112
    px0 = 600 - FLOOR_X0
    face = np.asarray(strip.crop((px0 - 12, 0, px0 + w + 12, 40))).copy()
    out = np.zeros((40, w, 4), np.uint8)
    rng = random.Random(21)
    # the shaft: darker with depth
    # the shaft: black, with the far side's courses just showing near the top (a hole, never a lid at floor height)
    for y in range(40):
        out[y, :, :] = pal("ink")
        if y < 16 and y % 6 == 5:
            for x in range(w):
                if (x + y * 3) % 23 > 2:
                    out[y, x] = pal("gate_01")
    # torn lips: each side keeps the floor's own face for a ragged depth that grows downward (the floor broke away)
    for side in (0, 1):
        reach = [max(0, int(10 - y * 0.25 + rng.randint(-2, 2))) for y in range(40)]
        for y in range(40):
            for i in range(reach[y]):
                x = i if side == 0 else w - 1 - i
                sx = 12 + x
                out[y, x] = face[y, sx]
            edge = reach[y] if side == 0 else w - 1 - reach[y]
            if 0 <= edge < w:
                out[y, edge] = pal("ink")
    im = Image.fromarray(out, "RGBA")
    # broken stone wedged in the shaft: two rubble pieces from the kit, cropped to what fits
    for name, x, y, g in (("pl19_rubble_3", 18, 14, 0.62), ("pl19_rubble_9", 56, 22, 0.55)):
        r = kit.snap(kit.load_piece(name), gain=g)
        bb = r.getchannel("A").getbbox()
        r = r.crop(bb)
        im.alpha_composite(r.crop((0, 0, min(r.width, w - x), min(r.height, 40 - y))), (x, y))
    return alpha01(im)


def main() -> None:
    """Writes art/arenas/landing/far_r22.png only (the floor, the pit and far_r21.png stay as Run 21 made them)."""
    f = far()
    p = OUT / "far_r22.png"
    f.save(p)
    kit.record(p, "tools/r22/c_landing.py (b_landing.far with the lighter dado)", ["pl_vault", "pl19_door_leaf", "pl_sconce", "pl_lancet", "pl_niche", "pl_ivy", "pl_rose", "pl_statue", "pl_banner",
                                                                                  "pl_books", "pl_candelabra", "kit.lancet", "kit.ashlar", "code: lighter dado"])
    PROOF.mkdir(parents=True, exist_ok=True)
    print("wrote", p)


if __name__ == "__main__":
    main()
