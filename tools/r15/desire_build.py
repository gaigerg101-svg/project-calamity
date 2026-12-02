#!/usr/bin/env python3
"""Run 15 lane C: Desire's new body (direction C, THE HUNGER, the critic's pick) -> assets/bosses/desire_r15/ (desire.png, desire_glow.png,
desire.json in the Run 14 schema, so game/bosses/desire_visual.gd reads it unchanged).

  python tools/r15/desire_build.py            (then a Godot import)

Sources: assets/wip/desire_r15/raw/<pose><i>.png (PixelLab, logged in docs/pixellab_log_r15_c.md). Every drawing is snapped to art/palette.json,
alpha 0/255, and its halo is BROKEN (lead: "no full ring: a thin broken / cracked arc"): the gold ring over her head loses its back third and gets a
crack, so it is an arc, never a ring or a ball. Names are lane A's (docs/design/DESIRE_FIGHT.md section 8); the Run 14 names are kept as aliases
over the new drawings (same tick counts), so every caller of the old names shows the new body.
Key frames only for now: each pose is its key drawing(s); in-betweens come once the motion reads.
"""
from __future__ import annotations

import json
import math
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets" / "wip" / "desire_r15" / "raw"
OUT = ROOT / "assets" / "bosses" / "desire_r15"
PROOF = ROOT / "proofs" / "r15" / "c_desire"
CELL = (160, 128)  # wide: the lunge reaches 124 px
ANCHOR = (80, 122)  # her lowest point (claw tips, toes or rag tips) sits on this line: the old anchor's place, a cell taller
COLS = 16
AN_X = CELL[0] - 1 - ANCHOR[0]  # the anchor's x once the cells are mirrored to face +x
GOLD = {(224, 138, 20), (255, 201, 52), (255, 240, 138)}  # ichor_2..4: the halo and the drips (the glow layer)
HALO_GOLD = GOLD | {(176, 141, 87), (138, 68, 16), (156, 106, 66)}

# drawing name -> source file (key drawings)
DRAWINGS: dict[str, str] = {
    "rest": "rest3", "reach_wu": "wu2", "reach_st": "st2", "reach_rec": "rec0",
    "fan_wu": "fanwu2", "fan_rel": "fanrel3", "fan_rec": "fanrec2",
    "pil_wu": "pilwu2", "pil_rel": "pilrel1", "pil_rec": "rec2",
    "reel": "reel2", "stagger": "stag0", "veil_out": "vout2_0", "veil_in": "vin1",
    "catch": "catch2", "broken": "broken2", "gather": "gather1", "dive_hang": "dhangb2", "sweep_wu": "swu0", "lance": "lance0",
    "rise_1": "tw_rise_1", "rise_2": "tw_rise_2", "rise_3": "tw_rise_3", "lunge_1": "tw_lunge_1", "lunge_2": "tw_lunge_2",
    "catch_a": "tw_catchm_2", "catch_b": "tw_catchm_3", "broken_1": "tw_brokm_1", "broken_2": "tw_brokm_2", "broken_3": "tw_brokm_3",
    "stuck_a": "tw_stuck_2", "stuck_b": "tw_stuck_4", "throw_a": "tw_throw_1", "throw_b": "tw_throw_2",
    "beat_1": "tw_beat_1", "beat_2": "tw_beat_2", "beat_3": "tw_beat_3", "slam_2": "tw_slam_2", "slam_3": "tw_slam_3",
}
HALO_HINT: dict[str, tuple[int, int]] = {"vin1": (36, 44), "tw_catchm_3": (56, 20)}  # tw_catchm_3: its biggest gold group is a wing  # raw-image point near the halo where the largest gold group is not it (her claw)
FORCE_HOLLOW = {"vout1"}
HALO_LOW = {"dhangb2"}
HALO_SWEEP = {"st2": 12, "gather1": 12}  # the strike's ring left crumbs further out (its hair streams back level with the halo: the sweep only takes gold-hued pixels)  # upside down: the halo is under her head, at the bottom of the drawing  # the wrapped pose's halo is a filled cream disc: hollow it even though her hair is under it
IN_BETWEENS = ("rise_", "lunge_", "beat_", "slam_", "catch_", "broken_", "stuck_", "throw_")  # animate_image in-betweens (rest -> wind-up be327fa6, wind-up -> strike 771cabd1, fan 28f491f4, pillar f2328997): the same canvas as their keys
IDLE_FRAMES = [f"idleb_{i}" for i in range(1, 9)]  # Build 1 critic ("the idle barely lives"): the second, bigger idle take (cda8c4e9: a slow wing flap, hair, breath)
IDLE_BOB = [0, -1, -2, -3, -3, -2, -1, 0]  # px: a slow rise and sink over the loop, on top of the drawings' own motion (whole pixels)
IDLE_SWAY = [0, 0, 1, 1, 1, 0, 0, -1]  # animate_image of rest3 (job cc0cad6b), if present

# animation -> (list of (drawing, ticks), loop). Ticks from DESIRE_FIGHT.md section 8.
ANIMS: dict[str, tuple[list[tuple[str, int]], bool]] = {
    "drift": ([(f"idleb_{i}", 6) for i in range(1, 9)], True),
    "reach_windup": ([("rest", 4), ("rise_1", 4), ("rise_2", 4), ("rise_3", 4), ("reach_wu", 36)], False),
    "reach_strike": ([("lunge_1", 2), ("lunge_2", 2), ("reach_st", 2)], False),
    "catch": ([("catch_a", 8), ("catch_b", 8), ("catch", 14)], False),  # session 3: she rises and opens her hands (a grab, not a cut)
    "broken": ([("broken", 15), ("broken_1", 15), ("broken_2", 15), ("broken_3", 15)], True),
    "shard_gather": ([("rest", 6), ("gather", 42)], False),  # session 3: hunched, arms crossed, wings hooded (gather1), never round
    "throw_windup": ([("lance", 6), ("throw_a", 6), ("throw_b", 40)], False),  # session 4: the arm really hooks back over her shoulder (throw_b, its pale ring erased)
    "throw_release": ([("lunge_2", 4), ("reach_st", 4)], False),
    "slash_windup": ([("sweep_wu", 50)], False),
    "slash_cut": ([("beat_3", 4), ("fan_rel", 6)], False),
    "grab_coil": ([("reach_wu", 56)], False),
    "grab_rush": ([("lunge_1", 4), ("lunge_2", 4), ("reach_st", 4)], False),
    "dive_stuck": ([("pil_rel", 6), ("strain_1", 6), ("strain_2", 10), ("strain_1", 6), ("stuck_a", 6), ("strain_1", 6), ("strain_2", 10), ("stuck_b", 10)], False),  # session 4: heaves against the floor twice
    "sweep_windup": ([("sweep_wu", 50)], False),
    "sweep_cut": ([("fan_rel", 12)], False),
    "lance_point": ([("lance", 52)], False),
    "dive_hang": ([("dive_hang", 42)], True),
    "dive_rise": ([("fan_wu", 12)], False),
    "turn_away": ([("turn_a", 60)], True),  # session 5 (T1): she waits with her back to him
    "turn": ([("turn_a", 6), ("turn_b", 8), ("turn_m", 4), ("turn_c", 8), ("rest", 4)], False),  # ... and turns to face him (30 ticks)
    "gale_beat": ([("fan_wu", 10), ("fan_rel", 10), ("fan_wu", 10), ("fan_rel", 10)], False),
    "sun_windup": ([("pil_wu", 70)], False),
    "reach_recover": ([("reach_rec", 44)], False),
    "fan_windup": ([("fan_wu", 40), ("beat_1", 4)], False),
    "fan_release": ([("beat_2", 2), ("beat_3", 2), ("fan_rel", 4)], False),
    "fan_recover": ([("fan_rec", 40)], False),
    "pillar_windup": ([("pil_wu", 56)], False),
    "pillar_release": ([("slam_2", 2), ("slam_3", 2), ("pil_rel", 2)], False),
    "pillar_recover": ([("pil_rec", 44)], False),
    "parried_reel": ([("reel", 12)], False),
    "stagger_open": ([("stagger", 90)], True),
    "veil_out": ([("veil_out", 16)], False),
    "veil_in": ([("veil_in", 14)], False),
    "gift_lean_1": ([("reach_wu", 42), ("reach_st", 6)], False),
    "gift_lean_2": ([("reach_wu", 24), ("reach_st", 6)], False),
    "gift_lean_3": ([("reach_wu", 30), ("reach_st", 6)], False),
    "last_gift_draw": ([("reach_wu", 70)], False),
    "last_gift_strike": ([("reach_st", 8)], False),
    "embrace_windup": ([("fan_wu", 70)], False),
}
# the Run 14 names (lane A's fallbacks and the beats) over the new drawings, with their old tick counts
OLD_ALIASES: dict[str, list[tuple[str, float]]] = {  # name -> drawings with their share of the old length
    "talk": [("rest", 1.0)], "vanish": [("veil_out", 1.0)], "appear": [("veil_in", 1.0)],
    "tele": [("veil_out", 0.4), ("veil_in", 0.3), ("reach_wu", 0.3)],
    "fan": [("fan_wu", 0.6), ("fan_rel", 0.12), ("fan_rec", 0.28)],
    "pillars": [("pil_wu", 0.6), ("pil_rel", 0.08), ("pil_rec", 0.32)],
    "stop_in": [("reach_wu", 1.0)], "stop_hold": [("reach_wu", 1.0)], "stop_out": [("rest", 1.0)],
    "hurt": [("reel", 1.0)], "withdraw": [("reach_rec", 1.0)],
    "calamity_idle": [("rest", 1.0)], "calamity_throw": [("reach_wu", 0.6), ("reach_st", 0.1), ("reach_rec", 0.3)],
    "calamity_slash": [("fan_wu", 0.6), ("fan_rel", 0.1), ("fan_rec", 0.3)],
    "grab": [("reach_wu", 0.5), ("reach_st", 0.15), ("reach_rec", 0.35)], "clash": [("reel", 1.0)], "tumble": [("reel", 1.0)],
    "three_gifts": [("reach_wu", 0.3), ("reach_st", 0.05), ("reach_wu", 0.2), ("reach_st", 0.05), ("reach_wu", 0.2), ("reach_st", 0.05), ("reach_rec", 0.15)],
    "last_gift": [("reach_wu", 0.45), ("reach_st", 0.05), ("reach_rec", 0.5)],
    "dive_bomb": [("fan_wu", 0.4), ("reach_st", 0.2), ("stagger", 0.4)], "final_pose": [("broken", 1.0)],
}


EXTRA: list[tuple[str, str, tuple[int, int]]] = []  # Run 16 B (tools/r16b/desire_r16.py fills it, then calls main()): ready drawings with their cell offsets
REST_OFF: list[tuple[int, int]] = []  # main() leaves the rest key's cell offset here (the Run 16 clips start and end on it)


def git_hash() -> str:
    return subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()


def palette() -> list[tuple[int, int, int]]:
    p = json.loads((ROOT / "art" / "palette.json").read_text())
    return [tuple(int(e["hex"][i:i + 2], 16) for i in (1, 3, 5)) for e in p["master"]]


def clean(im: Image.Image, pal: list) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    cache: dict = {}
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            c = (r, g, b)
            if c not in cache:
                cache[c] = min(pal, key=lambda q: (q[0] - r) ** 2 + (q[1] - g) ** 2 + (q[2] - b) ** 2)
            px[x, y] = cache[c] + (255,)
    return im


def components(im: Image.Image, keep: set) -> list[list[tuple[int, int]]]:
    px = im.load()
    seen: set = set()
    out = []
    for y in range(im.height):
        for x in range(im.width):
            if (x, y) in seen or px[x, y][3] == 0 or px[x, y][:3] not in keep:
                continue
            stack = [(x, y)]
            seen.add((x, y))
            comp = []
            while stack:
                p = stack.pop()
                comp.append(p)
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        q = (p[0] + dx, p[1] + dy)
                        if 0 <= q[0] < im.width and 0 <= q[1] < im.height and q not in seen and px[q][3] and px[q][:3] in keep:
                            seen.add(q)
                            stack.append(q)
            out.append(comp)
    return out


def _goldish(c: tuple) -> bool:
    import colorsys
    h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
    return 0.05 <= h <= 0.17 and s >= 0.35 and v >= 0.45


def break_halo(im: Image.Image, hint: tuple[int, int] | None = None, force_hollow: bool = False, low: bool = False, sweep: int = 6) -> tuple[Image.Image, int]:
    """The halo (lead: "no full ring: a thin broken / cracked arc"). PixelLab draws a full gold ring in several shades, sometimes filled. Pass 3:
    find it (the largest gold-hued group, wider than tall, in the top 45% of the drawing, plus every gold-hued pixel in its box), erase it, and draw
    our own: a 1 px arc over its front and top only (about 200 degrees), with a 1 px crack, ichor_3 on top and ichor_2 below. The same arc on every
    drawing, so it never reads as a ring or a ball."""
    b = im.getbbox()
    if not b:
        return im, 0
    px = im.load()
    top = b[1] + (b[3] - b[1]) * 0.45
    gold = {px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3] and _goldish(px[x, y][:3])}
    best = None
    for comp in components(im, gold):
        xs = [p[0] for p in comp]
        ys = [p[1] for p in comp]
        w, h = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
        near = hint is None or (abs((min(xs) + max(xs)) / 2 - hint[0]) < 12 and abs((min(ys) + max(ys)) / 2 - hint[1]) < 10)
        in_zone = max(ys) > b[3] - (b[3] - b[1]) * 0.45 if low else min(ys) < top
        if near and len(comp) >= 3 and w >= 4 and h <= w + 1 and in_zone and (best is None or len(comp) > len(best)):
            best = comp
    if best is None:
        return im, 0
    pieces = [c for c in components(im, gold) if c is not best and (low or min(p[1] for p in c) < top)]
    grew = True
    while grew:  # a ring drawn in pieces: every gold piece within 4 px of the halo so far joins it (until nothing new joins)
        grew = False
        bx0, bx1 = min(p[0] for p in best) - 4, max(p[0] for p in best) + 4
        by0, by1 = min(p[1] for p in best) - 3, max(p[1] for p in best) + 3
        for c in list(pieces):
            if any(bx0 <= p[0] <= bx1 and by0 <= p[1] <= by1 for p in c) and len(c) < 30:
                best = best + c
                pieces.remove(c)
                grew = True
    xs = [p[0] for p in best]
    ys = [p[1] for p in best]
    x0, x1, y0, y1 = min(xs) - 1, max(xs) + 1, min(ys) - 1, max(ys) + 1
    hair = {(181, 180, 208), (118, 108, 152), (74, 65, 102)}  # if her hair is inside the ring, the ring circles her head: keep the warm-white pixels (her face)
    inside_hair = any(px[x, y][3] and px[x, y][:3] in hair for y in range(max(0, y0), min(im.height, y1 + 1)) for x in range(max(0, x0), min(im.width, x1 + 1)))
    if force_hollow:
        inside_hair = False
    removed = 0
    for y in range(max(0, y0), min(im.height, y1 + 1)):
        for x in range(max(0, x0), min(im.width, x1 + 1)):
            c = px[x, y][:3]
            if px[x, y][3] and (_goldish(c) or c in {(176, 141, 87), (156, 106, 66), (138, 68, 16)} or (c in {(248, 242, 224), (244, 238, 224)} and not inside_hair)):
                px[x, y] = (0, 0, 0, 0)
                removed += 1
    # pass 6 (reach_st kept brown-gold crumbs of the ring's back third, outside the box): sweep a wider box (5 px) for gold-hued crumbs, above the ring's lowest row
    sw = sweep
    for y in range(max(0, min(ys) - 5), min(im.height, max(ys) + 2)):
        for x in range(max(0, min(xs) - sw), min(im.width, max(xs) + sw + 1)):
            c2 = px[x, y][:3]
            dark_crumb = sw > 6 and c2 in {(122, 63, 72), (107, 66, 48), (59, 34, 31), (138, 68, 16), (78, 16, 48)} and y < min(ys) + 4
            if px[x, y][3] and (_goldish(c2) or c2 in {(176, 141, 87), (156, 106, 66), (138, 68, 16)} or dark_crumb):
                px[x, y] = (0, 0, 0, 0)
                removed += 1
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    rx, ry = max(5.0, (max(xs) - min(xs)) / 2), max(2.0, (max(ys) - min(ys)) / 2)
    drawn: set = set()
    for k in range(0, 720):
        a = 110 + k * (200 / 720)  # front (180) and top (270), from her lower front round to her upper back
        if 196 <= a <= 203:
            continue  # the crack
        x = int(round(cx + rx * math.cos(math.radians(a))))
        y = int(round(cy + ry * math.sin(math.radians(a))))
        if (x, y) in drawn or not (0 <= x < im.width and 0 <= y < im.height):
            continue
        if px[x, y][3] and not _goldish(px[x, y][:3]):
            continue  # behind her hair / head: the arc passes behind her
        drawn.add((x, y))
        px[x, y] = ((255, 201, 52) if y <= cy else (224, 138, 20)) + (255,)
    # pass 7: crumbs of the old ring that float free (8 px or less, touching nothing) near the halo are removed
    allc = {px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3]}
    bx0, bx1, by0, by1 = min(xs) - sweep - 2, max(xs) + sweep + 2, min(ys) - 6, max(ys) + (8 if sweep > 6 else 3)
    for comp in components(im, allc):
        if len(comp) <= (16 if sweep > 6 else 8) and not any(p in drawn for p in comp) and all(bx0 <= p[0] <= bx1 and by0 <= p[1] <= by1 for p in comp):
            for p in comp:
                px[p] = (0, 0, 0, 0)
                removed += 1
    return im, removed



PRE_ERASE: dict[str, list[tuple[int, int, int, int]]] = {"tw_throw_2": [(67, 13, 77, 27)]}  # session 4: the pale ring over her hooked-back arm (raw px)
PALE_STRAY = {(248, 242, 224), (244, 238, 224), (181, 180, 208), (118, 108, 152)}
HOLD = ["turn_a", "reach_wu", "fan_wu", "pil_wu", "sweep_wu", "dive_hang", "gather", "throw_b", "lance", "stagger"]
HOLD_STEP = 7  # ticks per drawing while a wind-up is held


def strain_variant(cell: Image.Image, up: int, back: int) -> Image.Image:
    """dive_stuck (lead: "a bigger strain"): her claws stay stuck in the floor (the bottom 22 px of the drawing do not move) while everything above
    is pulled `up` px up and `back` px back (the sheet faces +x); the rows at the join stretch, so the arms read as pulled taut."""
    src = cell.load()
    out = Image.new("RGBA", cell.size, (0, 0, 0, 0))
    dst = out.load()
    w, h = cell.size
    b = cell.getbbox()
    stuck_top = b[3] - 22
    for y in range(h):
        for x in range(w):
            if y >= stuck_top:
                dst[x, y] = src[x, y]
                continue
            sy = min(stuck_top, y + up)
            sx = x + back
            dst[x, y] = src[sx, sy] if 0 <= sx < w and 0 <= sy < h else (0, 0, 0, 0)
    return out

def hold_variant(cell: Image.Image, k: int) -> Image.Image:
    """A living hold, by pixel edits on the drawing (never a new drawing, never scaled): the loose back half (her rags and hair trail behind her,
    the sheet faces +x) ripples by up to 1 px a row in a wave whose phase moves with k, and her front claws flex 1 px (down on k 2, up on k 3).
    Sampling from the inside neighbour keeps every row joined: no tears."""
    src = cell.load()
    out = Image.new("RGBA", cell.size, (0, 0, 0, 0))
    dst = out.load()
    w, h = cell.size
    b = cell.getbbox()
    xs = [x for y in range(b[1], b[3]) for x in range(b[0], b[2]) if src[x, y][3]]
    cx = sum(xs) / len(xs)
    split = int(cx) - 6  # left of this: her back, rags and hair
    front = b[2] - 14  # right of this: her reaching claws
    phase = (0.0, 0.0, 2.1, 4.2)[k]
    flex = (0, 0, 1, -1)[k]
    for y in range(h):
        s = int(round(1.2 * math.sin(y / 5.0 + phase)))
        s = max(-1, min(1, s))
        s2 = max(-2, min(2, int(round(2.2 * math.sin(y / 5.0 + phase)))))  # pass 2: the far rags and hair tips move 2 px
        for x in range(w):
            if x < split:
                sx = min(split, max(0, x - (s2 if x < split - 16 else s)))
                p = src[sx, y]
            elif x > front and flex:
                sy = y - flex
                p = src[x, sy] if 0 <= sy < h else (0, 0, 0, 0)
            else:
                p = src[x, y]
            dst[x, y] = p
    return out


def place(im: Image.Image, at: tuple[int, int] | None = None) -> tuple[Image.Image, tuple[int, int]]:
    """Into the cell: her lowest point on the anchor line, her mass centred on the anchor's x. `at`: a fixed offset (the idle loop's drawings share
    the rest key's, so its bob and sway stay in the drawing)."""
    b = im.getbbox()
    xs = []
    px = im.load()
    for y in range(b[1], b[3]):
        for x in range(b[0], b[2]):
            if px[x, y][3]:
                xs.append(x)
    mx = sum(xs) / len(xs)
    cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
    ox = int(round(ANCHOR[0] - mx))
    oy = ANCHOR[1] - b[3]
    if at is not None:
        ox, oy = at
    cell.paste(im, (ox, oy), im)
    return cell, (ox, oy)


def sockets(cell: Image.Image) -> dict:
    px = cell.load()
    b = cell.getbbox()
    pts = [(x, y) for y in range(b[1], b[3]) for x in range(b[0], b[2]) if px[x, y][3]]
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    front = max(pts, key=lambda p: (p[0], -p[1]))  # her front-most pixel (the sheet faces +x): the reaching claw
    gold = [p for p in pts if px[p][:3] in GOLD and p[1] < b[1] + (b[3] - b[1]) * 0.45]
    halo = (sum(p[0] for p in gold) / len(gold), sum(p[1] for p in gold) / len(gold)) if gold else (cx - 10, b[1] + 3)
    head = (halo[0], halo[1] + 7)
    r = lambda p: [int(round(p[0])), int(round(p[1]))]
    return {"feet": [AN_X, ANCHOR[1]], "hand_r": r(front), "palm": r(front), "wrist_r": r((front[0] - 6, front[1])),
            "hand_l": r((front[0] - 10, front[1] + 4)), "head": r(head), "halo": r(halo), "chest": r((cx + 6, cy - 4)), "pelvis": r((cx - 14, cy))}


def main() -> int:
    pal = palette()
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    names: list[str] = []
    cells: list[Image.Image] = []
    report: dict = {"commit": git_hash(), "drawings": {}}
    srcs = dict(DRAWINGS)
    rest_off: tuple[int, int] | None = None
    idle_ok = all((RAW / f"{n}.png").exists() for n in IDLE_FRAMES)
    if idle_ok:
        srcs.update({n: n for n in IDLE_FRAMES})
    for name, src in srcs.items():
        im = clean(Image.open(RAW / f"{src}.png"), pal)
        for (ex0, ey0, ex1, ey1) in PRE_ERASE.get(src, []):  # hand-placed boxes: pale stray shapes PixelLab drew (never her body)
            ep = im.load()
            for ey in range(ey0, ey1 + 1):
                for ex in range(ex0, ex1 + 1):
                    if ep[ex, ey][3] and ep[ex, ey][:3] in PALE_STRAY:
                        ep[ex, ey] = (0, 0, 0, 0)
        im, cut = break_halo(im, HALO_HINT.get(src), src in FORCE_HOLLOW, src in HALO_LOW, HALO_SWEEP.get(src, 6))
        b = im.getbbox()
        at = None
        if name.startswith("idleb_") and rest_off is not None:
            k = IDLE_FRAMES.index(name)
            at = (rest_off[0] + IDLE_SWAY[k], rest_off[1] + IDLE_BOB[k])
        cell, off = place(im, at)
        if name == "rest":
            rest_off = off
            REST_OFF.append(off)
        names.append(name)
        cells.append(cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT))  # the game's Desire art faces +x (desire_visual.gd flips for -x); PixelLab drew her facing left
        report["drawings"][name] = {"src": src, "height_px": b[3] - b[1], "width_px": b[2] - b[0], "halo_px_removed": cut}
    # Run 16 B: drawings a later tool has already cleaned (palette, alpha, halo arc) and placed by hand: (name, png facing left, (ox, oy) in the cell)
    for name, path, at in EXTRA:
        im = Image.open(path).convert("RGBA")
        b = im.getbbox()
        cell, _off = place(im, at)
        names.append(name)
        cells.append(cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
        report["drawings"][name] = {"src": Path(path).stem, "height_px": b[3] - b[1], "width_px": b[2] - b[0], "halo_px_removed": 0}
    # session 5 (lead, T1: "she holds one pose for all 230 ticks and never turns"): the turn, from existing drawings re-posed. turn_a = her rest
    # drawing mirrored (her back to him), turn_b = the fan wind-up mirrored (she rises, still turned away), turn_c = the fan wind-up (she has turned).
    # session 6: turn_m, a 3/4 in-between: the pillar wind-up (upright, arms raised either side, wings both sides) reads as her front, mid-turn
    for nm, base, flip in (("turn_a", "rest", True), ("turn_b", "fan_wu", True), ("turn_m", "pil_wu", False), ("turn_c", "fan_wu", False)):
        c0 = cells[names.index(base)]
        if flip:
            c1 = Image.new("RGBA", c0.size, (0, 0, 0, 0))
            c1.paste(c0.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (-(CELL[0] - 1 - 2 * AN_X), 0))  # mirrored about the anchor, not the cell centre
            c0 = c1
        names.append(nm)
        cells.append(c0.copy())
        report["drawings"][nm] = dict(report["drawings"][base], src=f"{report['drawings'][base]['src']}{' mirrored' if flip else ''} (turn)")
    # session 4 (lead: "every wind-up held 40-70 ticks on one drawing must stay alive"): 3 hold variants per held drawing, by pixel edits only
    for base in HOLD:
        bi = names.index(base)
        for k in (1, 2, 3):
            names.append(f"{base}~{k}")
            if base == "turn_a":  # mirrored: her back is on the other side, so the ripple runs on a mirror of it
                flip = Image.Transpose.FLIP_LEFT_RIGHT
                cells.append(hold_variant(cells[bi].transpose(flip), k).transpose(flip))
            else:
                cells.append(hold_variant(cells[bi], k))
            report["drawings"][f"{base}~{k}"] = dict(report["drawings"][base], src=f"{report['drawings'][base]['src']} + hold variant {k}")
    for nm, up, back in (("strain_1", 2, 1), ("strain_2", 4, 2)):
        names.append(nm)
        cells.append(strain_variant(cells[names.index("pil_rel")], up, back))
        report["drawings"][nm] = dict(report["drawings"]["pil_rel"], src=f"pilrel1 + strain (up {up}, back {back})")
    rows = (len(cells) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * CELL[0], rows * CELL[1]), (0, 0, 0, 0))
    glow = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    frames = []
    sock: dict = {}
    for i, (n, c) in enumerate(zip(names, cells)):
        x, y = (i % COLS) * CELL[0], (i // COLS) * CELL[1]
        sheet.paste(c, (x, y))
        g = Image.new("RGBA", CELL, (0, 0, 0, 0))
        gp, cp = g.load(), c.load()
        hs = sock_pre = sockets(c)["halo"]
        for yy in range(CELL[1]):
            for xx in range(CELL[0]):
                if cp[xx, yy][3] and cp[xx, yy][:3] in GOLD:
                    if abs(xx - hs[0]) <= 14 and abs(yy - hs[1]) <= 8 and (xx + yy) % 2:
                        continue  # lead: the arc bloomed into a gold blob at 1x: only every other arc pixel glows (the body still draws it whole)
                    gp[xx, yy] = cp[xx, yy]
        glow.paste(g, (x, y))
        frames.append({"filename": n, "frame": {"x": x, "y": y, "w": CELL[0], "h": CELL[1]}})
        sock[n] = sockets(c)
        if n.startswith("catch"):  # lane D: where the falling hero lands in her hands (the top of her open front hands, 2 px above)
            cp2 = c.load()
            cb = c.getbbox()
            hx = sock[n]["hand_r"][0]
            top_pts = [(x, y) for y in range(cb[1], cb[3]) for x in range(max(0, hx - 16), min(CELL[0], hx + 2)) if cp2[x, y][3]]
            ty = min(p[1] for p in top_pts)
            xs_top = [p[0] for p in top_pts if p[1] <= ty + 3]
            sock[n]["cradle"] = [int(round(sum(xs_top) / len(xs_top))), ty - 2]
    idx = {n: i for i, n in enumerate(names)}
    anims: dict = {}

    def add(name: str, seq: list[tuple[str, int]], loop: bool, src: str) -> None:
        t2f: list[int] = []
        for d, t in seq:
            if d in HOLD and t >= 2 * HOLD_STEP:  # a long hold cycles the drawing and its variants every HOLD_STEP ticks: same total, so lane A's timing is unchanged
                cyc = [d, f"{d}~1", f"{d}~2", f"{d}~3"]
                k = 0
                left = t
                while left > 0:
                    n = HOLD_STEP if left >= 2 * HOLD_STEP else left
                    t2f += [idx[cyc[k % 4]]] * n
                    left -= n
                    k += 1
                continue
            t2f += [idx[d]] * max(1, t)
        anims[name] = {"first": t2f[0], "count": len(set(t2f)), "tick_to_frame": t2f, "loop": loop, "ticks": len(t2f), "source": src}

    if idle_ok:
        add("idle", [(n, 9) for n in IDLE_FRAMES], True, "R15 C: animate_image of the rest key (cda8c4e9), 8 drawings x 9 ticks, a 3 px bob and 1 px sway baked in")
    else:
        add("idle", [("rest", 72)], True, "R15 C: the rest key held (the idle loop comes next)")
    for n, (seq, loop) in ANIMS.items():
        add(n, seq, loop, "R15 C key frames (DESIRE_FIGHT.md section 8)")
    old = json.loads((ROOT / "assets" / "approved" / "bosses" / "desire" / "desire.json").read_text())["animations"]
    for n, parts in OLD_ALIASES.items():
        total = int(old.get(n, {}).get("ticks", len(old.get(n, {}).get("tick_to_frame", [0] * 30))))
        seq = [(d, max(1, int(round(share * total)))) for d, share in parts]
        diff = total - sum(t for _, t in seq)
        seq[-1] = (seq[-1][0], max(1, seq[-1][1] + diff))
        add(n, seq, bool(old.get(n, {}).get("loop", False)), f"R15 C alias of the Run 14 '{n}' over the new drawings ({total} ticks, unchanged)")
    meta = {"schema": "boss-1", "boss": "desire", "source": "tools/r15/desire_build.py (direction C, THE HUNGER)", "cell": list(CELL), "anchor": [AN_X, ANCHOR[1]], "faces": "+x",
            "atlas_cols": COLS, "sheet": list(sheet.size), "glow_sheets": ["desire_glow.png"],
            "standing_height_px": report["drawings"]["rest"]["height_px"], "frame_names": names, "frames": frames, "animations": anims, "sockets": sock}
    sheet.save(OUT / "desire.png")
    glow.save(OUT / "desire_glow.png")
    (OUT / "desire.json").write_text(json.dumps(meta, indent=1))
    (PROOF / "build_report.json").write_text(json.dumps(report, indent=1))
    # 3x contact sheet of every drawing, with the hero for scale and the anchor line
    hero = Image.open(ROOT / "assets" / "approved" / "hero" / "hero_v2_strips" / "idle.png").convert("RGBA").crop((0, 0, 48, 64))
    hero = hero.crop(hero.getbbox())
    cs = Image.new("RGBA", (COLS // 2 * (CELL[0] + 40) * 3, ((len(cells) + 7) // 8) * (CELL[1] + 14) * 3), (26, 21, 38, 255))
    d = ImageDraw.Draw(cs)
    for i, (n, c) in enumerate(zip(names, cells)):
        tile = Image.new("RGBA", (CELL[0] + 40, CELL[1]), (26, 21, 38, 255))
        tile.alpha_composite(hero, (2, ANCHOR[1] - hero.height))
        tile.alpha_composite(c, (40, 0))
        ImageDraw.Draw(tile).line((0, ANCHOR[1], tile.width, ANCHOR[1]), fill=(74, 65, 102, 255))
        x, y = (i % 8) * (CELL[0] + 40) * 3, (i // 8) * (CELL[1] + 14) * 3
        cs.alpha_composite(tile.resize((tile.width * 3, tile.height * 3), Image.NEAREST), (x, y))
        rd = report["drawings"][n]
        d.text((x + 4, y + CELL[1] * 3 + 4), f"{n}  {rd['height_px']}x{rd['width_px']} px", fill=(255, 201, 52))
    d.text((4, cs.height - 12), f"{report['commit']}  Desire R15 (C, THE HUNGER) key drawings, 3x, the hero for scale", fill=(181, 180, 208))
    cs.convert("RGB").save(PROOF / "keys_contact_3x.png")
    print(json.dumps(report, indent=1))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
