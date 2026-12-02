#!/usr/bin/env python3
"""Run 16 lane B: Desire's Run 16 drawings and clips, added to look C's sheet (assets/bosses/desire_r15/, the sheet the game loads).

  python -I tools/r16b/desire_r16.py            (then a Godot import)

It prepares every new drawing (PixelLab, docs/pixellab_log_r16_b.md, raw in assets/wip/desire_r16/raw/, facing LEFT like Run 15's):
snapped to art/palette.json, alpha 0/255, floor specks and stray floating bits removed, the halo ring broken to look C's thin arc, smears
drawn where the contract asks for one. Then it hands them to Run 15's builder (tools/r15/desire_build.py, EXTRA) with a cell offset each,
adds the clips under the contract's names (data/bosses/desire_moves.json, lane A) and writes the contract's key ticks into desire.json
(`r16`: starts, hold, contact) so lane A can cut ticks from the hold and a test can pin the key poses to their ticks.

Placement (no rotating or sliding of one drawing: every tick map entry is its own drawing). A KEY drawing gets its offset by rule (its
lowest point on the floor line; the wind-up keeps the rest key's x; the flight puts the claw tips 74 px in front of the anchor). The
in-betweens of a PixelLab chain A -> B share their keys' canvases, so in-between i of n gets the offset of A moved i/n of the way to B's.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r15"))
import desire_build as b  # noqa: E402

RAW = ROOT / "assets" / "wip" / "desire_r16" / "raw"
READY = ROOT / "assets" / "wip" / "desire_r16" / "ready"
FLOOR = b.ANCHOR[1]
SPECK = {(138, 68, 16), (224, 138, 20), (156, 106, 66), (176, 141, 87), (255, 201, 52), (255, 240, 138)}  # the dust and drips PixelLab bakes in at the floor
TIP_FRONT = 74  # px: the flight's claw tips in front of the anchor (contract: at least 72)

# ---------------------------------------------------------------- how each source is prepared
RING = {(176, 141, 87), (224, 138, 20), (255, 201, 52), (255, 240, 138), (138, 68, 16), (156, 106, 66), (242, 169, 59)}  # the colours PixelLab draws the halo ring in
# the halo ring's centre on each key (raw px, found by listing the gold groups and looking); an in-between starts its search from the point between its keys'
HALO_AT: dict[str, tuple[int, int]] = {"rest": (27, 28), "coil2": (23, 54), "coil1": (27, 72), "flight1": (45, 44), "skid3": (30, 42), "skid2": (31, 45),
                                       "open0": (37, 55), "open2": (34, 59),
                                       # session 2: keys whose ring is drawn in pieces (auto_hint wants one piece of 12 px), or has no ring at all (the point over its head)
                                       "rakest2": (47, 52), "rakeopen2": (42, 29), "rakest0": (40, 33), "spread1": (67, 27), "aircoil1": (24, 45),
                                       "blown2": (28, 48), "blown1": (40, 30), "reel2": (90, 16), "vin1": (25, 61), "pilwu2": (64, 21), "pilrel1": (31, 33),
                                       "fanrel3": (33, 43), "fanrec2": (34, 30), "stalk3": (30, 44), "fallback2": (21, 80), "dhangb2": (76, 113), "front1": (63, 18),
                                       "rakeflat2": (43, 26), "scycut2": (50, 45), "wu2": (40, 34), "lance0": (72, 31)}
# raw px boxes emptied before anything else: a stray second claw the generator drew in the air above the coil's raised arm, joined to it by one pixel
ERASE_BOX: dict[str, tuple[int, int, int, int]] = {"tw_coilh_1": (60, 0, 127, 39), "tw_coilh_2": (60, 0, 127, 39), "tw_coilh_3": (60, 0, 127, 39),
                                                   # a white squiggle the generator drew over the hunched hold (the key's top is row 17)
                                                   "tw_gathh_1": (0, 0, 127, 16), "tw_gathh_2": (0, 0, 127, 16), "tw_gathh_3": (0, 0, 127, 16)}
BRIGHT = {(224, 138, 20), (255, 201, 52), (255, 240, 138), (242, 169, 59)}  # the golds only a halo or a drip is drawn in
ARC_RX, ARC_RY = 8, 3  # the arc is the same size on every drawing, so it never shimmers between in-betweens


# drawings whose arc is put by rule 4 px over the top of the head (the hint's column), not where the ring was: the stalk's ring is drawn across its
# forehead on the key and in three different places on its loop, so "where the ring was" hid the arc in its hair or left it 10 px in the air
ARC_OVER_HEAD: set[str] = {"stalk3", "tw_stalk"}


def fix_halo(im: Image.Image, hint: tuple[int, int], over_head: bool = False) -> set:
    """Pass 2 (pass 1 used Run 15's break_halo: it left second rings, drew arcs of every size and took a claw's drips for the ring). The ring nearest
    the hint is found (the largest gold-only group whose centre is within 22 x 16 px of it), it and its crumbs are erased, the holes it leaves in
    the hair are filled from their neighbours, and look C's arc is drawn at its centre: 200 degrees over the front and top, 1 px, one crack, always
    ARC_RX x ARC_RY. No ring found: the arc goes at the hint. Returns the arc's pixels."""
    import math
    px = im.load()
    bb = im.getbbox()
    comps = b.components(im, RING)
    best = None
    for c in comps:
        xs, ys = [q[0] for q in c], [q[1] for q in c]
        cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
        ringlike = len(c) >= 10 and max(xs) - min(xs) >= 8 and max(ys) - min(ys) >= 2 and max(ys) < bb[3] - 12  # never the drips at its claws
        if ringlike and abs(cx - hint[0]) <= 30 and abs(cy - hint[1]) <= 30 and (best is None or len(c) > len(best[0])):
            best = (c, cx, cy)
    cx, cy = (best[1], best[2]) if best else hint
    holes = []
    for c in comps:  # the ring and its gold crumbs (a dotted ring has no big piece: its crumbs round the hint go too)
        xs, ys = [q[0] for q in c], [q[1] for q in c]
        near = len(c) < 40 and abs((min(xs) + max(xs)) / 2 - cx) <= 16 and abs((min(ys) + max(ys)) / 2 - cy) <= 11
        piece = len(c) < 60 and any(px[q][:3] in BRIGHT for q in c) and abs((min(xs) + max(xs)) / 2 - cx) <= 24 and abs((min(ys) + max(ys)) / 2 - cy) <= 18  # session 2: a ring drawn in pieces, further out
        if (best and c is best[0]) or near or piece:
            for q in c:
                px[q] = (0, 0, 0, 0)
                holes.append(q)
    for _pass in range(2):  # the ring crossed the hair: fill each hole that is mostly surrounded by the body with its commonest neighbour
        for (x, y) in holes:
            if px[x, y][3]:
                continue
            nb = [px[x + dx, y + dy] for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and 0 <= x + dx < im.width and 0 <= y + dy < im.height]
            solid = [c for c in nb if c[3]]
            if len(solid) >= 5:
                px[x, y] = max(set(solid), key=solid.count)
    # what is left of the ring in other colours (pale highlights) now floats free near where it was: remove it
    allc = {px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3]}
    loose = sorted(b.components(im, allc), key=len, reverse=True)[1:]
    for c in loose:
        xs, ys = [q[0] for q in c], [q[1] for q in c]
        if len(c) < 80 and abs((min(xs) + max(xs)) / 2 - cx) <= 20 and abs((min(ys) + max(ys)) / 2 - cy) <= 14:
            for q in c:
                px[q] = (0, 0, 0, 0)
    if over_head:
        for c in comps:  # every gold group round and above its head goes (the ring, wherever it was drawn)
            xs, ys = [q[0] for q in c], [q[1] for q in c]
            if len(c) < 80 and abs((min(xs) + max(xs)) / 2 - hint[0]) <= 26 and max(ys) < hint[1] + 8:
                for q in c:
                    px[q] = (0, 0, 0, 0)
        tops = [y for x in range(max(0, hint[0] - 8), min(im.width, hint[0] + 9)) for y in range(im.height) if px[x, y][3]]
        if tops:
            cx, cy = hint[0], min(tops) - 4
    arc: set = set()
    for k in range(720):
        ang = 110 + k * (200 / 720)
        if 196 <= ang <= 203:
            continue  # the crack
        x = int(round(cx + ARC_RX * math.cos(math.radians(ang))))
        y = int(round(cy + ARC_RY * math.sin(math.radians(ang))))
        if (x, y) in arc or not (0 <= x < im.width and 0 <= y < im.height) or px[x, y][3]:
            continue  # behind its hair or head
        arc.add((x, y))
        px[x, y] = ((255, 201, 52) if y <= cy else (224, 138, 20)) + (255,)
    return arc


def drop_specks(im: Image.Image, rows: int = 14, max_px: int = 14) -> int:
    """Floor dust and drips baked into the drawing: small gold or brown groups in the lowest `rows` px that touch nothing else."""
    px = im.load()
    bb = im.getbbox()
    cut = 0
    for y in range(bb[3] - rows, bb[3]):  # pass 2: the orange-brown dust touches its hands, so the group test below kept it; its two colours go from the floor rows
        for x in range(im.width):
            if px[x, y][3] and px[x, y][:3] in ((138, 68, 16), (224, 138, 20)):
                px[x, y] = (0, 0, 0, 0)
                cut += 1
    for comp in b.components(im, SPECK):
        ys = [p[1] for p in comp]
        if len(comp) > max_px or min(ys) < bb[3] - rows:
            continue
        touching = False
        for (x, y) in comp:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    q = (x + dx, y + dy)
                    if 0 <= q[0] < im.width and 0 <= q[1] < im.height and px[q][3] and px[q][:3] not in SPECK:
                        touching = True
        if not touching:
            for p in comp:
                px[p] = (0, 0, 0, 0)
            cut += len(comp)
    return cut


def drop_floor_line(im: Image.Image) -> int:
    """A ground line the generator draws under a figure that touches the floor (the grasp key: a dark 1 px line as wide as the figure): a row in the
    lowest 3 rows that is mostly dark outline and wider than half the figure loses the outline pixels that carry nothing above them."""
    px = im.load()
    bb = im.getbbox()
    dark = {(11, 9, 18), (26, 21, 38), (35, 32, 43), (46, 39, 66)}
    cut = 0
    for y in range(bb[3] - 3, bb[3]):
        row = [x for x in range(bb[0], bb[2]) if px[x, y][3]]
        if len(row) < (bb[2] - bb[0]) * 0.5 or sum(1 for x in row if px[x, y][:3] in dark) < len(row) * 0.7:
            continue
        for x in row:
            if px[x, y][:3] in dark and not px[x, y - 1][3]:
                px[x, y] = (0, 0, 0, 0)
                cut += 1
    return cut


def drop_floaters(im: Image.Image, keep: set, max_px: int = 150, far: int = 4) -> int:
    """Stray bits the generator leaves in the air (a second claw, crumbs of a ring): small groups further than `far` px from the body."""
    px = im.load()
    allc = {px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3]}
    comps = sorted(b.components(im, allc), key=len, reverse=True)
    if len(comps) < 2:
        return 0
    main = comps[0]
    step = main[::3]
    cut = 0
    for comp in comps[1:]:
        if len(comp) > max_px or any(q in keep for q in comp):
            continue
        d = min((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 for p in comp[::2] for q in step)
        if d > far * far:
            for p in comp:
                px[p] = (0, 0, 0, 0)
            cut += len(comp)
    return cut


def smear(im: Image.Image, n: int, share: float) -> Image.Image:
    """A drawn smear for a fast frame (it moves toward -x here, the raw drawings face left): every trailing edge inside the front `share` of the
    body is pulled back `n` px in the colour just inside the edge, the far half of it thinned with a checker dither (alpha stays 0 or 255)."""
    src = im.load()
    out = im.copy()
    dst = out.load()
    bb = im.getbbox()
    x_max = bb[0] + int((bb[2] - bb[0]) * share)
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], min(bb[2], x_max)):
            if not src[x, y][3] or (x + 1 < im.width and src[x + 1, y][3]):
                continue
            col = src[x - 1, y] if x - 1 >= 0 and src[x - 1, y][3] else src[x, y]
            for j in range(1, n + 1):
                xx = x + j
                if xx >= im.width or src[xx, y][3]:
                    break
                if j > n // 2 and (xx + y) % 2:
                    continue
                dst[xx, y] = col
    return out


# ---------------------------------------------------------------- session 3: drawings made by hand (pixel edits by rule on one drawing; no generation)
INK = (11, 9, 18)


def breathe(im: Image.Image, chest: int, tips: int) -> Image.Image:
    """A held pose that breathes (critic, Build 1: "the coil hold must breathe: hair and rag tips, a 1 px chest rise"). chest 1: the top edge of its
    back, over the middle of the body, rises 1 px. tips +1 / -1: the rear 12% of the drawing (rag and wing tips) drops or lifts 1 px and the
    front-most hair creeps 1 px forward (+1 only). Every edit keeps the drawing joined (a pixel is copied to its neighbour, never cut loose)."""
    src = im.load()
    out = im.copy()
    dst = out.load()
    bb = im.getbbox()
    w = bb[2] - bb[0]
    if chest:
        for x in range(bb[0] + int(w * 0.38), bb[0] + int(w * 0.72)):
            col = [y for y in range(bb[1], bb[3]) if src[x, y][3]]
            if col and col[0] - 1 >= 0:
                dst[x, col[0] - 1] = src[x, col[0]]
                if col[0] + 1 < im.height and src[x, col[0] + 1][3]:
                    dst[x, col[0]] = src[x, col[0] + 1]
    if tips:
        for x in range(bb[0] + int(w * 0.88), bb[2]):
            for y in (range(im.height - 1, 0, -1) if tips > 0 else range(0, im.height - 1)):
                sy = y - tips
                dst[x, y] = src[x, sy] if 0 <= sy < im.height else (0, 0, 0, 0)
        if tips > 0:
            for y in range(bb[1], bb[3]):
                if src[bb[0], y][3] and bb[0] - 1 >= 0:
                    dst[bb[0] - 1, y] = src[bb[0], y]
    return out


def _hands(im: Image.Image, cols: int = 9) -> list[tuple[int, int]]:
    """The row ranges of its hands: the groups of rows that have pixels in the front `cols` columns."""
    px = im.load()
    bb = im.getbbox()
    rows = [y for y in range(bb[1], bb[3]) if any(px[x, y][3] for x in range(bb[0], bb[0] + cols))]
    groups: list[list[int]] = []
    for y in rows:
        if groups and y - groups[-1][-1] <= 1:
            groups[-1].append(y)
        else:
            groups.append([y])
    return [(g[0], g[-1]) for g in groups if len(g) >= 3]


def reach(im: Image.Image) -> Image.Image:
    """The reach (critic: "it glides through him in one stiff pose"): both arms 2 px longer (two columns added behind the hands, the hands move
    forward) and the fingers spread: in the front 6 columns the top finger lifts 1 px and the bottom finger drops 1 px."""
    src = im.load()
    out = im.copy()
    dst = out.load()
    bb = im.getbbox()
    cut = bb[0] + 12
    for y in range(im.height):
        for x in range(bb[0] - 2, cut):
            sx = x + 2 if x + 2 < cut else cut
            dst[x, y] = src[sx, y] if 0 <= x and src[sx, y][3] else (0, 0, 0, 0)
    src2 = out.copy().load()
    for (y0, y1) in _hands(out):
        for x in range(bb[0] - 2, bb[0] + 4):
            col = [y for y in range(y0, y1 + 1) if src2[x, y][3]]
            if len(col) >= 2:
                if not src2[x, col[0] - 1][3]:
                    dst[x, col[0] - 1] = src2[x, col[0]]
                if not src2[x, col[-1] + 1][3]:
                    dst[x, col[-1] + 1] = src2[x, col[-1]]
    return out


FIST = {1: [".kkkk.", "kcccdk", "kccddk", "kkccdk", "kccddk", ".kkkk."],   # half closed: the fingers curling in (the notch is the gap between them)
        2: [".kkk.", "kccdk", "kcddk", "kccdk", ".kkk."]}                           # shut


def close_hands(im: Image.Image, step: int) -> Image.Image:
    """The snatch (critic: "the hands never snatch"), drawn by hand on the FLIGHT key (flightb2), pixel by pixel from a printed grid of its two
    hands: the spread fingers of each hand are erased and a closing fist is drawn in that hand's own colours (the far hand in its shadow
    lavender, the near hand ivory with one skin-light knuckle), joined to its forearm. step 1: half closed (6 x 6, its front 1 px behind the open
    hand's); step 2: shut (5 x 5, 2 px behind). Passes 1-2 tried to find the hands by rule and drew one flat square; this is placed by eye.
    Coordinates are from the drawing's top-left corner (its bbox), so a re-prepared key keeps working."""
    src = im.load()
    out = im.copy()
    dst = out.load()
    bb = im.getbbox()
    ox, oy = bb[0], bb[1]
    far = {"k": INK, "c": (184, 165, 138), "d": (74, 65, 102)}
    near = {"k": INK, "c": (248, 242, 224), "d": (244, 238, 224)}
    pat = FIST[step]
    n = len(pat)
    # the far hand: fingers in x 0..7, y 28..37 of the box; its forearm starts at x 7
    for x in range(ox - 4, ox + 7):
        for y in range(oy + 28, oy + 38):
            if 0 <= x:
                dst[x, y] = (0, 0, 0, 0)
    fx, fy = ox + (2 if step == 2 else 1), oy + 29
    for j, row in enumerate(pat):
        for i, ch in enumerate(row):
            if ch != ".":
                dst[fx + i, fy + j] = far[ch] + (255,)
    for x in range(fx + n, ox + 7):  # wrist: the forearm's two rows carried forward
        dst[x, oy + 30] = (184, 165, 138, 255)
        dst[x, oy + 31] = INK + (255,)
    # the near hand: fingers in x 0..12, y 37..50; its forearm starts at x 13
    for x in range(ox, ox + 13):
        for y in range(oy + 37, oy + 51):
            dst[x, y] = (0, 0, 0, 0)
    for x in range(ox + 13, ox + 17):  # the two fingers that hung from the wrist
        for y in range(oy + 44, oy + 51):
            dst[x, y] = (0, 0, 0, 0)
    fx, fy = ox + (7 if step == 2 else 6), oy + 38
    for j, row in enumerate(pat):
        for i, ch in enumerate(row):
            if ch != ".":
                dst[fx + i, fy + j] = near[ch] + (255,)
    dst[fx + 2, fy + 2] = (239, 184, 147, 255)  # one knuckle
    for x in range(fx + n, ox + 13):  # wrist
        for y in range(oy + 38, oy + 43):
            dst[x, y] = src[ox + 13, y]
    return out


MAROONS = {(90, 30, 46), (78, 16, 48), (122, 63, 72), (59, 34, 31)}


def redraw_arm(im: Image.Image, erase: list, pts: list, hand: str, fan: list | None = None) -> Image.Image:
    """Last session, by hand (no generations left): one arm of a key drawing is taken off and drawn again in a new place. `erase` = raw px boxes
    (x0, y0, x1, y1, mode): mode "all" empties the box, "arm" takes only the arm's own colours (bone, ivory, skin, their ink) and leaves the
    wing's maroons, "drips" takes only thin tan / bone bits. The new arm is a polyline `pts` from the shoulder: 3 px wide (an ink edge each side,
    a bone core with an ivory highlight every third pixel), ending in a hand: "point" = one finger 4 px on, "open" = three fingers splayed,
    EMPTY. `fan` = extra end points drawn from the shoulder as a dithered bone smear (the arc the arm has just swept through)."""
    import math
    out = im.copy()
    px = out.load()
    arm_cols = {(184, 165, 138), (244, 238, 224), (248, 242, 224), (239, 184, 147), (217, 203, 176), (192, 122, 98), (156, 106, 66), (176, 141, 87)}
    for (x0, y0, x1, y1, mode) in erase:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                c = px[x, y]
                if not c[3]:
                    continue
                if mode == "all" or (mode == "arm" and c[:3] not in MAROONS) or (mode == "drips" and c[:3] in {(184, 165, 138), (156, 106, 66), (176, 141, 87)}):
                    px[x, y] = (0, 0, 0, 0)
    if erase:
        for _pass in range(2):  # ink the erase left hanging in the air (touching nothing but ink) goes too
            for (x0, y0, x1, y1, _m) in erase:
                for y in range(y0 - 1, y1 + 2):
                    for x in range(x0 - 1, x1 + 2):
                        if px[x, y][3] and px[x, y][:3] == INK:
                            nb = [px[x + dx, y + dy] for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy)]
                            if not any(n[3] and n[:3] != INK for n in nb):
                                px[x, y] = (0, 0, 0, 0)
    d = ImageDraw.Draw(out)
    for end in (fan or []):
        sx, sy = pts[0]
        n = int(max(abs(end[0] - sx), abs(end[1] - sy)))
        for i in range(4, n + 1):
            x, y = int(round(sx + (end[0] - sx) * i / n)), int(round(sy + (end[1] - sy) * i / n))
            if (x + y) % 2 == 0 and not px[x, y][3]:
                px[x, y] = (184, 165, 138, 255)
    # pass 2: a 2 px bone arm inside a 4 px ink line (pass 1 was a 1 px core with a highlight every third pixel: a dashed stick, not an arm)
    d.line(pts, fill=INK + (255,), width=4)
    d.line(pts, fill=(184, 165, 138, 255), width=2)
    d.line([(x, y - 1) for (x, y) in pts], fill=(217, 203, 176, 255), width=1)  # its lit upper edge
    (ax, ay), (bx, by) = pts[-2], pts[-1]
    ang = math.atan2(by - ay, bx - ax)
    for da in ((0.0,) if hand == "point" else (-0.55, 0.0, 0.55)):
        for i in range(1, 6 if hand == "point" else 5):
            x, y = int(round(bx + math.cos(ang + da) * i)), int(round(by + math.sin(ang + da) * i))
            if 0 <= x < im.width and 0 <= y < im.height:
                px[x, y] = ((244, 238, 224) if i < 4 else (74, 65, 102)) + (255,)
    return out


def wing_blade(im: Image.Image) -> Image.Image:
    """The Scythe's cut key came back with its forward wing as a 1-2 px spar (all four candidates). By hand: under the spar, from its tip back
    to the body, a wing membrane is hung: 1 px at the tip growing to 10 px, in the wing's own maroons with a bone leading edge (the spar), a
    dark lower edge and a ragged trailing line (a notch every 6 px). Only empty pixels are drawn."""
    out = im.copy()
    px = out.load()
    bb = im.getbbox()
    spar = {}
    for x in range(bb[0], bb[0] + 60):
        col = [y for y in range(bb[1], bb[3]) if px[x, y][3]]
        if col and len(col) <= 3:
            spar[x] = max(col)
        elif col and spar:
            break
    if len(spar) < 12:
        return out
    x_tip, x_end = min(spar), max(spar)
    for x in range(x_tip, x_end + 1):
        if x not in spar:
            continue
        t = (x - x_tip) / max(1, x_end - x_tip)
        depth = 1 + int(round(9 * t)) - (2 if (x - x_tip) % 6 == 5 else 0)
        for d in range(1, max(1, depth) + 1):
            y = spar[x] + d
            if y >= im.height or px[x, y][3]:
                break
            px[x, y] = ((78, 16, 48) if d >= depth - 1 else (90, 30, 46)) + (255,)
        y = spar[x] + max(1, depth) + 1
        if y < im.height and not px[x, y][3]:
            px[x, y] = INK + (255,)
    return out


def wing_smear(im: Image.Image, length: int) -> Image.Image:
    """Build 3 critic: "the Scythe's cut has no drawn arc". A pale smear trailing off the blade wing's leading edge, so the cut can be seen: from
    the wing's tip back `length` px, a band above the wing's top line, 4 rows at the tip thinning to 1, ivory then bone, lifting away from the
    wing toward its tail (the wing came down from above), its far third a checker dither. Drawn only where the drawing is empty. Three
    drawings carry it (long, shorter, a trace)."""
    out = im.copy()
    px = out.load()
    src = im.load()
    bb = im.getbbox()
    for j in range(length):
        x = bb[0] + j
        if x >= im.width:
            break
        col = [y for y in range(bb[1], bb[3]) if src[x, y][3]]
        if not col:
            continue
        t = j / float(length)
        top = min(col) - 1 - int(round(t * t * 7))
        rows = 5 if t < 0.3 else (4 if t < 0.55 else (3 if t < 0.8 else 2))  # pass 2: bolder and longer (pass 1 was a 28 px pale edge)
        for r_ in range(rows):
            y = top - r_
            if y < 0 or src[x, y][3]:
                continue
            if t > 0.66 and (x + y) % 2:
                continue
            px[x, y] = ((244, 238, 224) if t < 0.55 and r_ < rows - 1 else (184, 165, 138)) + (255,)
    return out


def r15_hold(im: Image.Image, k: int) -> Image.Image:
    """Run 15's living-hold edit (tools/r15/desire_build.hold_variant: the rags and hair behind it ripple 1-2 px, the front claws flex 1 px) on a
    Run 16 drawing. It is written for a drawing that faces +x; these face left, so it is applied to the mirror."""
    f = Image.Transpose.FLIP_LEFT_RIGHT
    return b.hold_variant(im.transpose(f), k).transpose(f)


def floor_smear(im: Image.Image, length: int) -> Image.Image:
    """Build 2 critic: the Rake's blow is "an arm in the dark with no arc drawn". A pale claw smear along the floor behind the sweeping claws, so
    the blow and its reach can be seen: from the claw tips back `length` px, 3 rows on the floor, ivory then bone, its far half a checker dither,
    thinning to 1 row at its tail. Drawn only where the drawing is empty. Three drawings carry it (long, shorter, a trace)."""
    out = im.copy()
    px = out.load()
    bb = im.getbbox()
    low = [(x, y) for y in range(bb[3] - 6, bb[3]) for x in range(bb[0], bb[0] + 14) if px[x, y][3]]
    if not low:
        return out
    x0 = min(q[0] for q in low)
    yb = max(q[1] for q in low)
    src = im.load()
    for j in range(length):  # pass 2: the arm itself lies on the floor rows, so pass 1 drew almost nothing: the smear rides on top of the arm
        x = x0 + j
        if x >= im.width:
            break
        col = [y for y in range(yb - 12, yb + 1) if src[x, y][3]]
        top = min(col) if col else yb + 1
        rows = 5 if j < length * 0.3 else (4 if j < length * 0.55 else (3 if j < length * 0.8 else 2))  # pass 3: bolder (pass 2 was a 1 px pale edge)
        for r_ in range(1, rows + 1):
            y = top - r_
            if y < 0 or src[x, y][3]:
                continue
            if j > length * 0.7 and (x + y) % 2:
                continue
            px[x, y] = ((244, 238, 224) if j < length * 0.55 and r_ <= rows - 1 else (184, 165, 138)) + (255,)
    return out


WING_DARK, WING_MID, CREAM, BONE_TAN, BONE_PALE = (78, 16, 48), (90, 30, 46), (244, 238, 224), (184, 165, 138), (217, 203, 176)
# the lunge's OPEN family: the generator turned its wings into a pale red rag and drew its bare back in amber skin tones
OPEN_FAMILY = ("open2", "tw_limp", "tw_openh", "tw_up")
AMBER_TO_BONE = {(239, 184, 147): BONE_PALE, (192, 122, 98): BONE_TAN, (232, 130, 58): BONE_TAN, (156, 106, 66): BONE_TAN, (176, 141, 87): BONE_TAN, (242, 169, 59): BONE_TAN}


def open_family_fix(im: Image.Image) -> None:
    """Critic, Build 1: "the skid jumps into the slump: the cream wings vanish, an amber back appears; carry the wings through and make the bare
    back bone-pale, not amber (amber is too close to parry gold)". The rag (its light red, more than 250 px of it) is recoloured to the wing's own
    maroons and gets the wing's cream feather edge along its lower side (the lowest 3 px of each column of it); the amber back goes to bone."""
    px = im.load()
    bb = im.getbbox()
    rag = [(x, y) for y in range(bb[1], bb[3]) for x in range(bb[0], bb[2]) if px[x, y][3] and px[x, y][:3] == (122, 63, 72)]
    if len(rag) > 120:
        for (x, y) in rag:
            px[x, y] = WING_MID + (255,)
        ragset = set(rag)
        for x in range(bb[0], bb[2]):
            col = sorted(y for (xx, y) in ragset if xx == x)
            if len(col) < 8:
                continue
            low = col[-1]
            for k, y in enumerate(range(low, low - 4, -1)):
                if (x, y) in ragset:
                    px[x, y] = (BONE_TAN if k == 0 or x % 5 == 0 else CREAM) + (255,)
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            c = px[x, y][:3]
            if px[x, y][3] and c in AMBER_TO_BONE and y < bb[3] - 12:  # not its claws on the floor
                px[x, y] = AMBER_TO_BONE[c] + (255,)


ARCS: dict[str, set] = {}  # prepared drawing -> its arc's pixels (raw px), for plain_arcs()
IVORY, BONE = (244, 238, 224), (184, 165, 138)  # desire_ivory, bone_tan


NO_GOLD = {(138, 68, 16): (122, 63, 72), (255, 200, 144): (239, 184, 147), (255, 201, 52): (244, 238, 224), (255, 240, 138): (248, 242, 224), (224, 138, 20): (184, 165, 138), (242, 169, 59): (184, 165, 138),
           (232, 130, 58): (184, 165, 138)}  # and the amber of a bare back, wherever it is left


def plain_arcs(off: dict, names: dict) -> int:
    """Lead, 23:18: "gold must show only between gold_from and hit_off". The arc was gold in the base art (Run 15 drew it so), so it looked gold
    in the idle and in the OPEN recovery. Now the arc is plain bone-white on the body sheet and on the glow sheet (the game tints the glow layer
    gold for a parry tell, DesireVisual.set_tell). Run 16 drawings: the arc's own pixels. Run 15 drawings: the builder's two arc colours inside
    the box round the halo socket (the same box its glow rule uses). Drips and cracks elsewhere are untouched. Returns the pixels changed."""
    meta = json.loads((b.OUT / "desire.json").read_text())
    sheet = Image.open(b.OUT / "desire.png").convert("RGBA")
    glow = Image.open(b.OUT / "desire_glow.png").convert("RGBA")
    sp, gp = sheet.load(), glow.load()
    cw, ch = meta["cell"]
    known = {names[n]: {(cw - 1 - (x + off[n][0]), y + off[n][1]) for (x, y) in arc} for n, arc in ARCS.items() if n in names}
    changed = 0
    for i, n in enumerate(meta["frame_names"]):
        fr = meta["frames"][i]["frame"]
        hs = meta["sockets"][n]["halo"]
        pts = {(xx, yy) for yy in range(hs[1] - 8, hs[1] + 9) for xx in range(hs[0] - 14, hs[0] + 15)} | known.get(n, set())  # the box too: a crumb of the old ring left beside the arc goes plain with it
        for (xx, yy) in pts:
            if not (0 <= xx < cw and 0 <= yy < ch):
                continue
            x, y = fr["x"] + xx, fr["y"] + yy
            c = sp[x, y]
            if c[3] and c[:3] in ((255, 201, 52), (224, 138, 20), (255, 240, 138), (242, 169, 59)):
                sp[x, y] = (BONE if c[:3] == (224, 138, 20) else IVORY) + (255,)
                if gp[x, y][3]:
                    gp[x, y] = sp[x, y]  # the glow pixel is the body's pixel (tests/b3_desire_test.gd)
                changed += 1
    # Session 3 (Build 1 critic: yellow glow blobs on its fingertips in the idle, a dotted gold line by the halo in the coil, gold drips on the
    # Grasp's raised claws, a red move): gold means parry and nothing else, so NO gold is left in the base art. Every other bright gold pixel
    # (drips, cracks, eyes) goes to bone on the body sheet and comes off the glow sheet: only the arc is on the glow layer, so only the arc can
    # turn gold, and only while the game tints it for a parry tell.
    gone = 0
    for y in range(sheet.height):
        for x in range(sheet.width):
            c = sp[x, y]
            if c[3] and c[:3] in NO_GOLD:
                sp[x, y] = NO_GOLD[c[:3]] + (255,)
                gp[x, y] = (0, 0, 0, 0)
                gone += 1
            elif gp[x, y][3] and gp[x, y][:3] in NO_GOLD:
                gp[x, y] = (0, 0, 0, 0)
    # Last session, seen in the Hall (proofs/r16b/s5/room_after/grasp_room_2x.png): on the Grasp's reared drawings the drips along the wing edges
    # and the raised claw tips are the peach skin light (239,184,147), about 60 px a drawing, and under the Hall's light they read orange, like
    # the gold drips they replaced. On these drawings only (the body there is bone, no peach skin), peach goes to pale bone.
    reared = {"r16_tw_rear_6", "r16_tw_rear_7", "r16_pilwu2", "r16_tw_rearh_1", "r16_tw_rearh_2", "r16_tw_rearh_3", "r16_tw_gslam_1", "r16_tw_gslam_2"}
    for i, n in enumerate(meta["frame_names"]):
        if n not in reared:
            continue
        fr = meta["frames"][i]["frame"]
        for y in range(fr["y"], fr["y"] + ch):
            for x in range(fr["x"], fr["x"] + cw):
                if sp[x, y][3] and sp[x, y][:3] == (239, 184, 147):
                    sp[x, y] = (217, 203, 176, 255)
                    gone += 1
    print("other gold pixels made bone and taken off the glow layer:", gone)
    sheet.save(b.OUT / "desire.png")
    glow.save(b.OUT / "desire_glow.png")
    return changed


def src_path(name: str) -> Path:
    return RAW / f"{name}.png" if (RAW / f"{name}.png").exists() else b.RAW / f"{name}.png"


def auto_hint(name: str, pal: list) -> tuple[int, int]:
    """Session 2: where a key's halo ring is, found instead of typed in: the largest gold-only group that is ring-sized, not at its claws, and
    carries bright gold (a wing's tan edge does not). None found: a point over the front of its top (printed, so it gets looked at)."""
    im = b.clean(Image.open(src_path(name)), pal)
    px = im.load()
    bb = im.getbbox()
    best = None
    for c in b.components(im, RING):
        xs, ys = [q[0] for q in c], [q[1] for q in c]
        w, h = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
        bright = sum(1 for q in c if px[q][:3] in BRIGHT)
        if len(c) >= 12 and 9 <= w <= 26 and 3 <= h <= 20 and max(ys) < bb[3] - 12 and bright >= 2 and (best is None or len(c) > len(best)):
            best = c
    if best is None:
        top = [x for x in range(im.width) for y in range(bb[1], bb[1] + 6) if px[x, y][3]]
        guess = (int(sum(top) / len(top)), bb[1] + 2)
        print("  halo of", name, "not found: guessed", guess)
        return guess
    xs, ys = [q[0] for q in best], [q[1] for q in best]
    return ((min(xs) + max(xs)) // 2, (min(ys) + max(ys)) // 2)


def prepare(name: str, pal: list, hint: tuple[int, int], smear_by: tuple[int, float] | None = None, out: str = "") -> Image.Image:
    im = b.clean(Image.open(src_path(name)), pal)
    if name in ERASE_BOX:
        x0, y0, x1, y1 = ERASE_BOX[name]
        im.paste((0, 0, 0, 0), (x0, y0, x1 + 1, y1 + 1))
    drop_floor_line(im)
    drop_specks(im)
    if name.startswith(OPEN_FAMILY):
        open_family_fix(im)
    if smear_by:
        im = smear(im, *smear_by)  # before the halo, so the arc is never smeared
    arc = fix_halo(im, hint, (name.rsplit("_", 1)[0] if name.startswith("tw_") else name) in ARC_OVER_HEAD)
    ARCS[out or name] = arc
    drop_floaters(im, arc)
    READY.mkdir(parents=True, exist_ok=True)
    im.save(READY / f"{out or name}.png")
    return im


# ---------------------------------------------------------------- the lunge (The Snatch): keys, chains, clips
# key -> placement rule: "rest" (the rest key's own offset), "floor" (rest's x, lowest point on the floor line), "flight" (claw tips TIP_FRONT px in
# front, lowest point 4 px over the floor), "planted" (claw tips where the flight's were, lowest point on the floor)
KEYS: dict[str, str] = {"coil2": "floor", "coil1": "floor", "flightb2": "flight", "skid3": "planted", "skid2": "planted", "open0": "planted", "open2": "planted"}
# chain name -> (key A, key B, frames between them); in-between i is RAW/<chain>_<i>.png
CHAINS: dict[str, tuple[str, str, int]] = {
    "tw_sink": ("rest", "coil2", 8), "tw_coil": ("coil2", "coil1", 4), "tw_coilh": ("coil1", "coil1", 4),
    "tw_springb": ("coil1", "flightb2", 8), "tw_flyb": ("flightb2", "flightb2", 4),  # session 2: the FLIGHT redrawn with the coil's head size
    "tw_biteb": ("flightb2", "skid3", 4), "tw_skid": ("skid3", "skid2", 4), "tw_slump": ("skid2", "open0", 4),
    "tw_limp": ("open0", "open2", 4), "tw_openh": ("open2", "open2", 4), "tw_up": ("open2", "rest", 8),
    "tw_idle": ("rest", "rest", 17),  # the idle loop: 16 drawings from the rest key back to itself (frame 16 is the rest pose again)
}
# px added to a drawing's cell offset (whole pixels): the idle rises and sinks 3 px over its loop on top of what the drawings do themselves
BOB: dict[str, int] = {f"tw_idle_{i}": -int(round(1.5 * (1 - __import__("math").cos(2 * 3.14159265 * (i % 16) / 16)))) for i in range(1, 17)}
# clip -> [(source drawing, ticks)], with the contract's `starts` and the held range; sources are raw names (keys or <chain>_<i>), or a sheet drawing
CLIPS: dict[str, dict] = {}
SMEAR_OF: dict[str, tuple[str, int, float]] = {}  # new drawing name -> (source, px, share): a smeared copy of a source, as its own drawing


DERIVE: dict[str, tuple] = {}  # new drawing -> (source, function, arguments...): a hand edit of a prepared drawing (breathe, reach, close_hands)
MIRROR: dict[str, str] = {}   # new drawing -> source: the source mirrored about the anchor (the second half of a turn is the first half seen from the other side)
SLIT: dict[str, tuple[str, int]] = {}  # new drawing -> (source, half width px): only a band of the source round its middle, its edge columns dithered (the veil closing)
R15_OF: dict[str, str] = {}   # an R15 key used as a chain's end -> its drawing's name on the sheet


def key_offset(rule: str, im: Image.Image, rest_off: tuple[int, int]) -> tuple[int, int]:
    """rest = the rest key's own offset; floor = the rest key's x, lowest point on the floor; front:N[:lift] = its front-most pixel N px in front
    of the anchor, lowest point `lift` px over the floor (never taller than 56 px over the floor when lift > 0: he must be able to jump it);
    flight = front:74:4; planted = front:74."""
    bb = im.getbbox()
    rule = {"flight": f"front:{TIP_FRONT}:4", "planted": f"front:{TIP_FRONT}"}.get(rule, rule)
    if rule == "rest":
        return rest_off
    if rule == "floor":
        return (rest_off[0], max(FLOOR - bb[3], -bb[1]))  # a drawing taller than the cell above the floor sits on the cell's top
    if rule.startswith("front:"):
        parts = rule.split(":")
        lift = int(parts[2]) if len(parts) > 2 else 0
        if lift:
            lift = max(0, min(lift, 56 - (bb[3] - bb[1])))
        return (b.ANCHOR[0] - int(parts[1]) - bb[0], FLOOR - lift - bb[3])
    raise SystemExit("unknown placement rule " + rule)


def offsets(pal: list) -> tuple[dict[str, tuple[int, int]], dict[str, Image.Image]]:
    rest = b.clean(Image.open(b.RAW / "rest3.png"), pal)
    rest, _ = b.break_halo(rest)
    _cell, rest_off = b.place(rest)
    ims: dict[str, Image.Image] = {}
    off: dict[str, tuple[int, int]] = {"rest": rest_off}
    hint: dict[str, tuple[int, int]] = dict(HALO_AT)
    used = {s for c in CLIPS.values() for s, _t in c["seq"]} | {v[0] for v in SMEAR_OF.values()} | set(MIRROR.values()) | {v[0] for v in SLIT.values()} | {v[0] for v in DERIVE.values()}
    for key, rule in KEYS.items():
        if key not in hint:
            hint[key] = auto_hint(key, pal)
        if rule.startswith("r15:"):  # already on the sheet (Run 15 built it): only its offset and its halo are needed, to place the in-betweens that lead to it
            im = b.clean(Image.open(b.RAW / f"{key}.png"), pal)
            im, _cut = b.break_halo(im, b.HALO_HINT.get(key), key in b.FORCE_HOLLOW, key in b.HALO_LOW, b.HALO_SWEEP.get(key, 6))
            _c, off[key] = b.place(im)
            # pass 2: the key gets a Run 16 twin (the same body pixels in the same place, the halo redrawn as the same 8 x 3 arc as its in-betweens):
            # with Run 15's own drawing in the clip the arc changed size on every key (its arc follows each ring's size)
            ims[key] = prepare(key, pal, hint[key])
            continue
        ims[key] = prepare(key, pal, hint[key])
        off[key] = key_offset(rule, ims[key], rest_off)
    for chain, (ka, kb, n) in CHAINS.items():
        for i in range(1, n):
            name = f"{chain}_{i}"
            if name not in used or not src_path(name).exists():
                continue
            ha, hb = hint[ka], hint[kb]
            hint[name] = (int(round(ha[0] + (hb[0] - ha[0]) * i / n)), int(round(ha[1] + (hb[1] - ha[1]) * i / n)))
            ims[name] = prepare(name, pal, hint[name])
            a, c = off[ka], off[kb]
            oy = int(round(a[1] + (c[1] - a[1]) * i / n))
            oy = min(oy, FLOOR - ims[name].getbbox()[3]) + BOB.get(name, 0)  # never under the floor
            off[name] = (int(round(a[0] + (c[0] - a[0]) * i / n)), max(oy, -ims[name].getbbox()[1]))
    for name, (src, n, share) in SMEAR_OF.items():
        ims[name] = prepare(src, pal, hint[src], (n, share), name)
        off[name] = off[src]
    for name, spec in DERIVE.items():
        ims[name] = spec[1](ims[spec[0]], *spec[2:])
        ims[name].save(READY / f"{name}.png")
        ARCS[name] = set(ARCS.get(spec[0], set()))
        off[name] = off[spec[0]]
    for name, (src, half) in SLIT.items():
        im = ims[src].copy()
        px = im.load()
        bb = im.getbbox()
        xs = [x for y in range(bb[1], bb[3]) for x in range(bb[0], bb[2]) if px[x, y][3]]
        cx = int(sum(xs) / len(xs))
        import math
        for y in range(im.height):
            t = (y - bb[1]) / max(1, bb[3] - bb[1] - 1)
            hw = max(1, int(round(half * math.sin(math.pi * min(1.0, max(0.0, t))) ** 0.6))) if bb[1] <= y < bb[3] else 0  # pass 2: a lens, pointed top and bottom (pass 1 was a slab with square ends)
            for x in range(im.width):
                d = abs(x - cx)
                if px[x, y][3] and (d > hw or (d >= hw - 1 and hw > 2 and (x + y) % 2) or (half <= 2 and y % 3 == 0)):
                    px[x, y] = (0, 0, 0, 0)
        ims[name] = im
        im.save(READY / f"{name}.png")
        ARCS[name] = {q for q in ARCS.get(src, set()) if px[q][3]}
        off[name] = off[src]
    for name, src in MIRROR.items():
        ims[name] = ims[src].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        ims[name].save(READY / f"{name}.png")
        w = ims[src].width
        ARCS[name] = {(w - 1 - x, y) for (x, y) in ARCS.get(src, set())}
        off[name] = (2 * b.ANCHOR[0] + 1 - w - off[src][0], off[src][1])  # mirrored about the anchor, in the cell before the builder's own flip
    return off, ims


def lunge() -> None:
    CLIPS["lunge_windup"] = {"starts": [0, 5, 10, 18, 32, 38], "hold": [18, 32], "seq": [
        ("tw_sink_1", 3), ("tw_sink_2", 2),                                           # BRAKE
        ("tw_sink_3", 1), ("tw_sink_4", 2), ("tw_sink_6", 2),                        # SINK
        ("coil2", 3), ("tw_coil_1", 2), ("tw_coil_2", 2), ("tw_coil_3", 1),          # DRAW
        ("coil1", 3), ("coil_b1", 4), ("coil_b2", 4), ("coil_b3", 3),                 # COIL, held: it breathes (1 px chest rise, rag tips and hair), by hand
        ("tw_springb_1", 3), ("tw_springb_2", 3),                                     # TIP: the shoulders drop, hair on the floor, then the head comes up low
        ("tw_springb_3", 3), ("rel_c", 3)]}                                           # RELEASE: straight from the crouch, low along the floor (the upright drawing is cut)
    CLIPS["lunge_strike"] = {"starts": [0, 2, 8], "contact": [2, 8], "seq": [
        ("launch", 2),                                                                # LAUNCH smear
        ("flightb2", 1), ("tw_flyb_1", 1), ("fl_reach", 2), ("fl_close1", 1), ("fl_close2", 1),  # FLIGHT: the reach, then its hands close on him
        ("tw_biteb_1", 1), ("tw_biteb_2", 1)]}                                       # BITE
    CLIPS["lunge_recover"] = {"starts": [0, 6, 12, 30, 36, 41], "hold": [12, 30], "seq": [
        ("tw_biteb_3", 1), ("skid3", 2), ("tw_skid_2", 1), ("skid2", 2),            # SKID
        ("tw_slump_1", 1), ("tw_slump_3", 2), ("open0", 2), ("tw_limp_3", 1),                 # SLUMP (session 4: the one-tick drawing with a dark wing on its back is out)
        ("open2", 5), ("tw_openh_1", 4), ("tw_openh_2", 5), ("tw_openh_3", 4),      # OPEN, held: slow breathing
        ("tw_up_1", 2), ("tw_up_2", 2), ("tw_up_3", 2),                             # TUG
        ("tw_up_4", 2), ("tw_up_5", 2), ("tw_up_6", 1),                             # RISE
        ("tw_up_7", 3), ("tw_idle_16", 2)]}                                          # SETTLE: ends on the idle's first drawing
    CLIPS["lunge_feint_out"] = {"starts": [0, 4, 9], "seq": [
        ("tw_coil_2", 2), ("coil2", 2), ("tw_sink_6", 2), ("tw_sink_4", 3), ("tw_sink_2", 3), ("tw_sink_1", 2)]}
    SMEAR_OF["rel_c"] = ("tw_biteb_1", 3, 0.5)
    DERIVE["coil_b1"] = ("coil1", breathe, 1, 0)
    DERIVE["coil_b2"] = ("coil1", breathe, 1, 1)
    DERIVE["coil_b3"] = ("coil1", breathe, 0, 1)
    DERIVE["fl_reach"] = ("flightb2", reach)
    DERIVE["fl_close1"] = ("flightb2", close_hands, 1)
    DERIVE["fl_close2"] = ("flightb2", close_hands, 2)
    SMEAR_OF["launch"] = ("flightb2", 7, 1.0)


def last_gift() -> None:
    """The Last Snatch's wind-up (70 ticks): the Snatch's own drawings with the coil held 32 ticks, breathing. Its wings are not spread wider
    than the Snatch's yet (the contract asks for that)."""
    CLIPS["last_gift_windup"] = {"starts": [0, 8, 16, 26, 58, 64], "hold": [26, 58], "seq": [
        ("tw_sink_1", 4), ("tw_sink_2", 4),
        ("tw_sink_3", 3), ("tw_sink_4", 3), ("tw_sink_6", 2),
        ("coil2", 4), ("tw_coil_1", 2), ("tw_coil_2", 2), ("tw_coil_3", 2),
        ("coil1", 4), ("coil_b1", 4), ("coil_b2", 4), ("coil_b3", 4), ("coil1", 4), ("coil_b1", 4), ("coil_b2", 4), ("coil_b3", 4),
        ("tw_springb_1", 3), ("tw_springb_2", 3),
        ("tw_springb_3", 3), ("rel_c", 3)]}


def idle() -> None:
    """The idle: 16 drawings in 72 ticks (it was 8 x 9): breathing through its chest and back, the wings, hair and rags moving. It starts on the
    rest pose, so every clip that ends on the rest pose flows into it."""
    order = ["tw_idle_16"] + [f"tw_idle_{i}" for i in range(1, 16)]
    CLIPS["idle"] = {"loop": True, "seq": [(n, 5 if k % 2 == 0 else 4) for k, n in enumerate(order)]}


def rake() -> None:
    """The Rake and the Backhand. The cocked arm lies flat along the floor (lead: no other move starts with an arm raised behind it)."""
    KEYS.update({"rakewu2": "floor", "rakest2": "front:80", "rakeopen2": "floor", "rakest0": "front:80", "coil0": "floor"})
    CHAINS.update({"tw_rakein": ("rest", "rakewu2", 8), "tw_rakeh": ("rakewu2", "rakewu2", 4), "tw_rakesw": ("rakewu2", "rakest2", 4),
                   "tw_rakeover": ("rakest2", "rakeopen2", 8), "tw_rakeoh": ("rakeopen2", "rakeopen2", 4), "tw_rakeup": ("rakeopen2", "rest", 8),
                   "tw_rbsw": ("rakeopen2", "rakest0", 4), "tw_rbover": ("rakest0", "coil0", 4), "tw_rboh": ("coil0", "coil0", 4), "tw_rbup": ("coil0", "rest", 4)})
    # Session 3 (Build 2 critic: "the Snatch and the Rake start alike: make the Rake's cocked pose clearly side-on and tall at the shoulder"): a
    # new cocked key (rakewub2: propped tall on one straight arm, head high, the other arm trailing back flat along the floor) and its chains.
    KEYS.update({"rakewub2": "floor"})
    CHAINS.update({"tw_rakein2": ("rest", "rakewub2", 8), "tw_rakeh2": ("rakewub2", "rakewub2", 4), "tw_rakesw2": ("rakewub2", "rakest2", 4)})
    CLIPS["rake_windup"] = {"starts": [0, 5, 11, 26, 31], "hold": [11, 26], "seq": [
        ("tw_rakein2_1", 2), ("tw_rakein2_2", 1), ("tw_rakein2_3", 2),                               # TURN side-on, the near hand plants
        ("tw_rakein2_4", 2), ("tw_rakein2_6", 2), ("tw_rakein2_7", 2),                              # REACH BACK (in-between 5 is out: its arm curled into a pale loop)
        ("rakewub2", 4), ("tw_rakeh2_1", 4), ("tw_rakeh2_2", 4), ("tw_rakeh2_3", 3),                # COCKED, held: tall at the shoulder
        ("tw_rakesw3_1", 5),                                                                          # the shoulder dips
        ("rk_a", 3), ("rk_b", 2)]}                                                                    # the arm starts forward, 2 px smear
    # Session 4 (lead: "a hero who jumps the blow passes through its head"): the contact key is flat on the floor (rakeflat2: chest, chin and
    # head down, 29 px tall with its arm; the old one stood 48 px at the head), with a sweep into it and a get-up out of it.
    KEYS.update({"rakeflat2": "front:80"})
    CHAINS.update({"tw_rakesw3": ("rakewub2", "rakeflat2", 4), "tw_rakeover3": ("rakeflat2", "rakeopen2", 8)})
    CLIPS["rake_strike"] = {"starts": [0, 2, 6], "contact": [0, 6], "seq": [
        ("rk_smear", 2), ("rk_c1", 2), ("rk_c2", 2), ("rk_f1", 1), ("tw_rakeover3_2", 1)]}          # a pale claw smear along the floor on the sweep (3 drawings)
    DERIVE["rk_c1"] = ("rakeflat2", floor_smear, 44)
    DERIVE["rk_c2"] = ("rakeflat2", floor_smear, 26)
    DERIVE["rk_f1"] = ("tw_rakeover3_1", floor_smear, 12)
    CLIPS["rake_recover"] = {"starts": [0, 6, 12, 26, 31], "hold": [12, 26], "seq": [
        ("tw_rakeover3_3", 3), ("tw_rakeover3_4", 3),                                                 # over-swung, pushing up off the floor
        ("tw_rakeover3_5", 2), ("tw_rakeover3_6", 2), ("tw_rakeover3_7", 2),                        # it catches itself
        ("rakeopen2", 4), ("tw_rakeoh_1", 3), ("tw_rakeoh_2", 4), ("tw_rakeoh_3", 3),               # OPEN, held
        ("tw_rakeup_1", 2), ("tw_rakeup_2", 2), ("tw_rakeup_3", 1),                                 # unwinds
        ("tw_rakeup_4", 1), ("tw_rakeup_5", 1), ("tw_rakeup_6", 1), ("tw_rakeup_7", 1), ("tw_idle_16", 1)]}
    SMEAR_OF["rk_a"] = ("tw_rakesw2_2", 2, 1.0)
    SMEAR_OF["rk_b"] = ("tw_rakesw2_3", 2, 1.0)
    SMEAR_OF["rk_smear"] = ("rakeflat2", 6, 0.55)
    # Session 3 (Build 2 critic: "the Backhand cannot be read: the arm folds across its own chest inside the silhouette"): the wind-up now cocks
    # the arm OUTSIDE the body, high behind it (the drawings that were its recovery), and the recovery is the arm wrapped across itself, open.
    CLIPS["rake_back_windup"] = {"starts": [0, 6, 22], "hold": [6, 22], "seq": [                    # 28 ticks (lane A's retime)
        ("tw_rakeover3_5", 2), ("tw_rbover_2", 2), ("tw_rbover_3", 2),                              # from the Rake's follow-through the arm swings up and back
        ("coil0", 4), ("tw_rboh_1", 4), ("tw_rboh_2", 4), ("tw_rboh_3", 4),                         # COCKED, held: the arm high behind it
        ("tw_rbover_3", 3), ("rb_a", 3)]}                                                             # the elbow drops, it starts forward
    # Last session (lead: "its head stands 71 px while the blow is low"): the Backhand's contact is rakeflat0, another drawing of the flat sweep
    # (39 px tall at its folded wing, its head on the floor), and it gets up through the Rake's own get-up drawings.
    KEYS.update({"rakeflat0": "front:80"})
    HALO_AT["rakeflat0"] = (45, 39)
    CLIPS["rake_back_strike"] = {"starts": [0, 2, 6], "contact": [0, 6], "seq": [
        ("rb_smear", 2), ("rb_c1", 2), ("rb_c2", 2), ("tw_rakeover3_1", 1), ("tw_rakeover3_2", 1)]}  # the claw smear on the floor, then it starts up
    CLIPS["rake_back_recover"] = {"starts": [0, 6, 22, 27], "hold": [6, 22], "seq": [
        ("tw_rakeover3_4", 3), ("tw_rakeover3_6", 3),                                                 # over-swung, pushing up, the arm wrapping across itself
        ("tw_rakeoh_1", 4), ("tw_rakeoh_2", 4), ("tw_rakeoh_3", 4), ("rakeopen2", 4),               # OPEN, held
        ("tw_rakeup_2", 2), ("tw_rakeup_4", 3),                                                       # unwinds
        ("tw_rakeup_6", 3), ("tw_idle_16", 2)]}
    DERIVE["rb_c1"] = ("rakeflat0", floor_smear, 44)
    DERIVE["rb_c2"] = ("rakeflat0", floor_smear, 26)
    SMEAR_OF["rb_a"] = ("tw_rbover_2", 2, 1.0)
    SMEAR_OF["rb_smear"] = ("rakeflat0", 6, 0.55)


def small_clips() -> None:
    """The turn, the veil, the hit reaction, the parried reel, the stagger and the stage break, on Run 15's keys where it had one."""
    KEYS.update({"front0": "floor", "reel2": "r15:reel", "stag0": "r15:stagger", "vout2_0": "r15:veil_out", "vin1": "r15:veil_in", "scream2": "floor"})
    CHAINS.update({"tw_turn": ("rest", "front0", 4), "tw_reel": ("rest", "reel2", 4), "tw_drop": ("reel2", "stag0", 4), "tw_stagh": ("stag0", "stag0", 8),
                   "tw_vout": ("rest", "vout2_0", 4), "tw_vin": ("vin1", "rest", 4),
                   "tw_scrin": ("rest", "scream2", 4), "tw_scrh": ("scream2", "scream2", 4), "tw_scrout": ("scream2", "rest", 4)})
    # the turn: side, three quarters, front, then the same drawings mirrored about the anchor. The game flips it when the clip ends (it ends on
    # the mirror of the first in-between, one step from the flipped idle), never before.
    for k in (1, 2, 3):
        MIRROR[f"turn_m{k}"] = f"tw_turn_{k}"
    CLIPS["turn"] = {"starts": [0, 3, 6], "seq": [("tw_turn_1", 1), ("tw_turn_2", 1), ("tw_turn_3", 1), ("front0", 3), ("turn_m3", 2), ("turn_m2", 1), ("turn_m1", 1)]}
    SLIT["veil_thin_a"] = ("tw_vout_3", 12)
    SLIT["veil_thin_b"] = ("tw_vout_3", 6)
    SLIT["veil_gone"] = ("tw_vout_3", 2)
    SLIT["veil_open_a"] = ("tw_vin_1", 2)
    SLIT["veil_open_b"] = ("tw_vin_1", 7)
    CLIPS["veil_out"] = {"starts": [0, 3, 6, 10, 13], "seq": [
        ("tw_vout_1", 3), ("tw_vout_2", 3), ("tw_vout_3", 2), ("vout2_0", 2), ("veil_thin_a", 2), ("veil_thin_b", 1), ("veil_gone", 3)]}
    CLIPS["veil_in"] = {"starts": [0, 4, 8, 11], "seq": [
        ("veil_open_a", 2), ("veil_open_b", 2), ("vin1", 2), ("tw_vin_1", 2), ("tw_vin_2", 3), ("tw_vin_3", 3)]}
    # pass 2: the first two in-betweens of the reel are a 2 px lean, too small for a hit reaction; the snap is the third (head and shoulders thrown back)
    CLIPS["hurt"] = {"starts": [0, 2, 5], "seq": [("tw_reel_2", 2), ("tw_reel_3", 3), ("tw_reel_2", 3), ("tw_reel_1", 2)]}
    CLIPS["parried_reel"] = {"starts": [0, 3, 8], "seq": [("tw_reel_1", 1), ("tw_reel_2", 1), ("tw_reel_3", 1), ("reel2", 5), ("tw_drop_1", 2), ("tw_drop_2", 2)]}
    loop = ["stag0"] + [f"tw_stagh_{i}" for i in range(1, 8)]
    CLIPS["stagger_open"] = {"loop": True, "seq": [(n, t) for _r in range(2) for n, t in zip(loop, [6, 6, 5, 6, 6, 5, 6, 5])]}
    CLIPS["stage_break"] = {"starts": [0, 8, 28], "hold": [8, 28], "seq": [
        ("tw_scrin_1", 2), ("tw_scrin_2", 3), ("tw_scrin_3", 3),
        ("scream2", 5), ("tw_scrh_1", 5), ("tw_scrh_2", 5), ("tw_scrh_3", 5),
        ("tw_scrout_1", 4), ("tw_scrout_2", 4), ("tw_scrout_3", 4)]}


def stalk_hop() -> None:
    """The two shared clips of the contract the Chamber shows most: `stalk` (it glides to its start spot: leaned into the move, one claw leading;
    lane A plays it in place of `drift` as soon as it exists) and `evade_hop` (its answer to a hit: drawn in place, the game moves it back)."""
    KEYS.update({"stalk3": "floor"})
    CHAINS.update({"tw_stalk": ("stalk3", "stalk3", 9), "tw_hop": ("rest", "rest", 8)})
    CLIPS["stalk"] = {"loop": True, "seq": [(f"tw_stalk_{i}", 6) for i in (8, 1, 2, 3, 4, 5, 6, 7)]}
    CLIPS["evade_hop"] = {"seq": [("tw_hop_2", 2), ("tw_hop_3", 2), ("tw_hop_4", 3), ("tw_hop_5", 3), ("tw_hop_6", 2), ("tw_hop_7", 2)]}


def grasp_volley() -> None:
    """The Grasp and the Volley on Run 15's keys (the pillar and fan drawings), with new in-betweens round them."""
    KEYS.update({"graspdn0": "floor"})
    CHAINS.update({"tw_gslam": ("pilwu2", "graspdn0", 4), "tw_gheave": ("graspdn0", "graspdn0", 8), "tw_gfree": ("graspdn0", "rest", 8)})
    KEYS.update({"pilwu2": "r15:pil_wu", "pilrel1": "r15:pil_rel", "fanwu2": "r15:fan_wu", "fanrel3": "r15:fan_rel", "fanrec2": "r15:fan_rec"})
    CHAINS.update({"tw_rear": ("rest", "pilwu2", 8), "tw_rearh": ("pilwu2", "pilwu2", 4), "tw_stuckh": ("pilrel1", "pilrel1", 8), "tw_unstick": ("pilrel1", "rest", 8),
                   "tw_wingup": ("rest", "fanwu2", 8), "tw_wingh": ("fanwu2", "fanwu2", 4), "tw_wingdrop": ("fanrel3", "fanrec2", 4),
                   "tw_beat": ("fanwu2", "fanrel3", 4), "tw_slam": ("pilwu2", "pilrel1", 4),  # Run 15's own in-betweens (its raw), prepared here so their arcs match
                   "tw_wingoh": ("fanrec2", "fanrec2", 4), "tw_wingfold": ("fanrec2", "rest", 4)})
    CLIPS["grasp_windup"] = {"starts": [0, 6, 14, 34, 40], "hold": [14, 34], "seq": [
        ("tw_rear_1", 2), ("tw_rear_2", 2), ("tw_rear_3", 2),                                        # it straightens
        ("tw_rear_4", 2), ("tw_rear_5", 2), ("tw_rear_6", 2), ("tw_rear_7", 2),                     # arms rise, wings open
        ("pilwu2", 5), ("tw_rearh_1", 5), ("tw_rearh_2", 5), ("tw_rearh_3", 5),                     # REARED, held
        ("tw_rearh_1", 3), ("tw_rearh_3", 3),                                                         # a jolt upward
        ("tw_gslam_1", 2), ("tw_gslam_2", 2)]}                                                        # the arms start down
    # pass 2: the strike and the recovery are a new key (both arms in the floor to the wrists, kneeling, folded over them) and its own chains. Pass 1
    # used Run 15's pillar release: a hover with its hands hanging to the floor, and seven heaving drawings that barely differed.
    CLIPS["grasp_strike"] = {"starts": [0, 2], "seq": [("tw_gslam_3", 2), ("graspdn0", 4)]}
    CLIPS["grasp_recover"] = {"starts": [0, 8, 42, 48, 53], "hold": [8, 42], "seq": [
        ("tw_gheave_1", 4), ("tw_gheave_2", 4),                                                       # hunched over its buried arms
        ("tw_gheave_3", 6), ("tw_gheave_4", 6), ("tw_gheave_5", 6), ("tw_gheave_6", 6), ("tw_gheave_7", 5), ("graspdn0", 5),  # OPEN, held: pulling
        ("tw_gfree_1", 3), ("tw_gfree_2", 3),                                                         # one arm out
        ("tw_gfree_3", 2), ("tw_gfree_4", 3),                                                         # both out, lifting
        ("tw_gfree_5", 2), ("tw_gfree_6", 1), ("tw_gfree_7", 2)]}
    CLIPS["volley_windup"] = {"starts": [0, 6, 12, 30, 36], "hold": [12, 30], "seq": [
        ("tw_wingup_1", 2), ("tw_wingup_2", 2), ("tw_wingup_3", 2),
        ("tw_wingup_4", 2), ("tw_wingup_5", 2), ("tw_wingup_6", 1), ("tw_wingup_7", 1),
        ("fanwu2", 5), ("tw_wingh_1", 4), ("tw_wingh_2", 5), ("tw_wingh_3", 4),                     # DRAWN, held
        ("tw_wingh_1", 3), ("tw_wingh_2", 3),                                                         # the wing tips quiver
        ("tw_wingh_3", 3), ("tw_wingh_1", 3),                                                         # lane A's retime (40 -> 46 ticks, the key ticks unmoved): 6 more ticks on the HOLD drawings, a new one on tick 36
        ("tw_beat_1", 4)]}                                                                              # the first wing starts forward, 4 ticks before feather 1 leaves (tick 46)
    CLIPS["volley_strike"] = {"starts": [0, 3, 6, 9, 12, 16], "seq": [                                 # session 3: lane A's retime (feathers on strike ticks 0, 6, 12)
        ("tw_beat_2", 1), ("tw_beat_3", 1), ("fanrel3", 1),                                           # a wing snaps forward (feather 1)
        ("tw_beat_3", 1), ("tw_beat_2", 1), ("tw_beat_1", 1),                                         # it comes back
        ("tw_beat_2", 1), ("tw_beat_3", 1), ("fanrel3", 1),                                           # the other snaps (feather 2)
        ("tw_beat_3", 1), ("tw_beat_2", 1), ("tw_beat_1", 1),
        ("tw_beat_2", 1), ("tw_beat_3", 1), ("fanrel3", 2),                                           # both snap (feather 3)
        ("tw_wingdrop_1", 4), ("tw_wingdrop_2", 4)]}                                                  # wings low and open, to the end of the clip
    CLIPS["volley_recover"] = {"starts": [0, 6, 24, 29], "hold": [6, 24], "seq": [
        ("tw_wingdrop_2", 3), ("tw_wingdrop_3", 3),                                                   # wings hanging forward
        ("fanrec2", 5), ("tw_wingoh_1", 4), ("tw_wingoh_2", 5), ("tw_wingoh_3", 4),                 # OPEN, held
        ("tw_wingfold_1", 3), ("tw_wingfold_2", 2),                                                   # folding
        ("tw_wingfold_3", 3), ("tw_idle_16", 2)]}


def feast_and_c2() -> None:
    """The Feast (wind-up in the air, the swoop, the coil between passes, the crash) and the C2 cutscene poses (blown through the wall, the
    tumble, the crash on the deck, down, the rise). Its hands are empty in every one."""
    KEYS.update({"spread1": "floor", "aircoil1": "floor", "downed0": "planted", "blown2": "floor", "blown3": "floor", "blown1": "floor"})
    CHAINS.update({"tw_lift": ("rest", "spread1", 8), "tw_spreadh": ("spread1", "spread1", 4), "tw_tuck": ("spread1", "aircoil1", 4),
                   "tw_aircoilh": ("aircoil1", "aircoil1", 4), "tw_dive": ("aircoil1", "flightb2", 4), "tw_crash": ("flightb2", "downed0", 4),
                   "tw_downh": ("downed0", "downed0", 8), "tw_getup": ("downed0", "rest", 8),
                   "tw_blownh": ("blown2", "blown2", 4), "tw_tum1": ("blown2", "blown3", 4), "tw_tum2": ("blown3", "blown1", 4), "tw_skidc": ("blown1", "downed0", 4)})
    CLIPS["feast_windup"] = {"starts": [0, 8, 18, 40, 48, 54], "hold": [18, 40], "seq": [
        ("tw_lift_1", 3), ("tw_lift_2", 3), ("tw_lift_3", 2),                                        # it lifts off
        ("tw_lift_4", 3), ("tw_lift_5", 3), ("tw_lift_6", 2), ("tw_lift_7", 2),                     # wings unfold
        ("spread1", 6), ("tw_spreadh_1", 5), ("tw_spreadh_2", 6), ("tw_spreadh_3", 5),              # SPREAD, held
        ("tw_tuck_1", 3), ("tw_tuck_2", 3), ("tw_tuck_3", 2),                                       # it tucks
        ("aircoil1", 3), ("tw_aircoilh_1", 3),                                                        # COILED in the air
        ("tw_dive_1", 2), ("tw_dive_2", 2), ("tw_dive_3", 2)]}                                      # release
    CLIPS["swoop_strike"] = {"starts": [0, 2, 15], "contact": [2, 15], "seq": [
        ("launch", 2), ("flightb2", 3), ("tw_flyb_1", 3), ("tw_flyb_2", 2), ("tw_flyb_3", 3), ("tw_flyb_1", 2),  # FLIGHT, held
        ("tw_dive_3", 1), ("tw_dive_2", 2)]}                                                          # it flares to brake
    CLIPS["swoop_coil"] = {"starts": [0, 6, 28, 31], "hold": [6, 28], "seq": [                      # session 3: 26 -> 34 ticks (lane A's retime), all on the hold
        ("tw_dive_1", 3), ("tw_aircoilh_2", 3),                                                       # brakes
        ("aircoil1", 6), ("tw_aircoilh_1", 5), ("tw_aircoilh_2", 6), ("tw_aircoilh_3", 5),          # COILED, held
        ("tw_dive_1", 3), ("tw_dive_2", 1), ("tw_dive_3", 2)]}                                      # release
    # Build 2 critic: "the Feast's coil must point down the line it will fly": two variants beside the contract's clip (lane A picks by the pass's
    # height). _low = the coil that points down at the floor (the same drawings as swoop_coil); _high = held level, stretched toward him at its
    # own height (the last in-between before the flight, breathing by hand), for the pass at head height.
    CLIPS["swoop_coil_low"] = dict(CLIPS["swoop_coil"])
    CLIPS["swoop_coil_high"] = {"starts": [0, 6, 28, 31], "hold": [6, 28], "seq": [
        ("tw_dive_1", 3), ("tw_dive_2", 3),
        ("tw_dive_3", 6), ("dive_lv1", 5), ("dive_lv2", 6), ("dive_lv3", 5),
        ("tw_dive_3", 3), ("rel_c", 3)]}
    DERIVE["dive_lv1"] = ("tw_dive_3", breathe, 1, 0)
    DERIVE["dive_lv2"] = ("tw_dive_3", breathe, 1, 1)
    DERIVE["dive_lv3"] = ("tw_dive_3", breathe, 0, 1)
    downh = ["downed0"] + [f"tw_downh_{i}" for i in range(1, 8)]
    CLIPS["feast_crash"] = {"starts": [0, 6, 14, 52, 60, 66], "hold": [14, 52], "seq": [
        ("tw_crash_1", 3), ("tw_crash_2", 3),                                                         # it hits the floor on its chest
        ("tw_crash_3", 4), ("tw_downh_7", 4)]                                                         # slides
        + list(zip(downh, [5, 5, 5, 5, 5, 5, 4, 4]))                                                  # OPEN, held: flat out face down
        + [("tw_getup_1", 4), ("tw_getup_2", 4),                                                      # pushes up
           ("tw_getup_3", 3), ("tw_getup_4", 3),                                                      # kneeling
           ("tw_getup_5", 2), ("tw_getup_6", 1), ("tw_getup_7", 1)]}
    CLIPS["blown_back"] = {"loop": True, "seq": [("blown2", 3), ("tw_blownh_1", 3), ("tw_blownh_2", 3), ("tw_blownh_3", 3)]}
    CLIPS["tumble_out"] = {"seq": [("tw_tum1_1", 3), ("tw_tum1_2", 3), ("tw_tum1_3", 3), ("blown3", 3), ("tw_tum2_1", 3), ("tw_tum2_2", 3), ("tw_tum2_3", 3), ("blown1", 3)]}
    CLIPS["crash_skid"] = {"seq": [("tw_skidc_1", 3), ("tw_skidc_2", 3), ("tw_skidc_3", 3)]}
    CLIPS["downed"] = {"loop": True, "seq": list(zip(downh, [5] * 8))}
    CLIPS["rise_hunger"] = {"seq": [(f"tw_getup_{i}", 6) for i in range(1, 8)] + [("tw_idle_16", 6)]}


def c3_poses() -> None:
    """Three of C3's four poses (FINALE_WORLD.md 4.1): spent_edge (kneeling, spent: the stagger's breathing loop), drag_pull (it throws its arms
    out, closes its hands on his line and hauls back), fall_back (on its back in the air, arms open, hands EMPTY). hand_close_line is not drawn yet."""
    KEYS.update({"fallback2": "floor", "dragpull2": "floor"})
    CHAINS.update({"tw_fallh": ("fallback2", "fallback2", 4), "tw_dragin": ("stag0", "dragpull2", 4), "tw_dragh": ("dragpull2", "dragpull2", 4)})
    loop = ["stag0"] + [f"tw_stagh_{i}" for i in range(1, 8)]
    CLIPS["spent_edge"] = {"loop": True, "seq": list(zip(loop, [6, 6, 5, 6, 6, 5, 6, 5]))}
    CLIPS["drag_pull"] = {"seq": [("tw_dragin_1", 3), ("tw_dragin_2", 3), ("tw_dragin_3", 3), ("dragpull2", 4), ("tw_dragh_1", 4), ("tw_dragh_2", 4), ("tw_dragh_3", 4)]}
    # hand_close_line (C3 step 2, held at an instant 2x on the hand): the arms go out and the fingers close on his line, 4 drawings x 6 ticks
    CLIPS["hand_close_line"] = {"seq": [("tw_dragin_2", 6), ("tw_dragin_3", 6), ("dragpull2", 6), ("tw_dragh_1", 6)]}
    CLIPS["fall_back"] = {"loop": True, "seq": [("fallback2", 4), ("tw_fallh_1", 4), ("tw_fallh_2", 4), ("tw_fallh_3", 4)]}


def cloister() -> None:
    """The Cloister's moves (session 3): one generated key each where look C had none (scythe: one wing drawn back like a blade; rain: both wings
    joined overhead; clutch: arms flung wide), chains between keys, and the keys and chains the Chamber already has (the air coil, Run 15's dive
    hang, the stuck key of the Grasp, the fan release and recover, the hunched `gather`, the full span, the stagger)."""
    KEYS.update({"scycut2": "front:72"})
    CHAINS.update({"tw_scycut2": ("scythe2", "scycut2", 4), "tw_scyout": ("scycut2", "fanrec2", 4)})
    DERIVE["scy_blade"] = ("scycut2", wing_blade)
    DERIVE["scy_blade_b"] = ("scy_blade", breathe, 0, 1)
    DERIVE["scy_cut1"] = ("scy_blade", wing_smear, 40)    # last session: the cut's pale wing smear, 3 drawings by hand
    DERIVE["scy_cut2"] = ("scy_blade_b", wing_smear, 30)
    DERIVE["scy_cut3"] = ("tw_scyout_1", wing_smear, 18)
    KEYS.update({"dhangb2": "r15:dive_hang", "scythe2": "floor", "rain2": "floor", "front1": "floor", "gather1": "r15:gather"})  # pass 2: the Clutch's key is front1 (wings spread wide and angular: "a wide cross"); front2's two wings drew a round arch round it (nothing round)
    CHAINS.update({"tw_stoopin": ("rest", "aircoil1", 8), "tw_stoopdive": ("aircoil1", "dhangb2", 4), "tw_stoophit": ("dhangb2", "graspdn0", 4),
                   "tw_scyin": ("rest", "scythe2", 8), "tw_scyh": ("scythe2", "scythe2", 4), "tw_scycut": ("scythe2", "fanrel3", 4),
                   "tw_rainin": ("rest", "rain2", 8), "tw_rainh": ("rain2", "rain2", 4), "tw_rainbeat": ("rain2", "fanrec2", 4),
                   "tw_clin2": ("rest", "front1", 4), "tw_clh2": ("front1", "front1", 4), "tw_clgo2": ("front1", "flightb2", 4),
                   "tw_clmiss": ("flightb2", "gather1", 4), "tw_gathh": ("gather1", "gather1", 4), "tw_gathout": ("gather1", "rest", 4),
                   "tw_shedburst": ("gather1", "spread1", 4), "tw_shedsag": ("spread1", "fanrec2", 4),
                   "tw_tempbeat": ("spread1", "fanrel3", 4), "tw_tempfail": ("spread1", "stag0", 4), "tw_spentup": ("stag0", "rest", 4)})
    stuck = [("tw_gheave_2", 6), ("tw_gheave_3", 6), ("tw_gheave_4", 6), ("tw_gheave_5", 6), ("tw_gheave_6", 5), ("tw_gheave_7", 5)]
    free = [("tw_gfree_1", 3), ("tw_gfree_2", 3), ("tw_gfree_3", 2), ("tw_gfree_4", 3), ("tw_gfree_5", 2), ("tw_gfree_6", 1), ("tw_gfree_7", 2)]
    fold = [("tw_wingfold_1", 3), ("tw_wingfold_2", 2), ("tw_wingfold_3", 3), ("tw_idle_16", 2)]
    # The Stoop
    CLIPS["stoop_windup"] = {"starts": [0, 4, 9, 14, 30, 40], "hold": [14, 30], "seq": [
        ("tw_stoopin_1", 2), ("tw_stoopin_2", 2),                                                     # wings snap shut
        ("tw_stoopin_3", 2), ("tw_stoopin_4", 2), ("tw_stoopin_5", 1),                              # it shoots up
        ("tw_stoopin_6", 1), ("tw_stoopdive_1", 1), ("tw_stoopdive_2", 2), ("tw_stoopdive_3", 1),    # slows at the top and tips over, head down
        ("dhangb2", 4), ("dh_h1", 4), ("dh_h2", 4), ("dh_h3", 4),                                   # HANG, held: head down, folded to a spearhead (session 4: was the air coil)
        ("dh_h1", 5), ("dh_h2", 5),                                                                   # a shiver through the folded wings
        ("dh_h3", 3), ("dh_rel", 3)]}                                                                 # release
    for k in (1, 2, 3):
        DERIVE[f"dh_h{k}"] = ("dhangb2", r15_hold, k)
    DERIVE["dh_rel"] = ("dhangb2", breathe, 0, 1)
    CLIPS["stoop_strike"] = {"starts": [0, 2, 8], "contact": [2, 8], "seq": [
        ("dhangb2", 2), ("tw_stoophit_1", 3), ("tw_stoophit_2", 3), ("tw_stoophit_3", 2)]}        # the dive, then its claws in the deck
    CLIPS["stoop_recover"] = {"starts": [0, 6, 40, 46, 51], "hold": [6, 40], "seq": [("graspdn0", 3), ("tw_gheave_1", 3)] + stuck + free}
    # The Scythe and the Return Cut
    CLIPS["scythe_windup"] = {"starts": [0, 6, 12, 30, 36], "hold": [12, 30], "seq": [
        ("tw_scyin_1", 2), ("tw_scyin_2", 2), ("tw_scyin_3", 2),                                    # turns side-on
        ("tw_scyin_4", 2), ("tw_scyin_5", 2), ("tw_scyin_6", 1), ("tw_scyin_7", 1),                 # the near wing opens and swings back
        ("scythe2", 5), ("tw_scyh_1", 4), ("tw_scyh_2", 5), ("tw_scyh_3", 4),                       # DRAWN, held
        ("tw_scyh_1", 3), ("tw_scyh_2", 3),                                                           # the wing edge dips
        ("tw_scycut2_1", 4)]}                                                                         # it starts forward
    CLIPS["scythe_strike"] = {"starts": [0, 2, 11], "contact": [2, 11], "seq": [
        ("tw_scycut2_2", 2), ("tw_scycut2_3", 2), ("scy_cut1", 4), ("scy_cut2", 3), ("scy_cut3", 3)]}  # CUT: one wing flat out in front as the blade
    CLIPS["scythe_recover"] = {"starts": [0, 6, 30, 35], "hold": [6, 30], "seq": [
        ("tw_scyout_2", 3), ("tw_scyout_3", 3),
        ("fanrec2", 6), ("tw_wingoh_1", 6), ("tw_wingoh_2", 6), ("tw_wingoh_3", 6)] + fold}
    CLIPS["scythe_back_windup"] = {"starts": [0, 8, 19], "hold": [8, 19], "seq": [
        ("tw_wingdrop_2", 3), ("tw_scyin_5", 3), ("tw_scyin_7", 2),                                 # the bank becomes a turn
        ("scythe2", 3), ("tw_scyh_1", 3), ("tw_scyh_2", 3), ("tw_scyh_3", 2),                       # DRAWN the other way, held
        ("tw_scycut2_1", 5)]}
    # The Shedding Rain
    CLIPS["rain_windup"] = {"starts": [0, 6, 12, 30, 36], "hold": [12, 30], "seq": [
        ("tw_rainin_1", 2), ("tw_rainin_2", 2), ("tw_rainin_3", 2),
        ("tw_rainin_4", 2), ("tw_rainin_5", 2), ("tw_rainin_6", 1), ("tw_rainin_7", 1),
        ("rain2", 5), ("tw_rainh_1", 4), ("tw_rainh_2", 5), ("tw_rainh_3", 4),                      # JOINED, held
        ("tw_rainh_1", 3), ("tw_rainh_2", 3),                                                         # the wings part a little
        ("tw_rainbeat_1", 4)]}
    CLIPS["rain_strike"] = {"starts": [0, 3, 5, 7], "seq": [("tw_rainbeat_2", 3), ("tw_rainbeat_3", 2), ("tw_rainbeat_2", 2), ("tw_rainbeat_1", 1)] * 5}  # an 8-tick beat, five times
    CLIPS["rain_recover"] = {"starts": [0, 6, 26, 31], "hold": [6, 26], "seq": [
        ("tw_rainbeat_3", 3), ("fanrec2", 3),
        ("tw_wingoh_1", 5), ("tw_wingoh_2", 5), ("tw_wingoh_3", 5), ("fanrec2", 5)] + fold}
    # The Clutch
    CLIPS["clutch_windup"] = {"starts": [0, 6, 14, 34, 40], "hold": [14, 34], "seq": [
        ("tw_clin2_1", 3), ("tw_clin2_2", 3),                                                           # it sinks low
        ("tw_clin2_3", 4), ("front1", 4),                                                              # the arms open
        ("tw_clh2_1", 5), ("tw_clh2_2", 5), ("tw_clh2_3", 5), ("front1", 5),                           # OPEN ARMS, held
        ("tw_clh2_1", 3), ("tw_clh2_2", 3),                                                             # the claws flex
        ("tw_clgo2_1", 4)]}                                                                            # it leans in
    CLIPS["clutch_strike"] = {"starts": [0, 2, 9], "contact": [2, 9], "seq": [
        ("tw_clgo2_2", 2), ("tw_clgo2_3", 3), ("flightb2", 2), ("fl_reach", 2), ("fl_close1", 1), ("fl_close2", 2)]}  # the arms close like tongs, then clap shut
    CLIPS["clutch_recover"] = {"starts": [0, 6, 34, 40, 45], "hold": [6, 34], "seq": [
        ("tw_clmiss_1", 3), ("tw_clmiss_2", 3),                                                       # arms wrapped round nothing
        ("tw_clmiss_3", 4), ("gather1", 6), ("tw_gathh_1", 6), ("tw_gathh_2", 6), ("tw_gathh_3", 6),  # OPEN, held: hugging itself
        ("tw_gathout_1", 3), ("tw_gathout_2", 3), ("tw_gathout_3", 5), ("tw_idle_16", 5)]}
    CLIPS["clutch_hold"] = {"seq": [("fl_close2", 5), ("tw_clmiss_1", 5), ("fl_close2", 5), ("fl_reach", 5)]}  # it has him (the game draws him at its `palm`), lifts, throws
    # The Shed
    CLIPS["shed_windup"] = {"starts": [0, 6, 12, 30, 36], "hold": [12, 30], "seq": [
        ("tw_gathout_3", 3), ("tw_gathout_2", 3), ("tw_gathout_1", 3), ("gather1", 3),              # it pulls in, wings wrap
        ("tw_gathh_1", 5), ("tw_gathh_2", 4), ("tw_gathh_3", 5), ("gather1", 4),                    # BALLED, held (hunched and hooded: angular, never round)
        ("tw_gathh_1", 3), ("tw_gathh_2", 3),
        ("tw_shedburst_1", 4)]}
    CLIPS["shed_strike"] = {"starts": [0, 3], "seq": [("tw_shedburst_2", 3), ("tw_shedburst_3", 2), ("spread1", 3)]}
    CLIPS["shed_recover"] = {"starts": [0, 6, 34, 39], "hold": [6, 34], "seq": [
        ("tw_shedsag_1", 3), ("tw_shedsag_2", 3),
        ("tw_shedsag_3", 4), ("fanrec2", 6), ("tw_wingoh_1", 6), ("tw_wingoh_2", 6), ("tw_wingoh_3", 6)] + fold}
    # The Tempest
    CLIPS["tempest_windup"] = {"starts": [0, 10, 20, 48, 54], "hold": [20, 48], "seq": [
        ("tw_lift_1", 4), ("tw_lift_2", 3), ("tw_lift_3", 3),
        ("tw_lift_4", 3), ("tw_lift_5", 3), ("tw_lift_6", 2), ("tw_lift_7", 2),
        ("spread1", 5), ("tw_spreadh_1", 5), ("tw_spreadh_2", 5), ("tw_spreadh_3", 4), ("spread1", 5), ("tw_spreadh_1", 4),  # FULL SPAN, held
        ("tw_spreadh_2", 3), ("tw_spreadh_3", 3),
        ("tw_tempbeat_1", 6)]}
    beat = [("spread1", 5), ("tw_spreadh_1", 5), ("tw_spreadh_2", 5), ("tw_spreadh_3", 5),          # draw back (20)
            ("tw_tempbeat_1", 2), ("tw_tempbeat_2", 2), ("tw_tempbeat_3", 2),                       # beat (6)
            ("fanrel3", 5), ("tw_tempbeat_3", 5),                                                     # follow through (10)
            ("tw_tempbeat_2", 4), ("tw_tempbeat_1", 4)]                                               # lift (8)
    CLIPS["tempest_strike"] = {"seq": beat * 4}
    spent = [("tw_stagh_1", 6), ("tw_stagh_2", 6), ("tw_stagh_3", 5), ("tw_stagh_4", 6), ("tw_stagh_5", 6), ("tw_stagh_6", 5), ("tw_stagh_7", 5), ("stag0", 5)]
    CLIPS["tempest_recover"] = {"starts": [0, 10, 20, 64, 72], "hold": [20, 64], "seq": [
        ("tw_tempfail_1", 5), ("tw_tempfail_2", 5), ("tw_tempfail_3", 5), ("stag0", 5)] + spent + [
        ("tw_spentup_1", 4), ("tw_spentup_2", 4), ("tw_spentup_3", 4), ("tw_idle_16", 4)]}


def fall() -> None:
    """Session 4: the Fall's own moves, by hand from Run 15's drawings (no generation): each Run 15 key gets a Run 16 twin (the same arc as
    its in-betweens), Run 15's own in-betweens are used where it had them, the holds live through Run 15's hold edit, and the rest is the
    drawings the Chamber and the Cloister already have. In every one its hands are empty or reaching (GG's addendum): the gold drips on its
    claws went with the gold.
      hurl   = the reach family: it rears with one arm drawn back toward the cliff and the other out at him (BECKON), drags, throws both arms forward
      shards = the hunched curl, an arm whipping out seven ticks at a time, then spread and slack
      lance  = one arm straight up, held, snapped down
      grab   = the opening's catch hands held open at him, the rush with both hands out, the hands closing"""
    KEYS.update({"wu2": "r15:reach_wu", "st2": "r15:reach_st", "rec0": "r15:reach_rec", "lance0": "r15:lance", "catch2": "r15:catch"})
    CHAINS.update({"tw_rise": ("rest", "wu2", 4), "tw_lunge": ("wu2", "st2", 4), "tw_catchm": ("rest", "catch2", 4), "tw_throw": ("lance0", "lance0", 4)})
    for key in ("wu2", "rec0", "lance0", "catch2"):
        for k in (1, 2, 3):
            DERIVE[f"{key}_h{k}"] = (key, r15_hold, k)
    fold = [("tw_wingfold_1", 3), ("tw_wingfold_2", 2), ("tw_wingfold_3", 3), ("tw_idle_16", 2)]
    # The Hurl
    # Last session (lead: "the hurl is one arm stretched back toward the cliff, hand open and empty"): the reared key with its bent back arm
    # taken off below the elbow and drawn again by hand, straight back and a little up, an open hand at its end.
    DERIVE["beck"] = ("wu2", redraw_arm, [(82, 43, 101, 66, "arm"), (87, 60, 100, 71, "arm"), (88, 65, 98, 77, "drips")], [(80, 41), (110, 34)], "open")
    for k in (1, 2, 3):
        DERIVE[f"beck_h{k}"] = ("beck", r15_hold, k)
    CLIPS["hurl_windup"] = {"starts": [0, 8, 16, 40, 47], "hold": [16, 40], "seq": [
        ("tw_rise_1", 3), ("tw_rise_2", 3), ("tw_rise_3", 2),                                        # it turns half away, one arm reaches back
        ("wu2", 4), ("beck", 4),                                                                      # the arm straightens back at the cliff
        ("beck_h2", 5), ("beck_h3", 5), ("beck", 5), ("beck_h1", 5), ("beck_h2", 4),                # BECKON, held: both hands EMPTY
        ("tw_lunge_1", 4), ("tw_lunge_2", 3),                                                         # the back arm starts to drag forward
        ("st2", 3), ("hurl_s", 2)]}                                                                   # it hauls
    SMEAR_OF["hurl_s"] = ("st2", 2, 1.0)
    CLIPS["hurl_strike"] = {"starts": [0, 3], "seq": [("launch", 3), ("flightb2", 2), ("fl_reach", 3)]}  # both arms thrown forward at him, claws open and empty
    CLIPS["hurl_recover"] = {"starts": [0, 6, 34, 39], "hold": [6, 34], "seq": [
        ("tw_clmiss_1", 3), ("rec0", 3),                                                              # pulled over by the haul
        ("rec0_h1", 6), ("rec0_h2", 6), ("rec0_h3", 5), ("rec0", 6), ("rec0_h1", 5),                # OPEN, held: bent forward, both arms hanging empty
        ("tw_wingfold_2", 3), ("tw_wingfold_3", 2), ("tw_idle_16", 5)]}
    # The Shard Ring
    CLIPS["shards_windup"] = {"starts": [0, 8, 16, 38, 44], "hold": [16, 38], "seq": [
        ("tw_gathout_3", 4), ("tw_gathout_2", 4), ("tw_gathout_1", 4), ("gather1", 4),              # it pulls in, knees to chest
        ("tw_gathh_1", 6), ("tw_gathh_2", 5), ("tw_gathh_3", 6), ("gather1", 5),                    # CURLED, held
        ("tw_gathh_1", 3), ("tw_gathh_2", 3),                                                         # the knot tightens
        ("tw_clmiss_3", 4)]}                                                                          # first jerk
    jerk = [("tw_clmiss_3", 2), ("tw_clmiss_2", 2), ("tw_clmiss_3", 1), ("gather1", 2), ("tw_gathh_1", 2)]  # 9 ticks: an arm whips out (a shard leaves), back, curled (lane A's retime: six shards 9 ticks apart; the 2 more ticks are on the HOLD, the curl)
    CLIPS["shards_strike"] = {"seq": jerk * 6}                                                        # 54 ticks
    CLIPS["shards_recover"] = {"starts": [0, 6, 30, 35], "hold": [6, 30], "seq": [
        ("tw_shedburst_2", 3), ("tw_shedburst_3", 3),                                                 # uncurled, arms out
        ("spread1", 6), ("tw_spreadh_1", 6), ("tw_spreadh_2", 6), ("tw_spreadh_3", 6),              # OPEN, held: spread and slack
        ("tw_shedsag_1", 3), ("tw_shedsag_3", 2), ("tw_wingfold_2", 3), ("tw_idle_16", 2)]}
    # The Sky Lance
    CLIPS["lance_windup"] = {"starts": [0, 10, 20, 54], "hold": [20, 54], "seq": [
        ("tw_rear_1", 4), ("tw_rear_2", 3), ("tw_rear_3", 3),                                        # the arm rises
        ("tw_rear_4", 4), ("tw_rear_5", 3), ("tw_throw_1", 3),                                       # straight up (pass 2: Run 15's tw_throw_2 carries a pale ring over its hand: out)
        ("lance0", 6), ("lance0_h1", 6), ("lance0_h2", 6), ("lance0_h3", 5), ("lance0", 6), ("lance0_h1", 5),  # POINTING, held
        ("tw_throw_1", 6)]}                                                                           # the finger drops an inch
    # Last session (lead: "the lance is one arm snapping down, not the Grasp's two-armed slam"): the pointing key with its raised arm taken off
    # and drawn again by hand: level in front with a dithered sweep behind it (the snap), then down and forward, the finger pointing (held).
    up_arm = [(48, 5, 59, 45, "all")]  # pass 2: down to the shoulder (pass 1 left a stub by its face and started the new arm at its chin); no dotted sweep lines
    DERIVE["lance_s1"] = ("lance0", redraw_arm, up_arm, [(60, 47), (38, 44)], "point")
    DERIVE["lance_s2"] = ("lance0", redraw_arm, up_arm, [(60, 47), (42, 60)], "point")
    DERIVE["lance_s3"] = ("lance0", redraw_arm, up_arm, [(60, 47), (44, 63)], "point")
    DERIVE["lance_s4"] = ("lance_s3", r15_hold, 2)
    CLIPS["lance_strike"] = {"starts": [0, 3], "seq": [("lance_s1", 3), ("lance_s2", 3), ("lance_s3", 4), ("lance_s4", 4)]}
    CLIPS["lance_recover"] = {"starts": [0, 6, 34, 39], "hold": [6, 34], "seq": [
        ("lance_s3", 3), ("rec0", 3),                                                                 # arm down
        ("rec0_h1", 6), ("rec0_h2", 6), ("rec0_h3", 5), ("rec0", 6), ("rec0_h1", 5),                # OPEN, held: slumped, arm hanging
        ("tw_wingfold_2", 3), ("tw_wingfold_3", 2), ("tw_idle_16", 5)]}
    # The Grab (the Fall's set-piece)
    CLIPS["grab_windup"] = {"starts": [0, 8, 16, 44, 50], "hold": [16, 44], "seq": [
        ("tw_hop_3", 4), ("tw_hop_4", 4),                                                             # it backs off
        ("tw_catchm_2", 4), ("tw_catchm_3", 4),                                                       # arms open
        ("catch2", 5), ("catch2_h1", 5), ("catch2_h2", 5), ("catch2_h3", 4), ("catch2", 5), ("catch2_h1", 4),  # COILED, held: the opening's catch hands, open at him
        ("catch2_h2", 3), ("tw_catchm_3", 3),                                                         # a lurch
        ("tw_lunge_1", 3), ("tw_lunge_2", 3)]}                                                        # it starts in (pass 2: the Clutch's front-view in-betweens popped a front view between two side views)
    CLIPS["grab_strike"] = {"starts": [0, 2, 9], "contact": [2, 9], "seq": [
        ("launch", 2), ("flightb2", 2), ("tw_flyb_1", 2), ("fl_reach", 3), ("fl_close1", 1), ("fl_close2", 2)]}  # RUSH, both hands out; the hands close
    CLIPS["grab_recover"] = {"starts": [0, 8, 48, 54], "hold": [8, 48], "seq": [
        ("tw_clmiss_1", 4), ("tw_clmiss_2", 4),                                                       # carried past
        ("tw_wingdrop_3", 5), ("fanrec2", 5), ("tw_wingoh_1", 5), ("tw_wingoh_2", 5), ("tw_wingoh_3", 5), ("fanrec2", 5), ("tw_wingoh_1", 5), ("tw_wingoh_2", 5),  # OPEN, held: hands empty
        ("tw_wingfold_1", 3), ("tw_wingfold_2", 3), ("tw_wingfold_3", 3), ("tw_idle_16", 3)]}


def cutscene_c1_c4() -> None:
    """C1 for lane E: intro_back_idle (its back to him: the idle seen from the other side, 16 drawings) and intro_turn as a real turn through the
    front (9 drawings, 30 ticks: back, three quarters, front, three quarters, facing him). C4: spent_tumble (look C tumbling, spent: a loop of
    the 8 tumble drawings)."""
    back = ["tw_idle_16"] + [f"tw_idle_{i}" for i in range(1, 16)]
    for n in back:
        MIRROR[f"bk_{n}"] = n
    CLIPS["intro_back_idle"] = {"loop": True, "seq": [(f"bk_{n}", 5 if k % 2 == 0 else 4) for k, n in enumerate(back)]}
    for k in (1, 2, 3):
        MIRROR[f"bk_clin_{k}"] = f"tw_clin2_{k}"
    CLIPS["intro_turn"] = {"seq": [("bk_tw_idle_16", 3), ("bk_clin_1", 3), ("bk_clin_2", 3), ("bk_clin_3", 4), ("front1", 4),
                                   ("tw_clin2_3", 3), ("tw_clin2_2", 3), ("tw_clin2_1", 3), ("tw_idle_16", 4)]}
    CLIPS["spent_tumble"] = {"loop": True, "seq": [("tw_tum1_1", 3), ("tw_tum1_2", 3), ("tw_tum1_3", 3), ("blown3", 3), ("tw_tum2_1", 3), ("tw_tum2_2", 3), ("tw_tum2_3", 3), ("blown1", 3)]}


def check_contract() -> list[str]:
    """Every clip the contract names (data/bosses/desire_moves.json, lane A) must be exactly its tick length here, with a new drawing on each of
    its `starts`."""
    doc = json.loads((ROOT / "data" / "bosses" / "desire_moves.json").read_text(encoding="utf-8"))
    want: dict[str, tuple[int, list]] = {}
    for c in doc.get("shared_clips", []):
        want[c["clip"]] = (int(c["ticks"]), [])
    for m in doc["moves"]:
        for part in (m.get("frames") or {}).values():
            if part.get("clip"):
                want.setdefault(part["clip"], (int(part["ticks"]), part.get("starts", [])))
        for c in m.get("extra_clips", []):
            want[c["clip"]] = (int(c["ticks"]), c.get("starts", []))
    bad = []
    for clip, spec in CLIPS.items():
        if clip not in want:
            continue
        ticks, starts = want[clip]
        t2 = [n for n, t in spec["seq"] for _k in range(t)]
        if len(t2) != ticks:
            bad.append(f"{clip}: {len(t2)} ticks here, the contract says {ticks}")
            continue
        for st in starts:
            if st > 0 and t2[st] == t2[st - 1]:
                bad.append(f"{clip}: no new drawing on the contract's start tick {st}")
    return bad


def main() -> int:
    pal = b.palette()
    lunge()
    last_gift()
    idle()
    if "--only-lunge" not in sys.argv:
        rake()
        small_clips()
        stalk_hop()
        grasp_volley()
        feast_and_c2()
        c3_poses()
        cloister()
        fall()
        cutscene_c1_c4()
    bad = check_contract()
    if bad:
        print("CONTRACT MISMATCH:")
        for line in bad:
            print("  ", line)
        if "--force" not in sys.argv:
            return 2
    off, ims = offsets(pal)
    extra_names: dict[str, str] = {}
    for name in ims:
        dn = f"r16_{name}"
        extra_names[name] = dn
        b.EXTRA.append((dn, str(READY / f"{name}.png"), off[name]))
    r15_turn, r15_turn_away = b.ANIMS["turn"], b.ANIMS["turn_away"]
    for clip, spec in CLIPS.items():
        seq = [((s[1:] if s.startswith("@") else R15_OF[s] if s in R15_OF else extra_names[s]), t) for s, t in spec["seq"]]
        b.ANIMS[clip] = (seq, bool(spec.get("loop", False)))
    # Run 15's `turn` (it waits with its back to him, then turns to face him: 30 ticks, the entrance beat) keeps its drawings under the storyboard's
    # names (FINALE_WORLD.md C1: intro_back_idle, intro_turn); the contract's `turn` (10 ticks, the turn-around in the fight) takes the name.
    if "intro_turn" not in CLIPS:
        b.ANIMS["intro_turn"] = r15_turn
        b.ANIMS["intro_back_idle"] = r15_turn_away
    b.OLD_ALIASES.pop("hurt", None)  # the contract's `hurt` (10 ticks, drawn) replaces Run 15's alias of the Run 14 name (the reel held 12 ticks)
    b.PROOF = ROOT / "proofs" / "r16b" / "build"
    rc = b.main()
    meta_path = b.OUT / "desire.json"
    meta = json.loads(meta_path.read_text())
    for clip, spec in CLIPS.items():
        a = meta["animations"][clip]
        a["source"] = "R16 B (tools/r16b/desire_r16.py): drawn to data/bosses/desire_moves.json"
        a["r16"] = {k: spec[k] for k in ("starts", "hold", "contact") if k in spec}
    meta_path.write_text(json.dumps(meta, indent=1))
    print("arc pixels made plain:", plain_arcs(off, extra_names))
    print("r16 drawings:", len(ims), "clips:", {c: sum(t for _s, t in s["seq"]) for c, s in CLIPS.items()})
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
