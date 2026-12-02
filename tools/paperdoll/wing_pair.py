"""Run 09 B2 (GG after playing b2: "wing animation needs to be animated like a wing"): a drawn wing PAIR for the back socket, side view.

Each wing is a bone chain (shoulder -> elbow -> wrist) with drawn feathers: 5 primaries fanning from the wrist, 4 secondaries along the
forearm, a covert band over the bones. Every pose gives the bone angles, the fan and a feather BEND (the tips lag behind the stroke:
secondary motion). The near wing is drawn over the far wing (the far one darker, its root 2 px forward and 1 px up, turned a little).
Drawn at 8x as flat palette polygons, brought to 1x by the most frequent colour of each 8x8 block (like RotSprite), then a 1 px dark
outline: palette colours only, alpha 0/255, nothing scaled or rotated in the game.

Poses: flap = 5 drawings (up-stroke top spread high, down-stroke middle, down-stroke bottom spread low, recovery folding up, recovery high),
glide = spread wide nearly level with a slight droop, fold = tucked down his back to the knees.
Writes assets/approved/hero_pl/gear/seraph_wings.png + data/anim/hero_pl/gear/seraph_wings.json (same contract as before: cell, root,
anims, feather) and the 3x sheets proofs/r9/b2/wing_pair_cells.png and (with the hero) proofs/r9/b2/wing_pair_on_hero.png.
"""
from __future__ import annotations

import json
import math
import os

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_PNG = os.path.join(ROOT, "assets", "approved", "hero_pl", "gear", "seraph_wings.png")
OUT_JSON = os.path.join(ROOT, "data", "anim", "hero_pl", "gear", "seraph_wings.json")
PROOF = os.path.join(ROOT, "proofs", "r9", "b2")
S = 8  # supersampling
CELL = (60, 64)
ROOT_PX = (44, 30)  # the near wing's root pixel in every cell (room up / back / down)

# ichor ramp (art/palette.json): dark, mid, light, bright; outline = leather_dark
NEAR = {"fill": "#e08a14", "line": "#8a4410", "covert": "#ffc934", "edge": "#fff08a", "out": "#3b221f"}
FAR = {"fill": "#8a4410", "line": "#3b221f", "covert": "#e08a14", "edge": "#e08a14", "out": "#3b221f"}

# pose (session 3, the lead: "a wing, not a fan"): the leading-edge arm rises from the back socket (upper arm a, forearm f, hand h, in screen
# degrees: 180 = back, 270 = up), the feathers HANG from it at angle g (down and back), the longest at the tip; k = feather bend (secondary
# motion, + = tips turn clockwise); L = length scale
POSES = {
    "up_top":   dict(a=256, f=232, h=214, g=172, k=-12, L=1.0),   # top of the up-stroke: arm high, feathers trail back and a little up
    "down_mid": dict(a=214, f=198, h=186, g=120, k=14, L=1.0),    # pushing down: arm level-ish, feathers hang back and down
    "down_low": dict(a=166, f=154, h=146, g=96, k=16, L=1.0),    # bottom of the down-stroke: arm low, feathers swept down
    "rec_low":  dict(a=222, f=168, h=150, g=104, k=-6, L=0.85),   # recovery: elbow up, hand down, feathers folded in
    "rec_high": dict(a=246, f=206, h=184, g=132, k=-10, L=0.92),  # recovery: lifting, half open
    "glide":    dict(a=208, f=200, h=194, g=128, k=6, L=1.05),    # held: raised ~25 degrees up and back, feathers hanging a little
    "fold":     dict(a=108, f=98, h=94, g=94, k=0, L=0.78),       # tucked down his back
}
FLAP = ["up_top", "down_mid", "down_low", "rec_low", "rec_high"]


def rgb(h: str) -> tuple:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def pt(o: tuple, ang: float, ln: float) -> tuple:
    r = math.radians(ang)
    return (o[0] + math.cos(r) * ln, o[1] + math.sin(r) * ln)


def feather(d: ImageDraw.ImageDraw, base: tuple, ang: float, ln: float, w0: float, bend: float, col: dict, tip_edge: bool) -> None:
    """A feather: a tapered quill, bent along its length by `bend` degrees, filled, with a dark shaft line and a bright tip."""
    n = 6
    pts_l, pts_r, spine = [], [], []
    for i in range(n + 1):
        t = i / n
        a = ang + bend * t * t
        p = pt(base, ang, ln * t) if i == 0 else pt(spine[-1], a, ln / n)
        spine.append(p)
    for i, p in enumerate(spine):
        t = i / n
        w = w0 * (1.0 - 0.75 * t) if t < 0.92 else w0 * 0.15
        a = ang + bend * t * t
        pts_l.append(pt(p, a - 90, w / 2))
        pts_r.append(pt(p, a + 90, w / 2))
    poly = [(x * S, y * S) for x, y in pts_l + pts_r[::-1]]
    d.polygon(poly, fill=rgb(col["fill"]))
    d.line([(x * S, y * S) for x, y in spine[: n - 1]], fill=rgb(col["line"]), width=S)
    if tip_edge:
        d.line([(x * S, y * S) for x, y in spine[n - 2:]], fill=rgb(col["edge"]), width=S)
    # the leading (upper) edge in the bright colour: one pixel along the left side
    d.line([(x * S, y * S) for x, y in pts_l[1:n]], fill=rgb(col["edge"]) if tip_edge else rgb(col["covert"]), width=S)


def wing(d: ImageDraw.ImageDraw, root: tuple, pose: dict, col: dict, turn: float = 0.0) -> None:
    L = pose["L"]
    a, f, h, g, k = pose["a"] + turn, pose["f"] + turn, pose["h"] + turn, pose["g"] + turn, pose["k"]
    elbow = pt(root, a, 8 * L)
    wrist = pt(elbow, f, 10 * L)
    tip = pt(wrist, h, 6 * L)
    arm = [root, elbow, wrist, tip]
    # feathers hang from the arm, spaced along elbow -> tip, longest at the tip (drawn inner to outer, so the outer ones lie on top)
    n = 7
    for i in range(n):
        u = i / (n - 1)
        if u < 0.55:
            q = u / 0.55
            b = (elbow[0] + (wrist[0] - elbow[0]) * q, elbow[1] + (wrist[1] - elbow[1]) * q)
        else:
            q = (u - 0.55) / 0.45
            b = (wrist[0] + (tip[0] - wrist[0]) * q, wrist[1] + (tip[1] - wrist[1]) * q)
        ln = (7 + 12 * u) * L
        ang = g - 18 * (1 - u) + 10 * u  # inner feathers lie closer to the body, the primaries reach out
        feather(d, b, ang, ln, 2.6, k * (0.4 + 0.6 * u), col, u > 0.5)
    # coverts under the arm, then the arm itself: a 2 px leading edge in the brightest colour
    band = [pt(root, a + 90, 2.4), pt(elbow, f + 90, 2.6), pt(wrist, h + 90, 2.0), tip, pt(wrist, h - 90, 0.6), pt(elbow, f - 90, 0.6), pt(root, a - 90, 0.8)]
    d.polygon([(x * S, y * S) for x, y in band], fill=rgb(col["covert"]))
    d.line([(x * S, y * S) for x, y in arm], fill=rgb(col["edge"]), width=2 * S, joint="curve")


def lerp_pose(p: dict, q: dict, t: float) -> dict:
    return {k: p[k] + (q[k] - p[k]) * t for k in p}


def down(big: Image.Image, share: float = 0.4) -> Image.Image:
    """8x -> 1x: the most frequent opaque colour of every 8x8 block (a block is opaque when `share` of it is)."""
    W, H = big.size[0] // S, big.size[1] // S
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bp, op = big.load(), out.load()
    for y in range(H):
        for x in range(W):
            cnt: dict = {}
            n = 0
            for yy in range(y * S, y * S + S):
                for xx in range(x * S, x * S + S):
                    c = bp[xx, yy]
                    if c[3]:
                        n += 1
                        cnt[c] = cnt.get(c, 0) + 1
            if n >= share * S * S:
                op[x, y] = max(cnt.items(), key=lambda kv: kv[1])[0]
    return out


def outline(im: Image.Image, col: str) -> Image.Image:
    out = im.copy()
    p, o = im.load(), out.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if p[x, y][3]:
                continue
            if any(0 <= x + dx < w and 0 <= y + dy < h and p[x + dx, y + dy][3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                o[x, y] = rgb(col)
    return out


def cell(pose_name: str) -> Image.Image:
    pose = POSES[pose_name]
    far_pose = pose
    if pose_name in FLAP:  # the far wing lags a little behind in the stroke (secondary motion)
        prev = FLAP[(FLAP.index(pose_name) - 1) % len(FLAP)]
        far_pose = lerp_pose(pose, POSES[prev], 0.35)
    far = Image.new("RGBA", (CELL[0] * S, CELL[1] * S), (0, 0, 0, 0))
    if pose_name == "fold":  # folded: the far wing tucks in right behind the near one (it would show between his legs)
        wing(ImageDraw.Draw(far), (ROOT_PX[0] + 1.5, ROOT_PX[1] - 3.5), far_pose, FAR, turn=6.0)
    else:  # higher (behind his head line) and a little forward: the other shoulder
        wing(ImageDraw.Draw(far), (ROOT_PX[0] + 3.5, ROOT_PX[1] - 5.5), far_pose, FAR, turn=8.0 if pose_name == "glide" else 0.0)
    near = Image.new("RGBA", far.size, (0, 0, 0, 0))
    wing(ImageDraw.Draw(near), (ROOT_PX[0] + 0.5, ROOT_PX[1] + 0.5), pose, NEAR)
    f1 = outline(down(far), FAR["out"])
    n1 = outline(down(near), NEAR["out"])
    out = f1.copy()
    out.alpha_composite(n1)
    out.putpixel(ROOT_PX, rgb(NEAR["edge"]))  # the root is always a wing pixel (it sits on the back socket)
    return out


def main() -> int:
    names = FLAP + ["glide", "fold"]
    cells = [cell(n) for n in names]
    feather_cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
    fb = Image.new("RGBA", (CELL[0] * S, CELL[1] * S), (0, 0, 0, 0))
    feather(ImageDraw.Draw(fb), (2.0, 1.0), 80, 7, 3.0, 10, NEAR, True)
    feather_cell.alpha_composite(outline(down(fb), NEAR["out"]))
    cells.append(feather_cell)
    strip = Image.new("RGBA", (CELL[0] * len(cells), CELL[1]), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        strip.paste(c, (i * CELL[0], 0))
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    strip.save(OUT_PNG)
    data = {
        "about": "Run 09 B2 (tools/paperdoll/wing_pair.py): Seraph Wings, a drawn side-view pair (far wing darker behind the near wing); the near wing's root pixel is `root` in every cell, pinned to the back socket behind his body",
        "png": "res://assets/approved/hero_pl/gear/seraph_wings.png",
        "cell": list(CELL), "root": list(ROOT_PX), "poses": names + ["feather"],
        "feather": {"cell": len(cells) - 1, "rect": [0, 0, 8, 10]},
        "anims": {
            "flap": {"frames": list(range(len(FLAP))), "holds": [2] * len(FLAP), "loop": True},
            "glide": {"frames": [names.index("glide")], "holds": [1], "loop": True},
            "fold": {"frames": [names.index("fold")], "holds": [1], "loop": True},
        },
    }
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, indent=1)
    sc = 3
    out = Image.new("RGBA", (len(cells) * (CELL[0] * sc + 6), CELL[1] * sc + 18), (30, 30, 36, 255))
    dr = ImageDraw.Draw(out)
    for i, c in enumerate(cells):
        bg = Image.new("RGBA", CELL, (96, 112, 96, 255))
        bg.alpha_composite(c)
        x = i * (CELL[0] * sc + 6)
        dr.text((x, 2), (names + ["feather"])[i], fill=(230, 230, 230, 255))
        out.paste(bg.resize((CELL[0] * sc, CELL[1] * sc), Image.NEAREST), (x, 16))
    os.makedirs(PROOF, exist_ok=True)
    out.save(os.path.join(PROOF, "wing_pair_cells.png"))
    for n, c in zip(names, cells):
        bb = c.getbbox()
        print("%-9s %2d x %2d px, top %+d px from the root" % (n, bb[2] - bb[0], bb[3] - bb[1], bb[1] - ROOT_PX[1]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
