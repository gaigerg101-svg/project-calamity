#!/usr/bin/env python3
"""The Veinwyrm's body sheets (Run 03, block B4): bone plates, amber crystal, umber. Drawn offline at 16 aim angles (nothing rotates at runtime).

Every pixel is decided in the worm's local frame (u along the travel, v across it, dorsal = up-ish on screen), so a rotation is a new
drawing, never a resample. Master-palette colours only, alpha 0 or 255. Light from the top left.

  assets/approved/bosses/worm/worm_seg.png    16 columns (angle index i = i * 22.5 deg, clockwise on screen, 0 = right) x 3 rows: normal, dark, crystal
  assets/approved/bosses/worm/worm_head.png   16 x 5 rows: normal closed, normal open, dark closed, dark open, crystal (lit overlay)
  assets/approved/bosses/worm/worm_tail.png   16 x 3 rows: normal, dark, crystal
  assets/approved/bosses/worm/worm_meta.json  cell sizes, angles, rows
  proofs/r3/b4/worm_sheets.png                the contact sheet (x2 for looking only)

The lit state is a separate overlay (the crystal pixels only) that the game draws on top with an HDR modulate: the crystal is the only glow.
Run: python tools/boss_art/worm_art.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / "assets" / "approved" / "bosses" / "worm"
PROOF = ROOT / "proofs" / "r3" / "b4"

N_ANG = 16
SEG = 32
HEAD = 48
TAIL = 32


def rgb(h: str) -> tuple[int, int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255


BONE_HI = rgb("#f8f2e0")   # white
BONE = rgb("#b8a58a")      # bone_tan
SHADE = rgb("#9c6a42")     # leather_tan
DEEP = rgb("#6b4230")      # leather_mid
INK = rgb("#3b221f")       # leather_dark (the outline: warm, not purple)
DARK_BONE = rgb("#9c6a42")
DARK_SHADE = rgb("#6b4230")
DARK_DEEP = rgb("#3b221f")
DARK_HI = rgb("#b8a58a")
AMB_MID = rgb("#bf5700")   # umbra_2
AMB_LO = rgb("#8a4410")    # ichor_1
AMB_TIP = rgb("#e8823a")   # umbra_3
HOT = rgb("#ffc934")       # ichor_3
CORE = rgb("#fff08a")      # ichor_4
DEAD_A = rgb("#6b4230")
DEAD_B = rgb("#3b221f")
THROAT = rgb("#e08a14")    # ichor_2
TOOTH = rgb("#f8f2e0")
NIGHT = rgb("#1a1526")

LIGHT = (-0.62, -0.78)  # the light comes from the top left (screen x, y)


def local_axes(i: int) -> tuple[float, float, float, float]:
    """Unit vector of travel (ux, uy) and the dorsal unit vector (vx, vy), which points up on the screen."""
    a = math.radians(i * 360.0 / N_ANG)
    ux, uy = math.cos(a), math.sin(a)
    vx, vy = uy, -ux  # left normal
    if vy > 0.001 or (abs(vy) <= 0.001 and vx > 0):
        vx, vy = -vx, -vy
    return ux, uy, vx, vy


def to_local(px: float, py: float, i: int) -> tuple[float, float]:
    ux, uy, vx, vy = local_axes(i)
    return px * ux + py * uy, px * vx + py * vy


def shade_of(px: float, py: float, rx: float, ry: float, i: int, dark: bool) -> tuple[int, int, int, int]:
    """Bone tone of a body pixel from where it sits on the (rounded) plate: top left lit, bottom right shaded."""
    u, v = to_local(px, py, i)
    ux, uy, vx, vy = local_axes(i)
    nu, nv = u / max(rx, 0.1), v / max(ry, 0.1)
    nx = nu * ux + nv * vx
    ny = nu * uy + nv * vy
    ln = math.hypot(nx, ny) or 1.0
    s = (nx * LIGHT[0] + ny * LIGHT[1]) / ln * min(1.0, math.hypot(nu, nv) * 1.1)
    if dark:
        return DARK_HI if s > 0.55 else (DARK_BONE if s > -0.15 else (DARK_SHADE if s > -0.6 else DARK_DEEP))
    return BONE_HI if s > 0.72 else (BONE if s > -0.12 else (SHADE if s > -0.58 else DEEP))


def superellipse(u: float, v: float, a: float, b: float, n: float = 2.6) -> bool:
    return (abs(u) / a) ** n + (abs(v) / b) ** n <= 1.0


def outline(img: Image.Image) -> None:
    px = img.load()
    w, h = img.size
    edge = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3]:
                    edge.append((x, y))
                    break
    for x, y in edge:
        px[x, y] = INK


def crystal(cu: float, v0: float, v1: float, w0: float, u: float, v: float) -> int:
    """0 = outside; 1 = left facet, 2 = right facet, 3 = tip of a spike centred at u = cu, base at v0, tip at v1, half-width w0 at the base."""
    if v < v0 or v > v1:
        return 0
    k = (v - v0) / (v1 - v0)
    hw = w0 * (1.0 - k)
    if abs(u - cu) > hw + 0.01:
        return 0
    if k > 0.72:
        return 3
    return 1 if u < cu else 2


def crystal_colour(sp: int, over: bool, dark: bool) -> tuple[int, int, int, int]:
    if over:
        return CORE if sp == 3 else (HOT if sp == 1 else AMB_TIP)
    if dark:
        return DEAD_B if sp == 3 else DEAD_A
    return AMB_TIP if sp == 3 else (AMB_MID if sp == 1 else AMB_LO)


def draw_cell(kind: str, i: int, size: int, state: str, mouth: str = "closed") -> Image.Image:
    """state: normal | dark | crystal (the lit overlay: crystal pixels only). kind: seg | head | tail."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    c = size / 2.0
    dark = state == "dark"
    over = state == "crystal"
    if kind == "seg":
        a, b = 7.0, 11.0
        spikes = [(0.0, b - 2.0, b + 5.5, 2.6)]
    elif kind == "head":
        a, b = 15.0, 11.5
        spikes = [(-5.0, b - 3.0, b + 5.0, 2.4), (1.0, b - 2.0, b + 3.5, 1.9)]
    else:
        a, b = 11.0, 8.0
        spikes = [(-3.0, b - 5.0, b + 3.0, 2.0)]
    for y in range(size):
        for x in range(size):
            fx, fy = x + 0.5 - c, y + 0.5 - c
            u, v = to_local(fx, fy, i)
            if kind == "seg":
                body = superellipse(u, v, a, b)
            elif kind == "head":
                if u > 0:
                    front = a * (1.0 - 0.36 * (abs(v) / b) ** 2)
                    body = u <= front and abs(v) <= b * (1.0 - 0.22 * (u / a) ** 2)
                else:
                    body = superellipse(u, v, a, b, 2.4)
            else:  # the tail: joined to the body in front (u > 0), tapering to a point behind (u < 0)
                if u >= 0:
                    body = u <= a * 0.55 and abs(v) <= b * (1 - 0.35 * (u / (a * 0.55)) ** 2)
                else:
                    t = -u / (a * 1.25)
                    body = t <= 1.0 and abs(v) <= b * (1.0 - t) ** 0.9 + 0.2
            sp = 0
            for (cu, v0, v1, w0) in spikes:
                s = crystal(cu, v0, v1, w0, u, v)
                if s:
                    sp = s
                    break
            if sp:
                px[x, y] = crystal_colour(sp, over, dark)
                continue
            if not body or over:
                continue
            col = shade_of(fx, fy, a, b, i, dark)
            if kind == "seg" and abs(abs(u) - (a - 2.2)) < 0.5:
                col = DARK_DEEP if dark else DEEP
            if kind == "seg" and abs(v) < 1.0 and abs(u) < a - 3.0:
                col = DARK_HI if dark else (BONE_HI if col == BONE else col)
            if kind == "head":
                col = head_detail(col, u, v, dark)
            if kind == "tail" and abs(u - 2.0) < 0.5:
                col = DARK_DEEP if dark else DEEP
            px[x, y] = col
    if not over:
        outline(img)
        if kind == "head":
            head_mouth(img, i, size, mouth, dark)
    return img


def head_detail(col, u, v, dark):
    # the eye: a small amber square high on the skull (dorsal side), a brow ridge over it
    if 3.0 <= u <= 5.0 and 3.5 <= v <= 5.0:
        return DEAD_B if dark else HOT
    if 2.0 <= u <= 6.0 and 5.0 < v <= 5.9:
        return DARK_DEEP if dark else DEEP
    return col


def head_mouth(img: Image.Image, i: int, size: int, mouth: str, dark: bool) -> None:
    """The maw: a dark wedge cut into the front. Closed: a thin seam with teeth ticks. Open: the jaws part, the throat glows, fangs."""
    px = img.load()
    c = size / 2.0
    for y in range(size):
        for x in range(size):
            if not px[x, y][3]:
                continue
            u, v = to_local(x + 0.5 - c, y + 0.5 - c, i)
            if u < 3.5:
                continue
            k = (u - 3.5) / 11.0
            if mouth == "closed":
                if abs(v + 1.5) < 0.55:
                    px[x, y] = INK
                elif abs(v + 1.5) < 1.6 and int(u) % 3 == 0 and u > 6:
                    px[x, y] = DARK_HI if dark else TOOTH
            else:
                gap = 1.0 + 6.2 * min(1.0, k * 1.35)
                if abs(v + 1.2) < gap and u < 14.8:
                    inner = abs(v + 1.2) < gap - 1.1
                    px[x, y] = (DARK_DEEP if dark else (THROAT if k < 0.45 else NIGHT)) if inner else INK
                elif abs(v + 1.2) < gap + 1.2 and int(u) % 3 == 0 and u > 5:
                    px[x, y] = DARK_HI if dark else TOOTH


def sheet(kind: str, size: int, rows: list[tuple[str, str]]) -> Image.Image:
    im = Image.new("RGBA", (size * N_ANG, size * len(rows)), (0, 0, 0, 0))
    for r, (state, mouth) in enumerate(rows):
        for i in range(N_ANG):
            im.paste(draw_cell(kind, i, size, state, mouth), (i * size, r * size))
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    seg = sheet("seg", SEG, [("normal", ""), ("dark", ""), ("crystal", "")])
    head = sheet("head", HEAD, [("normal", "closed"), ("normal", "open"), ("dark", "closed"), ("dark", "open"), ("crystal", "")])
    tail = sheet("tail", TAIL, [("normal", ""), ("dark", ""), ("crystal", "")])
    seg.save(OUT / "worm_seg.png")
    head.save(OUT / "worm_head.png")
    tail.save(OUT / "worm_tail.png")
    meta = {
        "angles": N_ANG, "angle_step_deg": 360.0 / N_ANG,
        "seg": {"cell": SEG, "rows": ["normal", "dark", "crystal"], "radius": 11},
        "head": {"cell": HEAD, "rows": ["normal_closed", "normal_open", "dark_closed", "dark_open", "crystal"], "radius": 13},
        "tail": {"cell": TAIL, "rows": ["normal", "dark", "crystal"], "radius": 8},
        "note": "angle index i = i * 22.5 deg clockwise on screen, 0 = pointing right; dorsal side is up on the screen; the crystal row is drawn over the body with an HDR modulate when a segment is lit",
    }
    (OUT / "worm_meta.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    bed = (46, 39, 66, 255)
    parts = [seg, head, tail]
    w = max(p.width for p in parts)
    h = sum(p.height for p in parts)
    cs = Image.new("RGBA", (w, h), bed)
    y = 0
    for p in parts:
        cs.alpha_composite(p, (0, y))
        y += p.height
    cs = cs.resize((cs.width * 2, cs.height * 2), Image.NEAREST)
    cs.save(PROOF / "worm_sheets.png")
    print("wrote", OUT, "and", PROOF / "worm_sheets.png")


if __name__ == "__main__":
    main()
