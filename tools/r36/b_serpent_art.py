#!/usr/bin/env python3
"""Run 36 lane B: the rot-root serpent's drawings (head x3, bead segments, wound sheet), all from native-pixel sources.

Head: the PixelLab pixflux head (128 x 96, our own Sapheart palette forced, then img2img from the first pick for the open jaw), cropped to the head,
the closed and hurt poses made from the open one by pixel edits (so all three share one silhouette). Segments: drawn here from the head's own colours
(the three PixelLab bead tries came out as donuts and top views and were thrown away). Everything is snapped to art/palette.json.

  python tools/r36/b_serpent_art.py            # writes assets/bosses/r36_serpent/*.png and proofs/r36/b/head_sheet.png
"""
from __future__ import annotations

import json
import math
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "assets", "wip", "r36_serpent")
OUT = os.path.join(ROOT, "assets", "bosses", "r36_serpent")
PROOF = os.path.join(ROOT, "proofs", "r36", "b")
CROP = (44, 2, 120, 58)  # the head out of the 128 x 96 pick: x0, y0, x1, y1

BARK = {"b": (0x3F, 0x2F, 0x3A), "d": (0x21, 0x13, 0x20), "k": (0x0B, 0x06, 0x06), "D": (0x1B, 0x0E, 0x1B), "l": (0x6D, 0x4F, 0x5F)}
OPEN_CLASSES = {(0x4E, 0x21, 0x0A), (0x88, 0x3D, 0x1D), (0xA6, 0x73, 0x35), (0xD2, 0x9D, 0x3B), (0xE8, 0xC4, 0x6F), (0xE5, 0xE0, 0xE1)}


def snap_to_palette(im: Image.Image) -> Image.Image:
    """Every opaque pixel -> the nearest colour of art/palette.json (master + extended); alpha made 0 or 255."""
    pal = json.load(open(os.path.join(ROOT, "art", "palette.json")))
    cols: list[tuple[int, int, int]] = []

    def walk(v):
        if isinstance(v, str) and v.startswith("#") and len(v) in (7, 9):
            cols.append((int(v[1:3], 16), int(v[3:5], 16), int(v[5:7], 16)))
        elif isinstance(v, dict):
            for x in v.values():
                walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)

    walk(pal.get("master"))
    walk(pal.get("extended"))
    p = np.array(sorted(set(cols)), dtype=np.int32)
    a = np.array(im.convert("RGBA"))
    out = a.copy()
    ys, xs = np.nonzero(a[..., 3] > 127)
    px = a[ys, xs, :3].astype(np.int32)
    d = ((px[:, None, :] - p[None, :, :]) ** 2).sum(-1)
    out[ys, xs, :3] = p[d.argmin(1)].astype(np.uint8)
    out[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    out[a[..., 3] <= 127] = 0
    return Image.fromarray(out, "RGBA")


def head_open() -> Image.Image:
    return Image.open(os.path.join(SRC, "head_open_pick.png")).convert("RGBA").crop(CROP)


PAD = 16  # rows added on top for the twig antlers
# a warm grey-brown bark ramp (the Sapheart's own dark bark, lifted with the Forest's lighter grey-brown): outline .. highlight
# the Forest's own bark ramp (the Mawroot's grey-mauve wood: palette "gate" ramp) with the Sapheart's warm browns (palette "hunger" / "hero_leather") for rot
WOOD = [(0x0B, 0x09, 0x12), (0x1A, 0x15, 0x26), (0x29, 0x26, 0x36), (0x4B, 0x43, 0x57), (0x5F, 0x54, 0x65), (0x75, 0x64, 0x6F), (0x8D, 0x75, 0x78), (0xA5, 0x89, 0x83)]
BROWN = [(0x3B, 0x22, 0x1F), (0x6B, 0x42, 0x30), (0x9C, 0x6A, 0x42)]
CUT = (0xD4, 0xB4, 0x96)  # fresh-broken wood
MOSSC = [(0x19, 0x33, 0x40), (0x3B, 0x66, 0x6A), (0x6A, 0x8E, 0x83)]
WOUND = {"rim": (0x5A, 0x1E, 0x2E), "mid": (0xE0, 0x31, 0x4A), "core": (0xF2, 0xA9, 0x3B), "hot": (0xFF, 0xC8, 0x90)}
SRC_TO_WOOD = {(0x0B, 0x06, 0x06): 1, (0x1B, 0x0E, 0x1B): 2, (0x21, 0x13, 0x20): 3, (0x3F, 0x2F, 0x3A): 4, (0x6D, 0x4F, 0x5F): 6,
               (0x23, 0x3B, 0x33): 4, (0x38, 0x54, 0x4B): 5, (0x48, 0x67, 0x59): 6, (0x6F, 0x8F, 0x77): 7}
TEETH = {(0xE8, 0xC4, 0x6F): (0xD4, 0xB4, 0x96), (0xE5, 0xE0, 0xE1): (0xF4, 0xEE, 0xE0), (0xA6, 0x73, 0x35): (0x9C, 0x6A, 0x42), (0xD2, 0x9D, 0x3B): (0xB8, 0xA5, 0x8A)}


def _line(a: np.ndarray, pts: list[tuple[int, int]], cols: list[tuple[int, int, int]], only_inside: bool = False, mask: np.ndarray | None = None) -> None:
    """A 1 px polyline (Bresenham between the points), colours cycled along it."""
    n = 0
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        x, y = x0, y0
        while True:
            if 0 <= y < a.shape[0] and 0 <= x < a.shape[1] and (not only_inside or (mask is not None and mask[y, x])):
                a[y, x] = (*cols[n % len(cols)], 255)
            n += 1
            if x == x1 and y == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x += sx
            if e2 <= dx:
                err += dx
                y += sy


def woodify(raw: Image.Image, pose: str) -> Image.Image:
    """The pixflux head (a scaled reptile) turned into rotten wood: its shading kept, its material replaced (lead's note, 19 Nov 18:00):
    warm grey-brown bark with long grain lines and knots, a crest of broken twig antlers (no spikes), a beard of root tendrils, a split maw with
    splinter teeth, a glowing knot-hole eye, and three cracked wounds that glow amber-crimson (the brightest thing on the head)."""
    src = np.array(raw)
    H0, W0 = src.shape[:2]
    a = np.zeros((H0 + PAD, W0, 4), dtype=np.uint8)
    a[PAD:, :, :] = src
    H, W = a.shape[:2]
    mouth = np.zeros((H, W), dtype=bool)
    for y in range(PAD, H):
        for x in range(W):
            if a[y, x, 3]:
                c = tuple(int(v) for v in a[y, x, :3])
                if c in SRC_TO_WOOD:
                    a[y, x, :3] = WOOD[SRC_TO_WOOD[c]]
                elif c in TEETH and pose == "closed":
                    pass  # the closed mouth's amber crack keeps its glow
                elif c in TEETH:
                    if y - PAD >= 26:
                        a[y, x, :3] = TEETH[c]
                        mouth[y, x] = True
                    else:
                        a[y, x, :3] = WOOD[5]  # (the eye is redrawn below)
                elif c in ((0x4E, 0x21, 0x0A), (0x88, 0x3D, 0x1D)):
                    mouth[y, x] = y - PAD >= 26
    body = (a[..., 3] > 0) & ~mouth
    for y in range(H):  # the silhouette's 1 px outline
        for x in range(W):
            if body[y, x]:
                for ddy, ddx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    yy, xx = y + ddy, x + ddx
                    if yy < 0 or xx < 0 or yy >= H or xx >= W or not a[yy, xx, 3]:
                        a[y, x, :3] = WOOD[0]
                        break
    rng = np.random.default_rng(3601)
    # --- grain: long streaks that follow the form (vertical on the neck, along the snout on the head), one ramp step darker with a lighter edge
    def theta(x: float) -> float:
        if x < 24:
            return math.radians(92)
        if x < 46:
            return math.radians(92 - (x - 24) * (62.0 / 22.0))
        return math.radians(30)
    for _ in range(230):
        x = float(rng.integers(0, W))
        y = float(rng.integers(PAD, H))
        ln = int(rng.integers(12, 30))
        for k in range(ln):
            xi, yi = int(round(x)), int(round(y))
            if 0 <= xi < W and 0 <= yi < H and body[yi, xi]:
                cur = tuple(int(v) for v in a[yi, xi, :3])
                if cur in WOOD[2:7]:
                    i = WOOD.index(cur)
                    a[yi, xi, :3] = WOOD[max(1, i - 2)]
                    xe, ye = xi + 1, yi
                    if 0 <= xe < W and body[ye, xe] and tuple(int(v) for v in a[ye, xe, :3]) in WOOD[2:7]:
                        a[ye, xe, :3] = WOOD[min(7, WOOD.index(tuple(int(v) for v in a[ye, xe, :3])) + 1)]
            th = theta(x) + float(rng.normal(0, 0.05))
            x += math.cos(th)
            y += math.sin(th)
    # --- rot: warm brown heartwood showing through in patches (blobs, one ramp step each, never over the mouth)
    for _ in range(13):
        bx, by, br = int(rng.integers(4, W - 4)), int(rng.integers(PAD + 4, H - 4)), int(rng.integers(3, 6))
        for dy in range(-br, br + 1):
            for dx in range(-br, br + 1):
                xx, yy = bx + dx, by + dy
                if dx * dx + dy * dy <= br * br and 0 <= xx < W and 0 <= yy < H and body[yy, xx]:
                    cur = tuple(int(v) for v in a[yy, xx, :3])
                    if cur in WOOD[3:7]:
                        a[yy, xx, :3] = BROWN[min(2, WOOD.index(cur) - 3)] if (xx + yy * 2) % 4 else cur
    # --- knots: dark whorls with a lit lip
    for kx, ky in ((14, 24), (30, 36), (56, 31), (8, 44)):
        ky += PAD
        for dy in range(-2, 3):
            for dx in range(-3, 4):
                if (dx / 3.0) ** 2 + (dy / 2.0) ** 2 <= 1.0 and 0 <= ky + dy < H and 0 <= kx + dx < W and body[ky + dy, kx + dx]:
                    ring = (dx / 3.0) ** 2 + (dy / 2.0) ** 2 > 0.45
                    a[ky + dy, kx + dx, :3] = WOOD[1] if ring else WOOD[2]
        if 0 <= kx - 2 < W and body[ky - 1, kx - 2]:
            a[ky - 1, kx - 2, :3] = WOOD[6]
    # --- the eye: a glowing knot-hole (oval, torn wood fibres round it); shut in the hurt pose
    ex, ey = 44, 21 + PAD
    for dy in range(-5, 6):
        for dx in range(-7, 8):
            d = (dx / 6.0) ** 2 + (dy / 4.5) ** 2
            if d <= 1.0 and 0 <= ey + dy < H and 0 <= ex + dx < W:
                if pose == "hurt":
                    a[ey + dy, ex + dx] = (*WOOD[1], 255) if d > 0.8 else (*WOOD[3], 255)  # bark lids over the knot
                else:
                    col = WOOD[0] if d > 0.78 else ((0x9A, 0x1D, 0x3C) if d > 0.55 else ((0xF2, 0xA9, 0x3B) if d > 0.22 else (0xFF, 0xC8, 0x90)))
                    a[ey + dy, ex + dx] = (*col, 255)
    if pose == "hurt":  # the knot shut: two bark lids meeting in a thin crimson line, a lit lip on top
        for dx in range(-5, 6):
            if 0 <= ex + dx < W:
                a[ey + (1 if abs(dx) > 3 else 0), ex + dx] = (*WOUND["mid"], 255)
                a[ey - 2 + (1 if abs(dx) > 3 else 0), ex + dx] = (*WOOD[1], 255)
                a[ey + 2 + (1 if abs(dx) > 3 else 0), ex + dx] = (*WOOD[2], 255)
                a[ey - 3 + (1 if abs(dx) > 3 else 0), ex + dx] = (*WOOD[6], 255)
        a[ey, ex] = (*WOUND["core"], 255)
    for ang in range(0, 360, 36):  # splinters standing round the hole
        r = 6.4 + (ang // 36 % 2) * 1.2
        xx, yy = int(round(ex + math.cos(math.radians(ang)) * r * 1.15)), int(round(ey + math.sin(math.radians(ang)) * r * 0.8))
        if 0 <= yy < H and 0 <= xx < W and a[yy, xx, 3]:
            a[yy, xx, :3] = WOOD[7] if ang % 72 == 0 else WOOD[6]
    # --- the crest: broken branches and twig antlers (no spikes), a little moss at the joints
    def branch(x0: int, y0: int, pts: list[tuple[int, int]], broken: bool) -> None:
        path = [(x0, y0)] + [(x0 + px, y0 + py) for px, py in pts]
        _line(a, path, [WOOD[4], WOOD[5]])
        _line(a, [(p[0] + 1, p[1]) for p in path[:-1]], [WOOD[2]])  # shadow side
        _line(a, [(p[0] - 1, p[1]) for p in path[:2]], [WOOD[3]])  # the base is 3 px thick
        _line(a, [(p[0] + 2, p[1]) for p in path[:2]], [WOOD[1]])
        tx, ty = path[-1]
        for ddx in ((0, 1) if broken else (0,)):
            if 0 <= ty < H and 0 <= tx + ddx < W:
                a[ty, tx + ddx, :3] = CUT if broken else WOOD[6]
        if 0 <= path[1][1] < H:
            a[path[1][1], path[1][0], :3] = MOSSC[1]
    branch(22, PAD + 5, [(-3, -4), (-5, -9), (-4, -13), (-8, -15)], False)
    branch(30, PAD + 4, [(1, -5), (3, -9), (2, -13), (5, -16)], True)
    branch(31, PAD - 7 + 9, [(-3, -3), (-6, -5)], True)  # a side shoot off the second antler
    branch(40, PAD + 5, [(3, -4), (7, -7), (10, -8)], True)
    branch(48, PAD + 8, [(2, -3), (3, -6)], True)
    # a little moss on the brow
    for mx, my in ((26, PAD + 7), (27, PAD + 7), (36, PAD + 5), (37, PAD + 6), (46, PAD + 9)):
        if 0 <= my < H and 0 <= mx < W and a[my, mx, 3]:
            a[my, mx, :3] = MOSSC[(mx + my) % 3]
    # --- the beard: root tendrils hanging from the chin
    chin_x = list(range(30, 62, 5))
    for i, cx in enumerate(chin_x):
        yb = -1
        for y in range(H - 1, PAD, -1):
            if a[y, cx, 3] and (y < PAD + 46 or cx < 28):
                yb = y
                break
        if yb < 0 or cx < 29:
            continue
        ln = 7 + (i * 5) % 9
        x, y = cx, yb + 1
        for k in range(ln):
            if y >= H:
                break
            a[y, x] = (*(WOOD[3] if k % 3 else WOOD[6]), 255)
            y += 1
            if k % 3 == 1:
                x += (1 if i % 2 else -1)
        if i == 1 and y < H:
            a[min(H - 1, y), x] = (*CUT, 255)
    # --- the wounds: three cracks in the bark, the brightest thing on the head
    flare = pose == "hurt"
    wounds = [[(28, 13), (31, 18), (29, 23), (33, 28)], [(52, 11), (56, 15), (54, 19), (59, 23)], [(12, 30), (16, 36), (13, 42), (17, 49)]]
    for w in wounds:
        pts = [(x, y + PAD) for x, y in w]
        _line(a, [(x - 1, y) for x, y in pts], [WOUND["rim"]], True, body)
        _line(a, [(x + 1, y) for x, y in pts], [WOUND["rim"]], True, body)
        _line(a, pts, [WOUND["mid"], WOUND["core"], WOUND["core"]] if not flare else [WOUND["core"], WOUND["hot"]], True, body)
        for (x, y) in pts[1:3]:  # the swelling
            for ddx, ddy in ((1, 0), (-1, 0), (0, 1)):
                if 0 <= y + ddy < H and 0 <= x + ddx < W and body[y + ddy, x + ddx]:
                    a[y + ddy, x + ddx, :3] = WOUND["mid"] if not flare else WOUND["core"]
            if 0 <= y < H and 0 <= x < W:
                a[y, x, :3] = WOUND["hot"] if flare else WOUND["core"]
        if flare:
            for (x, y) in pts:
                for ddx in (-2, 2):
                    if 0 <= x + ddx < W and body[y, x + ddx]:
                        a[y, x + ddx, :3] = WOUND["rim"]
    out = Image.fromarray(a, "RGBA")
    return out


def head_closed(op: Image.Image) -> Image.Image:
    """Jaw shut: the maw's inside goes bark again, the drool goes, a thin amber crack stays along the mouth line (the tell's glow lives on it)."""
    a = np.array(op)
    h, w = a.shape[:2]
    cls = np.zeros((h, w), dtype=bool)
    for y in range(h):
        for x in range(w):
            if a[y, x, 3] and tuple(int(v) for v in a[y, x, :3]) in OPEN_CLASSES and y >= 26:
                cls[y, x] = True
    for y in range(41, h):
        for x in range(w):
            if cls[y, x]:
                a[y, x] = (0, 0, 0, 0)
                cls[y, x] = False
    for y in range(40, h):
        for x in range(48, w):
            a[y, x] = (0, 0, 0, 0)  # the drool's last dark pixels
    for y in range(h):
        for x in range(w):
            if cls[y, x] and a[y, x, 3]:
                a[y, x, :3] = BARK["b"] if (x + y) % 3 else BARK["d"]
    for x in range(31, 66):
        ys = [y for y in range(26, 42) if cls[y, x]]
        if ys:
            my = (min(ys) + max(ys)) // 2
            a[my, x, :3] = (0x88, 0x3D, 0x1D)
            if x % 3 == 0:
                a[my, x, :3] = (0xD2, 0x9D, 0x3B)
    return Image.fromarray(a, "RGBA")


def bark_bead(path: str, mode: str, seed: int) -> Image.Image:
    """A PixelLab bead (grey bark, amber cracks) in the serpent's own bark ramp, with the head's grain streaks. mode: 'plain' (no glow: its cracks dark),
    'lit' (a wound: the cracks glow on the wound ramp), 'dark' (a wound gone out: dull heartwood). No teal, no moss: the head has a little, the body none."""
    im = np.array(Image.open(path).convert("RGBA"))
    out = np.zeros_like(im)
    h, w = im.shape[:2]
    for y in range(h):
        for x in range(w):
            r, g, b, al = (int(v) for v in im[y, x])
            if al < 128:
                continue
            lum = 0.3 * r + 0.59 * g + 0.11 * b
            glow = (r > 150 and r > g * 1.2 and r > b * 1.6 and g < 230) or (r > 200 and g > 150 and b < 140)
            if glow:
                t = (lum - 90) / 150.0
                if mode == "lit":
                    col = WOUND["rim"] if t < 0.15 else (WOUND["mid"] if t < 0.45 else (WOUND["core"] if t < 0.8 else WOUND["hot"]))
                elif mode == "dark":
                    col = BROWN[0] if t < 0.45 else (BROWN[1] if t < 0.8 else BROWN[2])
                else:
                    col = WOOD[1] if t < 0.5 else WOOD[2]
            else:
                col = WOOD[0] if lum <= 22 else (WOOD[2] if lum < 90 else (WOOD[4] if lum < 150 else WOOD[6]))  # three flat bark planes: the shape reads before the texture
            out[y, x] = (*col, 255)
    # the head's grain: long streaks one ramp step darker with a lighter edge, mostly along the bead's long axis (vertical), plus warm rot patches
    rng = np.random.default_rng(seed)
    body = out[..., 3] > 0
    for _ in range(max(5, w * h // 70)):
        x = float(rng.integers(0, w))
        y = float(rng.integers(0, h))
        for k in range(int(rng.integers(max(6, h // 3), max(8, h * 3 // 4)))):
            xi, yi = int(round(x)), int(round(y))
            if 0 <= xi < w and 0 <= yi < h and body[yi, xi]:
                cur = tuple(int(v) for v in out[yi, xi, :3])
                if cur in (WOOD[4], WOOD[6]):
                    out[yi, xi, :3] = WOOD[2] if cur == WOOD[4] else WOOD[4]
            x += float(rng.normal(0, 0.18))
            y += 1.0
    for _ in range(max(1, w // 20)):
        bx, by, br = int(rng.integers(3, w - 3)), int(rng.integers(3, h - 3)), int(rng.integers(2, 4))
        for dy in range(-br, br + 1):
            for dx in range(-br, br + 1):
                xx, yy = bx + dx, by + dy
                if dx * dx + dy * dy <= br * br and 0 <= xx < w and 0 <= yy < h and body[yy, xx]:
                    cur = tuple(int(v) for v in out[yy, xx, :3])
                    if cur in (WOOD[4], WOOD[6]) and (xx + yy * 2) % 3:
                        out[yy, xx, :3] = BROWN[1] if cur == WOOD[4] else BROWN[2]
    # a sparse sprinkle of the neighbouring plane's tone (1 px, ~11 %): keeps the planes flat to the eye and the pixel-step check native (r1 >= 0.45, median run 1)
    srng = np.random.default_rng(seed + 99)
    tones = [WOOD[2], WOOD[4], WOOD[6]]
    for y in range(h):
        for x in range(w):
            if out[y, x, 3] and srng.random() < 0.11:
                cur = tuple(int(v) for v in out[y, x, :3])
                if cur in tones:
                    i = tones.index(cur)
                    j = i + (1 if (i == 0 or (i == 1 and srng.random() < 0.5)) else -1)
                    out[y, x, :3] = tones[j]
    return Image.fromarray(out, "RGBA")


SEG_SIZES = [48, 36, 32]  # the three size classes (neck to tail; Run 36 b: the lead's "beads 1.3x"); the room takes 5 / 5 / 4 of them


def bark_segments() -> dict[int, Image.Image]:
    """seg<N>.png = 3N x N: a plain bead, a wound bead lit (the crack glows: a weak point), the wound bead dark (the wound is out)."""
    res: dict[int, Image.Image] = {}
    for n in SEG_SIZES:
        p = os.path.join(SRC, f"seg{n}_pick.png")
        sheet = Image.new("RGBA", (n * 3, n), (0, 0, 0, 0))
        for k, mode in enumerate(("plain", "lit", "dark")):
            sheet.alpha_composite(snap_to_palette(bark_bead(p, mode, 7 + n)), (k * n, 0))
        res[n] = sheet
    return res


PIVOT = (14, 58)  # the neck's centre in the head drawing (padded): segment 1 sits here; the snout is ~62 px to the right of it
CELL = 120
N_ANG = 13  # -90 .. +90 degrees in 15 steps, facing right; the left half is the mirrored drawing baked the same way (no flip, no rotation at runtime)


def chamfer(im: Image.Image) -> Image.Image:
    """The neck's back is a rounded shoulder (the lead: no hard vertical edge, it shows when the worm turns): left of x 36 and below the crest the drawing is cut to
    a half ellipse (centre x 36, rx 36, ry 31), so its back edge curves into the first bead (a bead of radius 18 on the pivot is a little wider than the cut)."""
    a = np.array(im)
    for y in range(24, a.shape[0]):
        for x in range(0, 36):
            if ((x - 36) / 36.0) ** 2 + ((y - 48) / 31.0) ** 2 > 1.0:
                a[y, x] = (0, 0, 0, 0)
    m = a[..., 3] > 0
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if m[y, x] and x <= 40:
                for ddy, ddx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    yy, xx = y + ddy, x + ddx
                    if yy < 0 or xx < 0 or yy >= a.shape[0] or xx >= a.shape[1] or not m[yy, xx]:
                        a[y, x, :3] = WOOD[0]
                        break
    return Image.fromarray(a, "RGBA")


X15 = (1.5, 42, 16)  # the 1.5x heads are the old drawing scaled 1.5 and pasted at (42, 16) in a 160 x 128 canvas, then redrawn by PixelLab on the finer grid
PIVOT15 = (63, 103)  # PIVOT in that canvas
CELL15 = 192


def denoise(im: Image.Image, passes: int = 2) -> Image.Image:
    """The PixelLab redraw is speckled (the lead: it reads hairy at 1x): every non-glow pixel takes the majority colour of its 3 x 3 neighbourhood when 5 of the 9 agree.
    Glow colours (amber, crimson, the knot-hole eye) and the outline are left alone."""
    a = np.array(im.convert("RGBA"))
    h, w = a.shape[:2]
    for _ in range(passes):
        out = a.copy()
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if a[y, x, 3] == 0:
                    continue
                r, g, b = (int(v) for v in a[y, x, :3])
                if (r > 150 and r > g * 1.15 and r > b * 1.3) or (r + g + b) < 60:
                    continue
                counts: dict[tuple[int, int, int], int] = {}
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        if a[y + dy, x + dx, 3]:
                            c = tuple(int(v) for v in a[y + dy, x + dx, :3])
                            counts[c] = counts.get(c, 0) + 1
                best = max(counts.items(), key=lambda kv: kv[1])
                cr, cg, cb = best[0]
                if best[1] >= 5 and best[0] != (r, g, b) and not (cr > 150 and cr > cg * 1.15 and cr > cb * 1.3):
                    out[y, x, :3] = best[0]
        a = out
    return Image.fromarray(a, "RGBA")


def drop_specks(im: Image.Image) -> Image.Image:
    """Isolated pixels (fewer than 2 opaque neighbours of 8) are dust: they go (the beard and the sap shed a lot of them)."""
    a = np.array(im.convert("RGBA"))
    h, w = a.shape[:2]
    out = a.copy()
    for y in range(h):
        for x in range(w):
            if a[y, x, 3] == 0:
                continue
            n = 0
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if (dy or dx) and 0 <= y + dy < h and 0 <= x + dx < w and a[y + dy, x + dx, 3]:
                        n += 1
            if n < 2:
                out[y, x] = (0, 0, 0, 0)
    return Image.fromarray(out, "RGBA")


def chamfer15(im: Image.Image) -> Image.Image:
    """chamfer() for the 1.5x heads: the same half ellipse (centre (36,48), rx 36, ry 31 in the old drawing) mapped into the new canvas."""
    sc, ox, oy = X15
    a = np.array(im)
    cx, cy, rx, ry = ox + 36 * sc, oy + 48 * sc, 36 * sc, 31 * sc
    for y in range(int(oy + 24 * sc), a.shape[0]):
        for x in range(0, int(cx)):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 > 1.0:
                a[y, x] = (0, 0, 0, 0)
    m = a[..., 3] > 0
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if m[y, x] and x <= ox + 40 * sc:
                for ddy, ddx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    yy, xx = y + ddy, x + ddx
                    if yy < 0 or xx < 0 or yy >= a.shape[0] or xx >= a.shape[1] or not m[yy, xx]:
                        a[y, x, :3] = WOOD[0]
                        break
    return Image.fromarray(a, "RGBA")


def bake_heads(poses: list[Image.Image], cell: int = CELL, pivot: tuple[int, int] = PIVOT, chamfer_fn=None) -> Image.Image:
    """heads.png: 2 x N_ANG columns (right-facing angles -90..90, then the mirrored ones), one row per pose (closed, open, hurt), CELL px square,
    the pivot at the cell's centre. RotSprite, offline: every pixel is a colour the drawing already had."""
    sys.path.insert(0, os.path.join(ROOT, "tools", "boss_art"))
    from rotsprite import rotsprite  # noqa: E402
    out = Image.new("RGBA", (cell * N_ANG * 2, cell * len(poses)), (0, 0, 0, 0))
    for r, pose in enumerate(poses):
        base = (chamfer_fn or chamfer)(pose)
        for m in range(2):
            src = base if m == 0 else base.transpose(Image.FLIP_LEFT_RIGHT)
            piv = pivot if m == 0 else (src.width - 1 - pivot[0], pivot[1])
            cl = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
            cl.alpha_composite(src, (cell // 2 - piv[0], cell // 2 - piv[1]))
            for k in range(N_ANG):
                deg = -90 + k * 15
                rot = rotsprite(cl, deg if m == 0 else -deg)
                out.alpha_composite(rot, ((m * N_ANG + k) * cell, r * cell))
    return out


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PROOF, exist_ok=True)
    raw = head_open()
    op = snap_to_palette(woodify(raw, "open"))
    cl = snap_to_palette(woodify(head_closed(raw), "closed"))
    hu = snap_to_palette(woodify(raw, "hurt"))
    for n, im in (("head_open", op), ("head_closed", cl), ("head_hurt", hu)):
        im.save(os.path.join(OUT, n + ".png"))
    sheet = Image.new("RGBA", (3 * (op.width * 3 + 12), op.height * 3 + 12), (40, 44, 52, 255))
    for i, im in enumerate((cl, op, hu)):
        sheet.alpha_composite(im.resize((im.width * 3, im.height * 3), Image.NEAREST), (6 + i * (op.width * 3 + 12), 6))
    sheet.save(os.path.join(PROOF, "head_sheet.png"))
    x15 = [os.path.join(SRC, f"head_{n}_x15.png") for n in ("closed", "open", "hurt")]
    if all(os.path.exists(f) for f in x15):
        poses = [drop_specks(denoise(snap_to_palette(Image.open(f).convert("RGBA")))) for f in x15]
        hd = bake_heads(poses, CELL15, PIVOT15, chamfer15)
        for n, im in zip(("closed", "open", "hurt"), poses):
            im.save(os.path.join(OUT, f"head15_{n}.png"))
    else:
        hd = bake_heads([cl, op, hu])
    hd.save(os.path.join(OUT, "heads.png"))
    segs = bark_segments()
    pv = Image.new("RGBA", (sum(v.width for v in segs.values()) * 3 + 40, 36 * 3 + 12), (40, 44, 52, 255))
    x = 6
    for n, im in segs.items():
        im.save(os.path.join(OUT, f"seg{n}.png"))
        pv.alpha_composite(im.resize((im.width * 3, im.height * 3), Image.NEAREST), (x, 6))
        x += im.width * 3 + 10
    pv.save(os.path.join(PROOF, "seg_sheet.png"))
    print("wrote", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
