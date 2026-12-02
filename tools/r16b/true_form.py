#!/usr/bin/env python3
"""Run 16 lane B, session 3: Desire's TRUE FORM (pick A, the catch grown; the Build 1 critic's pick, with its changes) on its own sheet,
assets/bosses/desire_true/ (desire.png, desire_glow.png, desire.json: the same schema as look C's, so game/bosses/desire_visual.gd reads
it; DesireVisual.set_form(&"true") swaps to it).

  python -I tools/r16b/true_form.py            (then a Godot import)

It appears only at the end of the Fall, in place of the broken form. The critic's changes are in the key (PixelLab call 89, tfn2): the
catch's cream feathered wing over maroon (not the red membrane), one wing raised and one hidden so the wings draw no oval round it, the
too-long fingers, the ribs. Here: every drawing is snapped to art/palette.json with alpha 0/255; NO gold and no amber anywhere (gold
means parry; cracks and veins are bone); the ring the generator drew becomes look C's thin broken arc, in bone, and is the only thing on
the glow sheet; stray floating pixels go. Drawings keep the place the generator gave them on their shared 160 px canvas (a chain between
two keys is drawn on one canvas), so nothing is slid.

Clips: true_form_shift (8 drawings, look C's broken form into it), idle = true_hover (8, loop), true_reach (4: the opening's catch
hands), true_reach_hold (loop), and the names the end of the Fall already plays, over the new drawings: broken, final_pose, catch.
"""
from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r15"))
import desire_build as b15  # noqa: E402

RAW = ROOT / "assets" / "wip" / "desire_r16" / "raw"
OUT = ROOT / "assets" / "bosses" / "desire_true"
PROOF = ROOT / "proofs" / "r16b" / "s3" / "true_form"
CELL = (176, 168)
PASTE = (8, 4)  # where the 160 px canvas sits in the cell
COLS = 8
IVORY, BONE, BONE_PALE = (244, 238, 224), (184, 165, 138), (217, 203, 176)
# gold and amber -> bone (gold means parry only; amber is too close to it)
TO_BONE = {(255, 201, 52): IVORY, (255, 240, 138): (248, 242, 224), (224, 138, 20): BONE, (242, 169, 59): BONE, (232, 130, 58): BONE,
           (176, 141, 87): BONE, (156, 106, 66): BONE, (138, 68, 16): (122, 63, 72), (239, 184, 147): BONE_PALE, (192, 122, 98): BONE,
           (255, 200, 144): BONE_PALE}

# Session 4 (lead): the shift starts from Desire spent and TUMBLING IN THE AIR (tf3_shift: look C's tumble key into the true form; the first
# try started from the kneeling broken form: it would have knelt on nothing). The hover is a real wing beat (tf3_beat: the wings sweep
# down and forward about 14 px at the tip, the hair and rags stream up), played there and back.
HOVER = ["tfn2"] + [f"tf3_beat_{i}" for i in range(1, 9)]
SHIFT = [f"tf3_shift_{i}" for i in range(0, 8)]
REACH = [f"tf2_reach_{i}" for i in range(1, 5)]
NAMES = {**{s: f"hover_{i}" for i, s in enumerate(HOVER)}, **{s: f"shift_{i}" for i, s in enumerate(SHIFT)}, **{s: f"reach_{i + 1}" for i, s in enumerate(REACH)}}
INK = (11, 9, 18)
AMBER = [(59, 34, 31), (107, 66, 48), (138, 68, 16), (156, 106, 66), (176, 141, 87)]  # dark to light: the colour it sets to at the shore (FINALE_WORLD.md C4; no bright gold)
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def palms_up(im: Image.Image) -> Image.Image:
    """true_reach's last drawing (lead: "ends with both palms up and open, the opening's catch exactly"), by hand on the last reach drawing,
    placed from a printed grid of its hands: the fingers that hang down from each hand are erased and an upturned, cupped hand is drawn at each
    wrist, three fingers up, in that hand's own colour (the far hand bone, the near hand ivory), with ink between the fingers. Raw px."""
    out = im.copy()
    px = out.load()
    def box(x0: int, y0: int, x1: int, y1: int) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = (0, 0, 0, 0)
    def stamp(x0: int, y0: int, rows: list[str], col: tuple) -> None:
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == "k":
                    px[x0 + i, y0 + j] = INK + (255,)
                elif ch == "c":
                    px[x0 + i, y0 + j] = col + (255,)
    hand = ["c.c.c...", "c.c.c...", "ckckck..", "cccccck.", "kccccccc", ".kkkkkkk"]  # three fingers up (3 px), a cupped palm, the wrist to the right
    box(15, 80, 26, 93)      # the far hand and its hanging fingers (pass 2: pass 1 read the grid's columns 10 px too far left; the hands landed in the air)
    stamp(19, 80, hand, (184, 165, 138))
    box(28, 91, 41, 100)     # the near hand and its hanging fingers
    box(31, 86, 38, 90)
    stamp(31, 87, hand, (248, 242, 224))
    return out


def set_amber(im: Image.Image, k: int) -> Image.Image:
    """C4, the spare: at the shore it sets to amber. Step k of 6: the amber climbs it from the bottom, its front a 4 px ordered dither; each
    pixel takes the amber of its own brightness. A recolour: the silhouette does not change."""
    out = im.copy()
    px = out.load()
    bb = im.getbbox()
    front = bb[3] - (bb[3] - bb[1]) * k / 6.0
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            r, g, b_, a = px[x, y]
            if not a or y < front - 4 + BAYER[y % 4][x % 4] / 4.0:
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b_
            px[x, y] = AMBER[min(4, int(lum / 52))] + (255,)
    return out


def shatter(im: Image.Image, k: int) -> Image.Image:
    """C4, the kill: it breaks into pale dust. Step k of 6: every pixel turns pale (bone, then ivory); 6 px blocks of it drift apart (outward from
    its middle and down, further each step, each block by its own amount) and thin out through an ordered dither until little is left."""
    src = im.load()
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    px = out.load()
    bb = im.getbbox()
    cx = (bb[0] + bb[2]) // 2
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            r, g, b_, a = src[x, y]
            if not a:
                continue
            if BAYER[y % 4][x % 4] < (k - 1) * 3:
                continue  # thinned out
            bx, by = x // 6, y // 6
            h = (bx * 7 + by * 13) % 5
            dx = (1 if x >= cx else -1) * ((k * (h + 1)) // 3)
            dy = (k * (h % 3 + 1)) // 2
            nx, ny = x + dx, y + dy
            if not (0 <= nx < im.width and 0 <= ny < im.height):
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b_
            px[nx, ny] = ((248, 242, 224) if lum > 150 or k >= 4 else (BONE_PALE if lum > 70 else BONE)) + (255,)
    return out


PALE = {(244, 238, 224), (248, 242, 224), (217, 203, 176), (184, 165, 138), (74, 78, 92), (118, 108, 152), (46, 39, 66), (181, 180, 208)}
LEG_RED = {(244, 238, 224): (122, 63, 72), (248, 242, 224): (122, 63, 72), (217, 203, 176): (122, 46, 58), (184, 165, 138): (122, 46, 58)}  # the rest (its shade) -> (90, 30, 46)


def leg_mask(im: Image.Image) -> list:
    """The two bare legs on the shift's fifth drawing (tf3_shift_4), from a printed grid of it: the pale pixels right of the wing's hanging
    feathers (x >= 118 down to y 111; below that the boundary runs 1.4 px right per row to x 128)."""
    px = im.load()
    out = []
    for y in range(100, 134):
        left = 118 if y <= 111 else min(128, 114 + int(round((y - 112) * 1.4)))
        for x in range(left, im.width):
            if px[x, y][3] and px[x, y][:3] in PALE:
                out.append((x, y))
    return out


def legs_redden(s4: Image.Image) -> Image.Image:
    """Last session (the Build 3 critic: "the legs turn to red wisps in one step"), in-between 1 of 2, by hand: the fifth drawing with its shins
    and feet gone red (each pixel takes the maroon of its own brightness), the red climbing toward the knee through a 4 px ordered dither.
    The silhouette does not change."""
    out = s4.copy()
    px = out.load()
    for (x, y) in leg_mask(s4):
        if x >= 125 + BAYER[y % 4][x % 4] / 4.0:
            px[x, y] = LEG_RED.get(px[x, y][:3], (90, 30, 46)) + (255,)
    return out


def legs_wisp(s4: Image.Image) -> Image.Image:
    """In-between 2 of 2, by hand (pass 2; pass 1 drew the old legs behind the sixth drawing, where its wing hides them: nothing showed): the
    fifth drawing with both legs red to the hip, one shade darker than in-between 1, and fraying: from the shin out they thin through an
    ordered dither to loose threads at the feet. The next drawing's wisps take over from them."""
    out = s4.copy()
    px = out.load()
    dark = {(122, 63, 72): (122, 46, 58), (122, 46, 58): (90, 30, 46), (90, 30, 46): (78, 16, 48)}
    for (x, y) in leg_mask(s4):
        far = (x - 124) / 18.0  # 0 at the knee, 1 at the feet
        if BAYER[y % 4][x % 4] / 16.0 < far * 0.8:
            px[x, y] = (0, 0, 0, 0)
            continue
        c = LEG_RED.get(px[x, y][:3], (90, 30, 46))
        px[x, y] = dark[c] + (255,)
    return out


def git_hash() -> str:
    return subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()


def prepare(name: str, pal: list) -> tuple[Image.Image, set, bool]:
    im = b15.clean(Image.open(RAW / f"{name}.png"), pal)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y][:3]
            if px[x, y][3] and c in TO_BONE:
                px[x, y] = TO_BONE[c] + (255,)
    allc = {px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3]}
    comps = sorted(b15.components(im, allc), key=len, reverse=True)
    bb = im.getbbox()
    ring = None
    for c in comps[1:]:
        xs, ys = [q[0] for q in c], [q[1] for q in c]
        w, h = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
        if 8 <= w <= 26 and 2 <= h <= 14 and 8 <= len(c) <= 90 and min(ys) < bb[1] + (bb[3] - bb[1]) * 0.5 and (ring is None or len(c) > len(ring)):
            ring = c
    if ring is None:  # pass 2: on the true form the generator drew the ring in one colour (bone) and joined it to the hair by a pixel, so it is
        # not a loose piece: a one-colour group that is ring-sized and hollow (under half of its box filled) in the top half is the ring
        for c in b15.components(im, {BONE}):
            xs, ys = [q[0] for q in c], [q[1] for q in c]
            w, h = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
            if 10 <= w <= 26 and 4 <= h <= 12 and 14 <= len(c) < 0.5 * w * h and min(ys) < bb[1] + (bb[3] - bb[1]) * 0.5 and (ring is None or len(c) > len(ring)):
                ring = c
        if ring is not None:
            for q in ring:
                px[q] = (0, 0, 0, 0)
    arc: set = set()
    for c in comps[1:]:  # the ring and every other loose crumb go
        if c is ring or len(c) < 14:
            for q in c:
                px[q] = (0, 0, 0, 0)
    if ring is not None:
        xs, ys = [q[0] for q in ring], [q[1] for q in ring]
        cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
        for k in range(720):
            ang = 110 + k * (200 / 720)
            if 196 <= ang <= 203:
                continue
            x = int(round(cx + 8 * math.cos(math.radians(ang))))
            y = int(round(cy + 3 * math.sin(math.radians(ang))))
            if (x, y) in arc or not (0 <= x < im.width and 0 <= y < im.height) or px[x, y][3]:
                continue
            arc.add((x, y))
            px[x, y] = (IVORY if y <= cy else BONE) + (255,)
    return im, arc, ring is not None


def main() -> int:
    pal = b15.palette()
    for c in set(TO_BONE.values()) | set(AMBER):
        assert c in pal, f"{c} is not a palette colour"
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    order = HOVER + SHIFT + ["shift_4a", "shift_4b"] + REACH + ["reach_5"] + [f"amber_{k}" for k in range(1, 7)] + [f"shatter_{k}" for k in range(1, 7)]
    cells, glows, names, found = [], [], [], []
    made: dict = {}
    for src in order:
        if src == "reach_5":
            base, arc, ok = made["tf2_reach_4"]
            im = palms_up(base)
        elif src == "shift_4a":
            base, arc, ok = made["tf3_shift_4"]
            im = legs_redden(base)
        elif src == "shift_4b":
            base, arc, ok = made["tf3_shift_4"]
            im = legs_wisp(base)
        elif src.startswith("amber_"):
            base, arc, ok = made["reach_5"]
            im = set_amber(base, int(src[6:]))
        elif src.startswith("shatter_"):
            base, arc, ok = made["tfn2"]
            im, arc = shatter(base, int(src[8:])), set()
        else:
            im, arc, ok = prepare(src, pal)
        made[src] = (im, arc, ok)
        NAMES.setdefault(src, src)
        found.append(ok)
        cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
        cell.paste(im, PASTE, im)
        g = Image.new("RGBA", CELL, (0, 0, 0, 0))
        gp = g.load()
        cp = cell.load()
        for (x, y) in arc:
            gp[x + PASTE[0], y + PASTE[1]] = cp[x + PASTE[0], y + PASTE[1]]
        cells.append(cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT))  # the game's Desire faces +x
        glows.append(g.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
        names.append(NAMES[src])
    # the anchor: under the key's mass, 4 px below its lowest point (it hangs in the air)
    key = cells[0]
    kb = key.getbbox()
    kp = key.load()
    xs = [x for y in range(kb[1], kb[3]) for x in range(kb[0], kb[2]) if kp[x, y][3]]
    anchor = [int(round(sum(xs) / len(xs))), kb[3] + 4]
    rows = (len(cells) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * CELL[0], rows * CELL[1]), (0, 0, 0, 0))
    glow = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    frames, sock = [], {}
    for i, (n, c, g) in enumerate(zip(names, cells, glows)):
        x, y = (i % COLS) * CELL[0], (i // COLS) * CELL[1]
        sheet.paste(c, (x, y))
        glow.paste(g, (x, y))
        frames.append({"filename": n, "frame": {"x": x, "y": y, "w": CELL[0], "h": CELL[1]}})
        cb = c.getbbox()
        cp = c.load()
        pts = [(px_, py_) for py_ in range(cb[1], cb[3]) for px_ in range(cb[0], cb[2]) if cp[px_, py_][3]]
        mx, my = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
        gb = g.getbbox()
        halo = [(gb[0] + gb[2]) // 2, (gb[1] + gb[3]) // 2] if gb else [int(mx + 20), cb[1] + 6]
        low_front = [p for p in pts if p[0] >= cb[2] - 24]  # its reaching hands: the front 24 px
        hand = max(low_front, key=lambda p: (p[1], p[0]))
        top = min(p[1] for p in low_front)
        r = lambda p: [int(round(p[0])), int(round(p[1]))]
        sock[n] = {"feet": list(anchor), "hand_r": r(hand), "palm": r(hand), "wrist_r": r((hand[0] - 8, hand[1] - 3)), "hand_l": r((hand[0] - 10, hand[1] - 8)),
                   "head": [halo[0], halo[1] + 8], "halo": halo, "chest": r((mx + 8, my - 14)), "pelvis": r((mx - 6, my + 6)),
                   "cradle": [int(round(sum(p[0] for p in low_front if p[1] <= top + 3) / max(1, len([p for p in low_front if p[1] <= top + 3])))), top - 2]}
    idx = {n: i for i, n in enumerate(names)}
    anims: dict = {}

    def add(name: str, seq: list, loop: bool, note: str) -> None:
        t2f = [idx[d] for d, t in seq for _k in range(t)]
        anims[name] = {"first": t2f[0], "count": len(set(t2f)), "tick_to_frame": t2f, "loop": loop, "ticks": len(t2f), "source": "R16 B true form A (tools/r16b/true_form.py): " + note}

    hover = [(f"hover_{i}", 4) for i in list(range(9)) + list(range(7, 0, -1))]  # the wing beat there and back: 16 steps of 4 ticks
    add("idle", hover, True, "the hover: 9 drawings, a slow wing beat down and back up (64 ticks), hair and rags streaming up")
    add("true_hover", hover, True, "the hover")
    add("true_form_shift", [("shift_0", 6), ("shift_1", 6), ("shift_2", 6), ("shift_3", 6), ("shift_4", 4), ("shift_4a", 4), ("shift_4b", 4), ("shift_5", 4), ("shift_6", 4), ("shift_7", 4)], False,
        "look C, spent and tumbling in the air, curls, its wings burst open cream, its hair lifts, its arms reach; its legs go red and thin to wisps over two in-betweens: 10 drawings, 48 ticks; play it once, then idle")
    add("true_reach", [("reach_1", 4), ("reach_2", 4), ("reach_3", 4), ("reach_4", 4), ("reach_5", 6)], False, "the opening's catch hands: both arms out, ending palms up and open")
    add("true_reach_hold", [("reach_5", 6), ("reach_4", 6)], True, "the reach held")
    add("catch", [("reach_1", 4), ("reach_2", 4), ("reach_3", 4), ("reach_4", 4), ("reach_5", 5), ("reach_4", 4), ("reach_5", 5)], False, "the name the opening plays (30 ticks), over the reach")
    add("set_amber", [(f"amber_{k}", 6) for k in range(1, 7)], False, "C4, the spare: at the shore the amber climbs it from the bottom, 6 drawings")
    add("shatter", [(f"shatter_{k}", 5) for k in range(1, 7)], False, "C4, the kill: it breaks into pale dust, 6 drawings")
    add("broken", hover, True, "the name the end of the Fall plays for its spent form, over the hover")
    add("final_pose", hover, True, "the name of its last pose (the choice's hold), over the hover: the wing beat loops through the hold")
    meta = {"schema": "boss-1", "boss": "desire", "form": "true", "source": "tools/r16b/true_form.py (true form A, the catch grown)", "cell": list(CELL), "anchor": anchor, "faces": "+x",
            "atlas_cols": COLS, "sheet": list(sheet.size), "glow_sheets": ["desire_glow.png"], "standing_height_px": kb[3] - kb[1],
            "frame_names": names, "frames": frames, "animations": anims, "sockets": sock}
    sheet.save(OUT / "desire.png")
    glow.save(OUT / "desire_glow.png")
    (OUT / "desire.json").write_text(json.dumps(meta, indent=1))
    # the look-at-every-drawing sheet, 2x, with the hero and look C's rest for scale
    h8 = git_hash()
    hero = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "idle.png").convert("RGBA").crop((0, 0, 64, 64))
    hero = hero.crop(hero.getbbox())
    out = Image.new("RGBA", (COLS * CELL[0] * 2, rows * (CELL[1] * 2 + 14) + 14), (26, 21, 38, 255))
    d = ImageDraw.Draw(out)
    for i, (n, c) in enumerate(zip(names, cells)):
        t = Image.new("RGBA", CELL, (26, 21, 38, 255))
        if i == 0:
            t.alpha_composite(hero, (2, anchor[1] - hero.height))
        t.alpha_composite(c)
        ImageDraw.Draw(t).line((0, anchor[1] + 1, CELL[0], anchor[1] + 1), fill=(74, 65, 102, 255))
        x, y = (i % COLS) * CELL[0] * 2, (i // COLS) * (CELL[1] * 2 + 14)
        out.alpha_composite(t.resize((CELL[0] * 2, CELL[1] * 2), Image.NEAREST), (x, y))
        d.text((x + 4, y + CELL[1] * 2 + 1), f"{n}{'' if found[i] else '  (no ring found: no arc)'}", fill=(255, 201, 52))
    d.text((4, out.height - 12), f"{h8}  Desire's true form A: every drawing, 2x (the hover's wing beat, the shift from look C tumbling in the air, the reach ending palms up, set_amber, shatter)", fill=(181, 180, 208))
    out.convert("RGB").save(PROOF / f"{h8}_true_form_all_2x.png")
    print("true form:", len(cells), "drawings, anchor", anchor, "height", kb[3] - kb[1], "arcs found on", sum(found), "of", len(found))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
