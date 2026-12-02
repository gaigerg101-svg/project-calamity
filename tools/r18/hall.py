#!/usr/bin/env python3
"""Run 18 lane C: the Hall (`chamber`) at stage 0, composed from the kit (tools/r18/kit.py) into the arena layers. No mock-up is read.

  far       768 x 400   the aisle behind the arcade: dark coursed wall, small dim lancets, a vault band. Seen through the arches.
  mid_far   896 x 440   the nave wall: a rib vault band on top, the clerestory (paired lancets; the rose window in the east bay),
                        the triforium, the arcade (PixelLab arches, openings clear so the aisle shows through).
  mid_near  1024 x 504  the great piers (PixelLab pier, a near-black silhouette with a moonlit right rim), banners with the eye,
                        candle sconces (their flames are the light sources), a gargoyle, the empty throne on its dais in the east.
  light     1152 x 568  (Godot draws the moving light: shafts, glass pools; this plate is left empty)
  hall_floor 1120 x 64  the play layer's floor (pieces/hall_floor.png): a clean lit top edge, polished slabs, a foundation course.

Value plan: far inside gate_01..dream_02, mid_far inside ink..dream_04 (glass dark blue/violet, never lighter than bt_06), mid_near is
ink with a dream_04 rim. The play band behind the fighters (the floor up to two hero heights) stays the darkest part of every layer.

    python tools/r18/hall.py      writes art/arenas/chamber/s0/*.png, the floor piece and proofs/r18/c/hall_layers.png
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402
from kit import Canvas, c  # noqa: E402

ROOT = kit.ROOT
OUT = ROOT / "art/arenas/chamber"

GLASS_DEEP = {"blue": ["bt_01", "bt_02", "bt_03", "bt_04", "bt_05"], "violet": ["yard_01", "dream_01", "dream_02", "dream_03", "yard_04"],
              "red": ["gate_01", "ferrum_1", "desire_wine", "desire_wine"]}
GLASS_MID = {"blue": ["bt_02", "bt_03", "bt_04", "bt_05", "bt_06"], "violet": ["dream_01", "dream_02", "dream_03", "yard_04", "dream_04"],
             "red": ["gate_02", "ferrum_1", "desire_wine", "desire_wine"]}
STONE_FAR = ["gate_01", "yard_01", "dream_01", "yard_02"]
STONE_MID = ["ink", "gate_01", "yard_01", "gate_02", "yard_02", "dream_02", "dream_03"]
STONE_MID_LIT = ["ink", "gate_02", "yard_02", "dream_02", "dream_03", "dream_04"]
STONE_NEAR = ["ink", "ink", "gate_01", "gate_02", "yard_02", "dream_03"]
WARM = ["ichor_1", "umbra_2", "ichor_1"]
STONE_BAND = ["gate_01", "bt_02", "bt_03", "bt_03", "bt_04"]  # the band behind the fighters: a step lighter and cool, so his grey reads


def far() -> Canvas:
    W, H, FL = 768, 400, 340
    cv = Canvas(W, H, c("gate_01"))
    kit.ashlar(cv, 0, 0, W, H, STONE_FAR, course=12, seed=11, base=1, quiet=True)
    vault = kit.recolour(kit.load_piece("pl_vault"), STONE_FAR, lo=0.05, hi=0.95)
    for x in range(-40, W, 320):
        cv.paste(vault, x, 0)
    # the aisle's small lancets, two per bay, and a shadowed dado below them
    for i, x in enumerate(range(20, W, 96)):
        for dx in (0, 34):
            ln = kit.lancet(22, 110, ["bt_02", "bt_03", "bt_03", "dream_02", "yard_03"], ["gate_01", "yard_01", "dream_01"], seed=40 + i * 2 + dx,
                            mullions=0, lit=0.4, rose=False)
            cv.paste(ln, x + dx, 150)
    cv.rect(0, 272, W, 2, c("dream_01"))
    cv.rect(0, 274, W, FL - 274, c("gate_01"))
    for x in range(0, W, 48):  # blind arcading on the dado
        cv.paste(kit.arch_band(30, 3, ["gate_01", "yard_01", "gate_01", "dream_01"]), x + 6, 286)
    cv.rect(0, FL, W, H - FL, c("gate_01"))
    return cv


def mid_far() -> Canvas:
    W, H, FL = 896, 440, 380
    cv = Canvas(W, H)
    # the wall above the arcade (opaque from the top down to the arches' springing)
    kit.ashlar(cv, 0, 0, W, 200, STONE_MID, course=12, seed=21, base=2, quiet=True)
    vault = kit.recolour(kit.load_piece("pl_vault"), STONE_MID[:5], lo=0.05, hi=0.97)
    for x in range(-100, W, 320):
        cv.paste(vault, x, -46)
    # clerestory: paired lancets in every bay but the east one (it has the rose window)
    lanc = kit.recolour(kit.load_piece("pl_lancet"), STONE_MID_LIT, glass=GLASS_MID, lo=0.03, hi=0.97)
    lanc_small = lanc.crop((0, 0, 96, 320))
    bays = list(range(0, W, 224))
    for bi, bx in enumerate(bays):
        cx = bx + 112
        if bi == len(bays) - 1:
            rose = kit.recolour(kit.load_piece("pl_rose"), STONE_MID_LIT, glass=GLASS_MID, lo=0.03, hi=0.97)
            cv.paste(rose, cx - 96, -30)
            continue
        # one lancet, its lower half hidden behind the triforium (a tall window rising out of view)
        cv.paste(lanc_small, cx - 48, -150)
    # triforium band
    tri = kit.recolour(kit.load_piece("pl_triforium"), STONE_MID, lo=0.03, hi=0.97)
    tri_c = tri.crop((8, 0, 312, 120))
    for x in range(-60, W, 304):
        cv.paste(tri_c, x, 90)
    # the arcade: PixelLab arches (openings clear), the wall between them
    arch = kit.clear_region(kit.load_piece("pl_arch", keep_largest=True), [(100, 120), (100, 60), (100, 170)], tol=0.08)
    arch = kit.recolour(arch, STONE_MID_LIT, lo=0.04, hi=0.97).crop((40, 0, 160, 189))
    # the arch's inner opening: flood the clear region inside it so the aisle shows through
    for bi, bx in enumerate(bays):
        ax = bx + 112 - 60
        # fill the spandrels between arches with wall first
        kit.ashlar(cv, bx, 200, 224, FL - 200, STONE_BAND, course=12, seed=31 + bi, base=2, quiet=True)
        # cut the opening (the arch's own clear interior) out of the wall
        aw, ah = arch.size
        ap = arch.load()
        for y in range(ah):
            row = [ap[x, y][3] > 0 for x in range(aw)]
            if not any(row):
                continue
            first = row.index(True)
            last = aw - 1 - row[::-1].index(True)
            for x in range(first, last + 1):
                if not row[x]:
                    # inside the arch's outline: is it enclosed (a stone pixel further left and right on this row)?
                    if any(row[:x]) and any(row[x + 1:]):
                        cv.put(ax + x, FL - ah + y, (0, 0, 0, 0))
        cv.paste(arch, ax, FL - ah)
        # the clear area above the arch's apex but under the springing: keep the wall (nothing to do)
    throne = kit.recolour(kit.load_piece("pl_throne"), STONE_MID_LIT, lo=0.02, hi=0.99).crop((13, 7, 148, 197))
    cv.paste(throne, W - 190, FL - throne.size[1])
    cv.rect(0, FL, W, H - FL, c("ink"))
    return cv


def _sconce() -> Image.Image:
    """The candle sconce without its painted glow disc (the game's PointLight2D is the glow): warm mid-value pixels go clear, the
    flames stay (ichor_1 / umbra_2: dim, never parry gold), the iron goes to the near ramp."""
    im = kit.load_piece("pl_sconce")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] and kit._hue_family(p) == "warm" and kit._lum(p) < 0.72:
                px[x, y] = (0, 0, 0, 0)
    return kit.recolour(im, STONE_NEAR, lo=0.02, hi=0.98, keep_warm=WARM)


# Run 18 (the lead on the slice: Glass Rain needs tall windows in the play view, lane A's columns under them): mid_near is now the nave's
# own wall at the room's speed (1152 x 568 = the Hall's view: 1 plate px = 1 world px + (0, 204)), so its windows stand at fixed world x.
PIER_X = [64, 288, 512, 736, 960]  # world x of the piers' centres (plate x = world x)
WINDOW_X = [176, 400, 624, 848]  # world x of the tall clerestory windows' centres: Glass Rain falls from these
WINDOW_TOP, WINDOW_SILL = -174, 146  # world y
LIT_WINDOW = 2  # one window catches the moon full on (lighter glass)
ROSE_C, ROSE_R = (1084, 222), 64  # world: the rose window on the east wall's face; the breach (wall_breach.gd) is cut through it at `break`
GLASS_LIT = {"blue": ["bt_04", "bt_05", "bt_06", "bt_07", "steel"], "violet": ["dream_02", "dream_03", "dream_04", "dream_05", "lavender"],
             "red": ["ferrum_1", "desire_wine", "desire_wine", "yard_05"]}


def mid_near() -> Canvas:
    W, H = 1152, 568
    oy = 204  # plate y = world y + 204
    FL = 304 + oy
    cv = Canvas(W, H)
    wall = ["ink", "gate_01", "yard_01", "gate_02", "yard_02"]
    # the clerestory wall: from the top down to the arcade's crown, between and over the piers
    crown = 160 + oy
    kit.ashlar(cv, 0, 0, W, crown, wall, course=12, seed=55, base=2, quiet=True)
    lanc = kit.load_piece("pl_lancet")
    for k, wx in enumerate(WINDOW_X):
        g = GLASS_LIT if k == LIT_WINDOW else GLASS_MID
        ln = kit.recolour(lanc, STONE_MID_LIT, glass=g, lo=0.03, hi=0.97, lift=0.06 if k == LIT_WINDOW else 0.0)
        cv.paste(ln, wx - 48, WINDOW_TOP + oy)
        # a deep sill under each window
        cv.rect(wx - 52, WINDOW_SILL + oy, 104, 3, c("dream_02"))
        cv.rect(wx - 52, WINDOW_SILL + oy + 3, 104, 3, c("gate_01"))
    # the rose window over the breach (lit glass), drawn before the last pier so the pier stands in front of its rim
    rose = kit.recolour(kit.load_piece("pl_rose128"), STONE_MID_LIT, glass=GLASS_LIT, lo=0.03, hi=0.97)
    _rose_at = (ROSE_C[0] - 64, ROSE_C[1] + oy - 64)
    # the arcade: a pointed arch from pier to pier, its opening clear (the aisle, mid_far, shows through)
    for a, b in zip(PIER_X, PIER_X[1:]):
        span = b - a - 40
        band = kit.arch_band(span, 10, ["ink", "gate_02", "yard_02", "dream_03"])
        ax = a + 20 - 10
        ay = crown - 2
        # clear the wall under the crown line between these piers, then lay the arch band on top
        for y in range(ay, FL):
            for x in range(a + 20, b - 20):
                cv.put(x, y, (0, 0, 0, 0))
        for y in range(ay, ay + band.h):
            pass
        cv.paste(band, ax, ay)
        # the spandrels left and right of the arch's curve down to the springing
        bp = band.im.load()
        for y in range(band.h):
            row = [bp[x, y][3] > 0 for x in range(band.w)]
            if not any(row):
                continue
            first = row.index(True)
            last = band.w - 1 - row[::-1].index(True)
            for x in list(range(0, first)) + list(range(last + 1, band.w)):
                if y < band.h - 2:
                    kit_px = (ax + x, ay + y)
                    cv.put(kit_px[0], kit_px[1], c("gate_01") if (x + y) % 9 else c("yard_01"))
    # the west and east ends of the wall below the crown (before the first and after the last pier)
    for x0, x1 in ((0, PIER_X[0] - 20), (PIER_X[-1] + 20, W)):
        kit.ashlar(cv, x0, crown, x1 - x0, FL - crown, wall, course=12, seed=56 + x0, base=2, quiet=True)
    cv.paste(rose, *_rose_at)
    pier = kit.recolour(kit.load_piece("pl_pier"), STONE_NEAR, lo=0.02, hi=0.99, gamma=1.2).crop((4, 6, 76, 351))
    banner = kit.recolour(kit.load_piece("pl_banner"), ["ink", "yard_01", "yard_02", "yard_03", "yard_04", "dream_04"], lo=0.02, hi=0.98)
    sconce = _sconce()
    garg = kit.recolour(kit.load_piece("pl_gargoyle"), STONE_NEAR, lo=0.02, hi=0.99)
    pw, ph = pier.size
    candles = []
    for i, x in enumerate(PIER_X):
        px = x - pw // 2
        y = FL - ph
        drum = pier.crop((0, 60, pw, 200))
        yy = y - 140
        while yy > -140:
            cv.paste(drum, px, yy)
            yy -= 140
        cv.paste(pier, px, y)
        if i in (0, 3):
            cv.paste(banner, px + 12, y - 30)
        if i in (1, 2, 4):
            cv.paste(sconce, px + 20, y + 120)
            candles.append([px + 20 + 16, y + 120 + 6])
    cv.paste(garg, PIER_X[2] - 40, 40)
    mid_near.candles = candles
    return cv


def hall_floor() -> Canvas:
    """1120 x 64: the play floor. Row 0 a clean lit edge, polished slabs with a faint reflection band, a foundation course with blind
    arches below (solid: no empty strip under the floor)."""
    W, H = 1120, 64
    cv = Canvas(W, H, c("ink"))
    rng = random.Random(77)
    for x in range(W):
        cv.put(x, 0, c("dream_04"))
        cv.put(x, 1, c("dream_02"))
    x = 0
    while x < W:
        w = rng.choice((48, 56, 64, 72))
        shade = rng.choice(("yard_02", "gate_02", "yard_02", "dream_01"))
        cv.rect(x, 2, w, 14, c(shade))
        cv.rect(x, 2, 1, 14, c("gate_01"))
        for k in range(2, w - 4, 9):  # a reflection streak (windows above) a step lighter, broken
            if rng.random() < 0.35:
                cv.rect(x + k, 4 + rng.randint(0, 3), 1, rng.randint(3, 7), c("dream_02"))
        x += w
    cv.rect(0, 16, W, 1, c("gate_01"))
    cv.rect(0, 17, W, 2, c("dream_01"))
    kit.ashlar(cv, 0, 19, W, 45, ["gate_01", "yard_01", "yard_02", "dream_01", "dream_02"], course=9, seed=78, base=2)
    for ax in range(8, W, 40):  # blind arcading on the foundation: dark niches under lit rolls, a plinth course below
        band = kit.arch_band(28, 3, ["ink", "yard_02", "dream_01", "dream_03"])
        cv.paste(band, ax, 26)
        cv.rect(ax + 3, 26 + band.h - 1, 28, 64 - (26 + band.h - 1) - 6, c("ink"))
    cv.rect(0, 58, W, 1, c("dream_02"))
    cv.rect(0, 59, W, 5, c("yard_01"))
    return cv


def main() -> None:
    d = OUT / "s0"
    layers = {"far": far(), "mid_far": mid_far(), "mid_near": mid_near()}
    used = {"far": ["pl_vault", "kit.lancet", "kit.ashlar", "kit.arch_band"],
            "mid_far": ["pl_vault", "pl_lancet", "pl_rose", "pl_triforium", "pl_arch", "pl_throne", "kit.ashlar"],
            "mid_near": ["pl_pier", "pl_lancet", "pl_rose128", "pl_banner", "pl_sconce", "pl_gargoyle", "kit.arch_band", "kit.ashlar"]}
    for n, cv in layers.items():
        cv.save(d / (n + ".png"))
        kit.record(d / (n + ".png"), "tools/r18/hall.py", used[n])
    hall_floor().save(OUT / "pieces/hall_floor.png")
    # the light sources the game lights (game/world/lighting/world_touches.gd): plate px on mid_near
    import json
    (d / "lights.json").write_text(json.dumps({"candles": mid_near.candles, "windows_world_x": WINDOW_X, "window_top": WINDOW_TOP,
                                               "window_sill": WINDOW_SILL}), encoding="utf-8")
    # a proof: the three layers stacked at the middle camera (1x)
    sheet = Image.new("RGBA", (640, 360), c("ink"))
    for n, cx in (("far", 64), ("mid_far", 128), ("mid_near", 256)):
        im = Image.open(d / (n + ".png"))
        sheet.alpha_composite(im.crop((cx, im.height - 360, cx + 640, im.height)))
    fl = Image.open(OUT / "pieces/hall_floor.png")
    sheet.alpha_composite(fl.crop((256, 0, 896, 60)), (0, 300))
    pr = ROOT / "proofs/r18/c"
    pr.mkdir(parents=True, exist_ok=True)
    sheet.save(pr / "hall_stack_1x.png")
    sheet.resize((1920, 1080), Image.NEAREST).save(pr / "hall_stack_3x.png")
    print("wrote", ", ".join(layers), "+ floor")


if __name__ == "__main__":
    main()
