"""Run 36 lane K item 1 (GG 19 Nov: "the wing animation needs to be redone, full big swoops, and whatever trail that is behind it just looks really ugly").

The Seraph wing pair, redrawn BIG: a bone chain (shoulder -> elbow -> wrist -> tip) driven by a keyframed stroke with real easing, 10 flap drawings
(was 5) that sweep the arm from straight up to far down and back (about 135 degrees, a wing tip travel of 60+ px), feather bend from the angular
velocity (the tips lag the stroke: secondary motion), a far wing a little behind in phase, a wide flat glide pair (2 breathing drawings), a fold, a
swept-back dash pose. Same method as tools/paperdoll/wing_pair.py (flat palette polygons at 8x, brought to 1x by the most frequent colour of each
block, a 1 px dark outline: palette colours only, alpha 0/255, nothing scaled or rotated in the game) and the same Ichor ramp.

Writes assets/gear_r36/seraph_wings_pale_r36.png + data/anim/hero_pl/gear/seraph_wings_pale_r36.json (the paper doll reads it when F2 AIR > R36 WINGS is ON) and
the 3x sheet proofs/r36/k/wings_cells_3x.png. (rule K1)
    python tools/r36/k_wings.py
"""
from __future__ import annotations

import json
import math
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "paperdoll"))
import wing_pair as wp  # noqa: E402  (the Run 09 helpers: feather(), down(), outline(), pt(), rgb(), the colours)
from PIL import Image, ImageDraw  # noqa: E402

S = 8
CELL = (104, 128)
ROOT_PX = (84, 62)  # the near wing's root pixel in every cell
OUT_PNG = os.path.join(ROOT, "assets", "gear_r36", "seraph_wings_pale_r36.png")
OUT_JSON = os.path.join(ROOT, "data", "anim", "hero_pl", "gear", "seraph_wings_pale_r36.json")
PROOF = os.path.join(ROOT, "proofs", "r36", "k")

# art/palette.json master only: the in-game wing is the PALE one (Run 13: dusk violet, under the hero's trim); on the dark Forest wood it was
# near-invisible (Run 35), so the near wing is lavender with a steel covert band and a white leading edge, the far wing cloth blue.
NEAR = {"fill": "#766c98", "line": "#4a4166", "covert": "#b5b4d0", "edge": "#f8f2e0", "out": "#1a1526"}
FAR = {"fill": "#4a4166", "line": "#2e2742", "covert": "#766c98", "edge": "#766c98", "out": "#1a1526"}
SCALE = 1.5  # bone and feather length scale against Run 09's pair

# the stroke: a = upper arm, f = forearm, h = hand (screen degrees: 180 = back, 270 = up, 90 = down), g = how the feathers hang from the arm
# (screen degrees), L = a size scale (a folding wing is smaller). 10 drawings: top, 5 down, 4 recovery.
FLAP: list[dict] = [
    dict(n="top",    a=262, f=252, h=244, g=204, L=1.00),
    dict(n="d1",     a=244, f=232, h=222, g=182, L=1.00),
    dict(n="d2",     a=218, f=206, h=198, g=152, L=1.00),
    dict(n="d3",     a=190, f=182, h=176, g=126, L=1.00),
    dict(n="d4",     a=160, f=154, h=150, g=106, L=1.00),
    dict(n="low",    a=132, f=128, h=124, g=94,  L=0.98),
    dict(n="r1",     a=150, f=112, h=98,  g=96,  L=0.80),
    dict(n="r2",     a=190, f=140, h=118, g=110, L=0.82),
    dict(n="r3",     a=228, f=186, h=158, g=140, L=0.92),
    dict(n="r4",     a=250, f=226, h=202, g=176, L=0.98),
]
HOLDS = [2, 1, 1, 1, 1, 2, 2, 2, 2, 2]  # ticks each (sum 16): the down stroke is quick, the recovery slow
BOB = [0, -1, -2, -2, -2, -1, 0, 1, 1, 0]  # the body's offset in px per drawing: pulled up on the downstroke
GLIDES: list[dict] = [
    dict(n="glideA", a=206, f=200, h=196, g=150, L=1.10),
    dict(n="glideB", a=212, f=204, h=198, g=156, L=1.08),
]
SPECIAL: dict[str, dict] = {
    "fold":  dict(a=104, f=96, h=92, g=94, L=0.62),
    "sweep": dict(a=192, f=190, h=188, g=172, L=0.95),  # dash: swept back, streamlined along his back
}


def bend_for(i: int, key: str = "h") -> float:
    """The feather bend (degrees at the tip) from the hand's angular speed between the drawing before and this one: the tips lag the stroke."""
    prev = FLAP[(i - 1) % len(FLAP)]
    cur = FLAP[i]
    w = cur[key] - prev[key]
    return max(-34.0, min(34.0, -0.55 * w))


def wing(d: ImageDraw.ImageDraw, root: tuple, pose: dict, col: dict, bend: float, turn: float = 0.0) -> None:
    L = pose["L"] * SCALE
    a, f, h, g = pose["a"] + turn, pose["f"] + turn, pose["h"] + turn, pose["g"] + turn
    elbow = wp.pt(root, a, 8.5 * L)
    wrist = wp.pt(elbow, f, 10.5 * L)
    tip = wp.pt(wrist, h, 6.5 * L)
    arm = [root, elbow, wrist, tip]
    n = 10
    # an under layer of shorter, darker feathers first (depth), then the main fan
    for i in range(n):
        u = i / (n - 1)
        q = u / 0.55 if u < 0.55 else (u - 0.55) / 0.45
        a0, a1 = (elbow, wrist) if u < 0.55 else (wrist, tip)
        b = (a0[0] + (a1[0] - a0[0]) * q, a0[1] + (a1[1] - a0[1]) * q)
        ln = (6.0 + 12.0 * u) * L
        ang = g - 30 * (1 - u) + 16 * u
        wp.feather(d, b, ang + 10, ln * 0.8, 3.4, bend * (0.4 + 0.6 * u), FAR if col is NEAR else col, False)
    for i in range(n):
        u = i / (n - 1)
        q = u / 0.55 if u < 0.55 else (u - 0.55) / 0.45
        a0, a1 = (elbow, wrist) if u < 0.55 else (wrist, tip)
        b = (a0[0] + (a1[0] - a0[0]) * q, a0[1] + (a1[1] - a0[1]) * q)
        ln = (7.5 + 15.5 * u) * L
        ang = g - 30 * (1 - u) + 16 * u
        wp.feather(d, b, ang, ln, 3.8, bend * (0.4 + 0.6 * u), col, u > 0.5)
    # a covert band over the arm, then the arm: a 2 px leading edge in the brightest colour
    band = [wp.pt(root, a + 90, 2.8), wp.pt(elbow, f + 90, 3.0), wp.pt(wrist, h + 90, 2.4), tip, wp.pt(wrist, h - 90, 0.8), wp.pt(elbow, f - 90, 0.8), wp.pt(root, a - 90, 1.0)]
    d.polygon([(x * S, y * S) for x, y in band], fill=wp.rgb(col["covert"]))
    d.line([(x * S, y * S) for x, y in arm], fill=wp.rgb(col["edge"]), width=2 * S, joint="curve")


def lerp(p: dict, q: dict, t: float) -> dict:
    return {k: (p[k] + (q[k] - p[k]) * t) if isinstance(p[k], (int, float)) else p[k] for k in p}


def cell(pose: dict, bend: float, far_pose: dict | None = None, far_bend: float | None = None, name: str = "") -> Image.Image:
    far = Image.new("RGBA", (CELL[0] * S, CELL[1] * S), (0, 0, 0, 0))
    fp = far_pose or pose
    if name == "fold":
        wing(ImageDraw.Draw(far), (ROOT_PX[0] + 1.5, ROOT_PX[1] - 3.5), fp, FAR, bend if far_bend is None else far_bend, turn=6.0)
    else:  # the other shoulder (lead, 18:03): a whole drawing behind the near wing in the stroke, 3 px forward and 3 px up, turned open a little so it shows as a second wing
        turn = 16.0 if name.startswith("glide") else (14.0 if name == "sweep" else 9.0)
        wing(ImageDraw.Draw(far), (ROOT_PX[0] + 3.0, ROOT_PX[1] - 3.0), fp, FAR, bend if far_bend is None else far_bend, turn=turn)
    near = Image.new("RGBA", far.size, (0, 0, 0, 0))
    wing(ImageDraw.Draw(near), (ROOT_PX[0] + 0.5, ROOT_PX[1] + 0.5), pose, NEAR, bend)
    f1 = wp.outline(wp.down(far), FAR["out"])
    n1 = wp.outline(wp.down(near), NEAR["out"])
    out = f1.copy()
    out.alpha_composite(n1)
    out.putpixel(ROOT_PX, wp.rgb(NEAR["edge"]))  # the root is always a wing pixel (it sits on the back socket)
    return out


def build() -> tuple[list[str], list[Image.Image]]:
    names: list[str] = []
    cells: list[Image.Image] = []
    for i, p in enumerate(FLAP):
        prev = FLAP[(i - 1) % len(FLAP)]
        far_pose = lerp(p, prev, 1.0)  # the far wing is one drawing behind the near wing in the stroke
        cells.append(cell(p, bend_for(i), far_pose, bend_for(i - 1) * 0.9, p["n"]))
        names.append(p["n"])
    for g in GLIDES:
        cells.append(cell(g, 4.0, None, None, g["n"]))
        names.append(g["n"])
    for k, p in SPECIAL.items():
        cells.append(cell(p, 0.0, None, None, k))
        names.append(k)
    return names, cells


def tip_travel(cells: list[Image.Image]) -> float:
    """Largest distance between the farthest opaque pixel (from the root) of any two flap drawings: the wing tip's travel."""
    tips: list[tuple[float, float]] = []
    for im in cells[: len(FLAP)]:
        px = im.load()
        best = (0.0, 0.0, -1.0)
        for y in range(im.size[1]):
            for x in range(im.size[0]):
                if px[x, y][3]:
                    dd = (x - ROOT_PX[0]) ** 2 + (y - ROOT_PX[1]) ** 2
                    if dd > best[2]:
                        best = (float(x), float(y), dd)
        tips.append((best[0], best[1]))
    return max(math.dist(a, b) for a in tips for b in tips)


def main() -> int:
    names, cells = build()
    strip = Image.new("RGBA", (CELL[0] * len(cells), CELL[1]), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        strip.paste(c, (i * CELL[0], 0))
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    strip.save(OUT_PNG)
    idx = {n: i for i, n in enumerate(names)}
    data = {
        "about": "Run 36 K (tools/r36/k_wings.py): Seraph Wings redrawn big: 10 flap drawings with a 130 degree stroke, 2 wide glide drawings, fold, sweep; the near wing's root pixel is `root` in every cell, pinned to the back socket",
        "png": "res://assets/gear_r36/seraph_wings_pale_r36.png",
        "cell": list(CELL), "root": list(ROOT_PX), "socket_offset": [-3, 10], "poses": names,
        "cells": {"rise": idx["top"], "spread": idx["glideA"], "land": idx["r1"], "dash": idx["sweep"], "fold": idx["fold"], "glide": idx["glideA"]},
        "bob": BOB,
        "anims": {
            "flap": {"frames": [idx[p["n"]] for p in FLAP], "holds": HOLDS, "loop": True},
            "glide": {"frames": [idx["glideA"], idx["glideB"]], "holds": [24, 24], "loop": True},
            "fold": {"frames": [idx["fold"]], "holds": [1], "loop": True},
        },
        "tip_travel_px": round(tip_travel(cells), 1),
    }
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, indent=1)
    sc = 3
    os.makedirs(PROOF, exist_ok=True)
    cols = 7
    rows = (len(cells) + cols - 1) // cols
    cw, ch = CELL[0] * sc // 2 + 4, CELL[1] * sc // 2 + 4
    # the cells at 3x would be 312 x 384: too tall for a sheet of 14; draw them at 3x in two rows of 7 (the image viewer shrinks it)
    sheet = Image.new("RGBA", (cols * (CELL[0] * sc + 6), rows * (CELL[1] * sc + 18)), (30, 30, 36, 255))
    dr = ImageDraw.Draw(sheet)
    for i, c in enumerate(cells):
        bg = Image.new("RGBA", CELL, (62, 44, 40, 255))
        bg.alpha_composite(c)
        x = (i % cols) * (CELL[0] * sc + 6)
        y = (i // cols) * (CELL[1] * sc + 18)
        dr.text((x + 2, y + 2), names[i], fill=(230, 230, 230, 255))
        sheet.paste(bg.resize((CELL[0] * sc, CELL[1] * sc), Image.NEAREST), (x, y + 14))
    sheet.save(os.path.join(PROOF, "wings_cells_3x.png"))
    print("cells", len(cells), "tip travel px", data["tip_travel_px"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
