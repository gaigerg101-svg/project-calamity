#!/usr/bin/env python3
"""Run 59 lane Y, N15: Seren's two spar attacks, drawn from HER OWN drawings on a rig with rigid drawn parts (docs/design/ANIM_PIPELINE.md,
docs/goal55/ANIM_BAKEOFF.md method ii: no whole-frame redraw, so nothing boils), as two NEW rows of assets/npc/seren/seren.png so `thrust`
and every other clip stay pixel for pixel (the row OFF = Run 58 exactly):

  r59_thrust (row 10): 5 wind-up | 2 strike | 4 recovery, base holds 6,6,6,6,6 | 3,3 | 10,10,10,10 (T picks drawings by the phase's share).
      Her own thrust drawings re-cut by state (W1-W4 = thrust 1-4, S1-S2 = thrust 5-6, R1 = thrust 7, R3 = thrust 8, R4 = the guard) plus
      two rig drawings: W5 the hold (thrust 4 sunk 1 px, the sword arm drawn back 2 px) and R2 (thrust 7's lunge with the sword arm already
      lifting toward guard). S1 carries a smear: a pale violet streak along the blade from the hand to the tip.
  r59_cut (row 11): 4 | 3 | 4, base holds 9,9,9,9 | 2,3,3 | 10,10,10,10: a high-to-low slash in front of her. The rig: her guard drawing
      (stance 0) with the sword arm + blade cut out as ONE rigid part at the shoulder (46, 45) and turned by RotSprite (never a Godot
      rotation): the blade rises behind her head (W1-W4, the body leaning back 1 px on the hold), falls through the front in S1-S3 with an
      arc smear of the swept band (S1, S2), the body stepping 2-3 px into it, then returns to guard (R1-R4).

  python tools/r59y/seren59.py            writes the sheet + json, and proofs/r59/y/seren/<clip>_3x.png contact sheets
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/boss_art"))
from rotsprite import rotsprite  # noqa: E402

# every sheet of hers gets the two rows from ITS OWN drawings: seren56 is the one that plays (R28 SEREN + R56 FIRST-MINUTES ANIM, both ON),
# seren28 / seren the looks behind those rows OFF (NpcArt.base_of)
SHEETS = [ROOT / "assets/npc/seren56/seren56", ROOT / "assets/npc/seren28/seren28", ROOT / "assets/npc/seren/seren"]
SHEET = SHEETS[0].with_suffix(".png")
JSON = SHEETS[0].with_suffix(".json")
PROOF = ROOT / "proofs/r59/y/seren"
CW, CH = 96, 80
PIVOT = (46, 45)  # the sword shoulder in the guard drawing
BLADE_BASE = math.degrees(math.atan2(33 - 45, 78 - 46))  # the blade TIP's angle about the shoulder in the guard drawing (deg, screen cw)
SMEAR_HI = (248, 242, 224, 255)  # white
SMEAR = (208, 200, 255, 255)  # arcanum_4 (pale violet: never gold, never crimson)
SMEAR_LO = (143, 128, 240, 255)  # arcanum_3


def load_sheet() -> Image.Image:
    return Image.open(SHEET).convert("RGBA")


def cell(sh: Image.Image, row: int, i: int) -> Image.Image:
    return sh.crop((i * CW, row * CH, (i + 1) * CW, (row + 1) * CH))


BLADE_COLS = {(118, 108, 152), (181, 180, 208)}
BLADE_MAIN = (118, 108, 152, 255)  # her blade's own lavender steel
BLADE_HI = (181, 180, 208, 255)
BLADE_INK = (46, 39, 66, 255)
HILT = (59, 47)  # the guard drawing's blade, hilt to tip
TIP = (78, 33)


def strip_blade(arm: Image.Image) -> Image.Image:
    """The arm part without its thin blade (a 1-2 px line breaks into dashes under any rotation): the blade is drawn again as a line."""
    out = arm.copy()
    p = out.load()
    hx_, hy_ = HILT
    tx, ty = TIP
    L2 = float((tx - hx_) ** 2 + (ty - hy_) ** 2)
    for y in range(CH):
        for x in range(60, CW):
            if not p[x, y][3]:
                continue
            u = max(0.0, min(1.0, ((x - hx_) * (tx - hx_) + (y - hy_) * (ty - hy_)) / L2))
            dist = math.hypot(x - (hx_ + u * (tx - hx_)), y - (hy_ + u * (ty - hy_)))
            if dist <= 2.0 or p[x, y][:3] in BLADE_COLS:  # the blade and its ink outline: drawn again as a clean line
                p[x, y] = (0, 0, 0, 0)
    return out


def rot_pt(pt: tuple[int, int], pivot: tuple[int, int], deg: float) -> tuple[int, int]:
    a = math.radians(deg)
    dx, dy = pt[0] - pivot[0], pt[1] - pivot[1]
    return (round(pivot[0] + dx * math.cos(a) - dy * math.sin(a)), round(pivot[1] + dx * math.sin(a) + dy * math.cos(a)))


def blade(theta: float, pivot: tuple[int, int] = PIVOT) -> Image.Image:
    """Her blade as a clean 2 px line from the turned hilt to the turned tip (lavender steel, a steel highlight on its upper edge)."""
    img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    h = rot_pt(HILT, pivot, theta)
    t = rot_pt(TIP, pivot, theta)
    ang = math.atan2(t[1] - h[1], t[0] - h[0])
    nx, ny = round(math.sin(ang)), round(-math.cos(ang))  # one px to the blade's upper side
    d.line([h, t], fill=BLADE_MAIN)
    d.line([(h[0] + nx, h[1] + ny), (t[0] + nx, t[1] + ny)], fill=BLADE_HI)
    d.point([t], fill=BLADE_HI)
    return img


def split_arm(img: Image.Image) -> tuple[Image.Image, Image.Image]:
    """The guard drawing split into (body, sword arm + blade): the arm = every pixel right of the coat's edge (x >= 48) between the head's
    chin and the belt (y 30..51), which in the guard drawing is the forearm, the hand, the guard and the blade."""
    body = img.copy()
    arm = Image.new("RGBA", img.size, (0, 0, 0, 0))
    bp, ap, sp = body.load(), arm.load(), img.load()
    for y in range(28, 52):
        for x in range(48, CW):
            if sp[x, y][3] > 0:
                ap[x, y] = sp[x, y]
                bp[x, y] = (0, 0, 0, 0)
    return body, arm


def turn(part: Image.Image, pivot: tuple[int, int], deg: float) -> Image.Image:
    """The part turned `deg` clockwise about `pivot` by RotSprite, on the same canvas."""
    if abs(deg) < 0.01:
        return part.copy()
    r = 64
    pad = Image.new("RGBA", (2 * r, 2 * r), (0, 0, 0, 0))
    pad.paste(part, (r - pivot[0], r - pivot[1]), part)
    rot = rotsprite(pad, deg)
    out = Image.new("RGBA", part.size, (0, 0, 0, 0))
    out.paste(rot, (pivot[0] - r, pivot[1] - r), rot)
    return out


def shift(img: Image.Image, dx: int, dy: int) -> Image.Image:
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (dx, dy), img)
    return out


def over(*layers: Image.Image) -> Image.Image:
    out = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    for l in layers:
        out.alpha_composite(l)
    return out


def arc_smear(pivot: tuple[int, int], a0: float, a1: float, r_in: int, r_out: int) -> Image.Image:
    """The band the blade swept from angle a0 to a1 (deg, screen cw), between radii r_in and r_out: a solid wedge (alpha 0/255), its outer
    rim white, its inner rim the darker violet."""
    img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    lo, hi = (a0, a1) if a0 <= a1 else (a1, a0)
    box = lambda r: [pivot[0] - r, pivot[1] - r, pivot[0] + r, pivot[1] + r]
    d.pieslice(box(r_out), lo, hi, fill=SMEAR_HI)
    d.pieslice(box(r_out - 2), lo, hi, fill=SMEAR)
    d.pieslice(box(r_in + 2), lo, hi, fill=SMEAR_LO)
    d.pieslice(box(r_in), lo, hi, fill=(0, 0, 0, 0))
    # the trailing end thins out: cut the first third of the sweep to the outer 6 px only
    third = lo + (hi - lo) / 3.0 if a1 > a0 else hi - (hi - lo) / 3.0
    if a1 > a0:
        d.pieslice(box(r_out - 6), lo, third, fill=(0, 0, 0, 0))
    else:
        d.pieslice(box(r_out - 6), third, hi, fill=(0, 0, 0, 0))
    px = img.load()
    for y in range(CH):
        for x in range(CW):
            if px[x, y][3] and px[x, y][3] < 255:
                px[x, y] = (px[x, y][0], px[x, y][1], px[x, y][2], 255)
    return img


def streak(img: Image.Image) -> Image.Image:
    """The thrust's smear: along the blade's row (the longest run of blade-steel pixels right of the hand), a 3 px pale band from the hand
    to the tip, and two speed lines behind it."""
    sp = img.load()
    best = (0, 0, 0)  # (len, y, x_end)
    for y in range(20, 60):
        run = 0
        for x in range(40, CW):
            r, g, b, a = sp[x, y]
            steel = a > 0 and b > r and b > 120
            run = run + 1 if steel else 0
            if run > best[0]:
                best = (run, y, x)
    out = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    if best[0] < 6:
        return out
    n, y, xe = best
    xs = xe - n - 4
    d = ImageDraw.Draw(out)
    d.rectangle([xs, y - 2, xe + 2, y + 2], fill=SMEAR)
    d.line([xs, y - 2, xe + 2, y - 2], fill=SMEAR_HI)
    d.line([xs, y + 2, xe + 2, y + 2], fill=SMEAR_LO)
    d.line([xs - 10, y - 4, xs - 2, y - 4], fill=SMEAR)
    d.line([xs - 14, y + 4, xs - 4, y + 4], fill=SMEAR_LO)
    return out


SKIN = {(192, 122, 98), (156, 106, 66), (239, 184, 147)}


def face_c(img: Image.Image) -> tuple[float, float]:
    """The centre of her face's skin pixels (above the chest): where her head is in a drawing."""
    p = img.load()
    pts = [(x, y) for y in range(20, 46) for x in range(20, 70) if p[x, y][3] and p[x, y][:3] in SKIN]
    if not pts:
        return (42.0, 37.0)
    return (sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts))


def body_of(img: Image.Image, shoulder: tuple[int, int]) -> Image.Image:
    """A drawing with its sword arm, hand and blade removed (everything right of the shoulder in the arm's band)."""
    out = img.copy()
    p = out.load()
    for y in range(shoulder[1] - 7, shoulder[1] + 8):
        for x in range(shoulder[0] + 3, CW):
            if 0 <= y < CH:
                p[x, y] = (0, 0, 0, 0)
    for y in range(10, shoulder[1] - 7):  # a blade raised above the arm band (the guard's points up and right): nothing of her is there
        for x in range(shoulder[0] + 8, CW):
            p[x, y] = (0, 0, 0, 0)
    return out


def lean(img: Image.Image, dx: int, dy: int, waist: int = 55, tail: int = 0) -> Image.Image:
    """The upper body (above the waist) moved (dx, dy) over the same legs; the ponytail (the hair left of her head) lags `tail` px."""
    up = Image.new("RGBA", img.size, (0, 0, 0, 0))
    lo = Image.new("RGBA", img.size, (0, 0, 0, 0))
    up.paste(img.crop((0, 0, CW, waist)), (0, 0))
    lo.paste(img.crop((0, waist, CW, CH)), (0, waist))
    if tail:
        hair = Image.new("RGBA", img.size, (0, 0, 0, 0))
        hp, upp = hair.load(), up.load()
        for y in range(20, 46):
            for x in range(0, 36):
                if upp[x, y][3] and upp[x, y][:3] in {(11, 9, 18), (35, 32, 43), (26, 21, 38)}:
                    hp[x, y] = upp[x, y]
                    upp[x, y] = (0, 0, 0, 0)
        up = over(up, shift(hair, tail, 0))
    return over(lo, shift(up, dx, dy))


def build() -> dict[str, list[Image.Image]]:
    sh = load_sheet()
    t = [cell(sh, 2, i) for i in range(9)]
    guard = cell(sh, 3, 0)
    # ---- r59_thrust: her own drawings re-cut + two rig drawings + the smear
    w5_body, w5_arm = split_arm(t[4])
    w5 = over(shift(w5_body, 0, 1), shift(w5_arm, -2, 1))  # the hold: 1 px lower, the sword hand drawn back 2 px
    r2_body, r2_arm = split_arm(t[7])
    r2 = over(r2_body, turn(r2_arm, (47, 46), -12.0))  # the lunge still under her, the blade already lifting toward guard
    sm = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))  # the thrust's smear: thrust 5's blade lies on y 48-50, x 64-85
    d = ImageDraw.Draw(sm)
    d.rectangle([56, 47, 87, 51], fill=SMEAR)
    d.line([56, 47, 87, 47], fill=SMEAR_HI)
    d.line([56, 51, 87, 51], fill=SMEAR_LO)
    d.line([44, 45, 54, 45], fill=SMEAR)
    d.line([40, 53, 52, 53], fill=SMEAR_LO)
    s1 = over(sm, t[5])
    thrust = [t[1], t[2], t[3], t[4], w5, s1, t[6], t[7], r2, t[8], t[0]]
    # ---- r59_cut: the guard drawing's sword arm on the rig, over THREE bodies (the lead 21:52: "an arm waving over a statue"): the guard
    # leaning back onto the rear foot on the wind-up (ponytail lagging forward), the thrust's LUNGE under the strike (front knee bent, low
    # and forward), and the thrust's recovery drawings rising back to guard. The arm keeps its own shoulder on every body (by the face).
    body, arm = split_arm(guard)
    gface = face_c(guard)
    def shoulder_of(img: Image.Image) -> tuple[int, int]:
        fc = face_c(img)
        return (round(PIVOT[0] + fc[0] - gface[0]), round(PIVOT[1] + fc[1] - gface[1]))
    hand = strip_blade(arm)
    def pose(theta: float, dx: int = 0, dy: int = 0, smear: tuple[float, float] | None = None, base: Image.Image | None = None) -> Image.Image:
        a = turn(hand, PIVOT, theta)
        layers = [base if base is not None else shift(body, dx, dy)]
        if smear is not None:  # only the last 55 deg of the sweep, the outer 9 px of the blade's reach
            s0, s1 = smear
            s0 = max(s0, s1 - 55.0) if s1 > s0 else min(s0, s1 + 55.0)
            layers.append(shift(arc_smear(PIVOT, s0 + BLADE_BASE, s1 + BLADE_BASE, 27, 36), dx, dy))
        if theta <= -70.0:  # raised behind her head: the blade goes BEHIND the head and body, the hand stays in front
            return over(shift(blade(theta), dx, dy), *layers, shift(a, dx, dy))
        layers.append(shift(blade(theta), dx, dy))
        layers.append(shift(a, dx, dy))
        return over(*layers)
    def on(src: Image.Image, theta: float, smear: tuple[float, float] | None = None, ldx: int = 0, ldy: int = 0, tail: int = 0) -> Image.Image:
        sh_ = shoulder_of(src)
        b = body_of(src, sh_)
        if ldx or ldy or tail:
            b = lean(b, ldx, ldy, tail=tail)
        dx, dy = sh_[0] - PIVOT[0] + ldx, sh_[1] - PIVOT[1] + ldy
        return pose(theta, dx, dy, smear, base=b)
    lunge, lunge2 = t[5], t[6]
    cut = [
        on(guard, -30.0),
        on(guard, -65.0, ldx=-2, ldy=1, tail=1),  # weight onto the rear foot, the ponytail lagging forward
        on(guard, -100.0, ldx=-3, ldy=1, tail=2),
        on(guard, -108.0, ldx=-3, ldy=2, tail=2),  # the hold
        on(lunge, -30.0, (-108.0, -30.0)),  # into the lunge: front knee bent, low and forward
        on(lunge2, 35.0, (-30.0, 35.0)),
        on(lunge2, 70.0),
        on(t[7], 50.0), on(t[7], 20.0, ldx=-1, ldy=-1),  # rising out of the lunge
        on(t[8], -10.0), guard.copy(),  # back to guard
    ]
    # her own sheet holds two pairs of IDENTICAL drawings (thrust 6 = 7, thrust 8 = the guard): as played they held one drawing 13 and 20
    # ticks (> 12). R1 becomes a rig drawing (the lunge, the arm drawn back 3 px, the chest risen 1 px), R3 the guard settling (leaning
    # 1 px forward, the blade 8 deg lower) when thrust 8 is the guard
    from PIL import ImageChops
    b6, a6 = split_arm(t[6])
    r1 = over(lean(b6, 0, -1), shift(a6, -3, -1))
    r3 = t[8]
    if ImageChops.difference(t[8], guard).getbbox() is None or ImageChops.difference(t[8], t[0]).getbbox() is None:
        r3 = on(guard, 8.0, ldx=1)
    thrust = [t[1], t[2], t[3], t[4], w5, s1, t[6], r1, r2, r3, t[0]]
    rig = {4, 7, 8, 9}  # the thrust's rig drawings; every cut drawing is a rig drawing
    thrust = [despeckle(f) if i in rig else f for i, f in enumerate(thrust)]
    cut = [despeckle(f) for f in cut[:-1]] + [cut[-1]]
    return {"r59_thrust": thrust, "r59_cut": cut}


def despeckle(img: Image.Image) -> Image.Image:
    """A rotation's lone pixels (no opaque 8-neighbour) removed."""
    out = img.copy()
    p = img.load()
    q = out.load()
    for y in range(CH):
        for x in range(CW):
            if not p[x, y][3]:
                continue
            alone = True
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if (dx or dy) and 0 <= x + dx < CW and 0 <= y + dy < CH and p[x + dx, y + dy][3]:
                        alone = False
            if alone:
                q[x, y] = (0, 0, 0, 0)
    return out


def contact(name: str, frames: list[Image.Image], holds: list[int]) -> None:
    PROOF.mkdir(parents=True, exist_ok=True)
    s = 3
    sheet = Image.new("RGBA", (CW * len(frames) * s, CH * s + 14), (150, 145, 160, 255))
    d = ImageDraw.Draw(sheet)
    for i, f in enumerate(frames):
        bg = Image.new("RGBA", f.size, (150, 145, 160, 255))
        bg.alpha_composite(f)
        sheet.paste(bg.resize((CW * s, CH * s), Image.NEAREST), (i * CW * s, 14))
        d.text((i * CW * s + 2, 1), f"{i} hold {holds[i]}", fill=(0, 0, 0))
    sheet.save(PROOF / f"{name}_3x.png")


def main() -> int:
    global SHEET, JSON, PROOF
    base_proof = PROOF
    for b in SHEETS:
        SHEET, JSON = b.with_suffix(".png"), b.with_suffix(".json")
        PROOF = base_proof / b.name
        one()
    return 0


def one() -> int:
    clips = build()
    holds = {"r59_thrust": [6, 6, 6, 6, 6, 3, 3, 10, 10, 10, 10], "r59_cut": [9, 9, 9, 9, 2, 3, 3, 10, 10, 10, 10]}
    sh = load_sheet()
    rows_before = sh.size[1] // CH
    need_w = CW * 11
    out = Image.new("RGBA", (max(sh.size[0], need_w), CH * 12), (0, 0, 0, 0))
    out.paste(sh.crop((0, 0, sh.size[0], min(sh.size[1], CH * 10))), (0, 0))
    meta = json.loads(JSON.read_text())
    for row, name in ((10, "r59_thrust"), (11, "r59_cut")):
        for i, f in enumerate(clips[name]):
            a = f.copy()
            px = a.load()
            for y in range(CH):
                for x in range(CW):
                    if px[x, y][3] != 0 and px[x, y][3] != 255:
                        px[x, y] = (px[x, y][0], px[x, y][1], px[x, y][2], 255 if px[x, y][3] >= 128 else 0)
            out.paste(a, (i * CW, row * CH))
        meta["clips"][name] = {"row": row, "frames": 11, "fps": 14, "loop": False, "holds": holds[name]}
        contact(name, clips[name], holds[name])
    # rows 0-9 must be byte-identical to today's
    old = sh.crop((0, 0, sh.size[0], CH * 10)).tobytes()
    new = out.crop((0, 0, sh.size[0], CH * 10)).tobytes()
    assert old == new, "rows 0-9 changed"
    out.save(SHEET)
    JSON.write_text(json.dumps(meta, indent=1))
    print("seren59: rows before", rows_before, "-> 12; sheet", out.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
