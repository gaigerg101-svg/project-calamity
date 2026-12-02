#!/usr/bin/env python3
"""The Veinwyrm, rebuilt (Run 04B, lane C, session 1): a real head with jaws and an eye, gold Ichor veins, amber crystal crests, tapered
bone-plate segments that overlap into one body. Palette: bone_tan, white, leather_*, umbra_*, ichor_*, night (the mouth) only.

KEY POSES FIRST: each part is drawn ONCE, facing right with the back (dorsal) side up, at native size, from polygons in the part's own frame
(u along the body, v up). The head has five key poses (closed, open, bite with its smear, roar, hurt). Then every drawing is baked to 32 angles
with RotSprite (tools/boss_art/rotsprite.py): nothing rotates in the game. On the left half of the circle the drawing is mirrored first, so the
back stays UP and the light stays on top (a worm that rolled over would look wrong). Angle k = k * 11.25 degrees clockwise on the screen, 0 = right.

  assets/approved/bosses/worm/worm_seg.png    32 columns x 18 rows: size class 0..5 (neck to tail) x (normal, dark, crystal overlay), cell 32
  assets/approved/bosses/worm/worm_head.png   32 columns x 15 rows: pose (closed, open, bite, roar, hurt) x (normal, dark, crystal overlay), cell 64
  assets/approved/bosses/worm/worm_tail.png   32 columns x 3 rows: normal, dark, crystal overlay, cell 32
  assets/approved/bosses/worm/worm_meta.json  cells, rows, the eye / mouth / tail-tip offsets per pose and angle (px from the cell centre)
  proofs/r4b/bosses_worm/worm_sheets.png      the contact sheets (x2 for looking only), worm_assembled.png a worm on an S curve (x3)
Run: python tools/boss_art/worm_art2.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from rotsprite import rotsprite  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / "assets" / "approved" / "bosses" / "worm"
PROOF = ROOT / "proofs" / "r4b" / "bosses_worm"

N_ANG = 32
SEG, HEAD, TAIL = 32, 64, 32
SEG_R = [9.0, 8.5, 7.5, 6.5, 5.5, 4.5]  # half-height of the size classes, neck to tail
SEG_L = 7.0  # half-length of a plate
POSES = ["closed", "open", "bite", "roar", "hurt"]


def rgb(h: str) -> tuple[int, int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255


WHITE = rgb("#f8f2e0")
BONE = rgb("#b8a58a")
TAN = rgb("#9c6a42")
MID = rgb("#6b4230")
INK = rgb("#3b221f")
NIGHT = rgb("#1a1526")
UMB2, UMB3, UMB4 = rgb("#bf5700"), rgb("#e8823a"), rgb("#ffc890")
ICH1, ICH2, ICH3, ICH4 = rgb("#8a4410"), rgb("#e08a14"), rgb("#ffc934"), rgb("#fff08a")
CLEAR = (0, 0, 0, 0)
DARK_MAP = {WHITE: BONE, BONE: TAN, TAN: MID, MID: INK, UMB2: MID, UMB3: TAN, UMB4: BONE, ICH1: MID, ICH2: TAN, ICH3: BONE, ICH4: TAN}


class Cell:
    """A square drawing surface in the part's local frame: u right, v up, origin at the cell centre (pixel centres at half units)."""

    def __init__(self, n: int):
        self.n = n
        ys, xs = np.mgrid[0:n, 0:n]
        self.U = xs + 0.5 - n / 2.0
        self.V = n / 2.0 - (ys + 0.5)
        self.px = np.zeros((n, n, 4), dtype=np.uint8)
        self.glow = np.zeros((n, n, 4), dtype=np.uint8)  # the crystal overlay: pixels that light up

    def poly(self, pts: list[tuple[float, float]]) -> np.ndarray:
        """Boolean mask of the pixel centres inside the polygon (ray casting)."""
        inside = np.zeros(self.U.shape, dtype=bool)
        n = len(pts)
        for i in range(n):
            x1, y1 = pts[i]
            x2, y2 = pts[(i + 1) % n]
            if y1 == y2:
                continue
            cond = (y1 > self.V) != (y2 > self.V)
            xi = x1 + (self.V - y1) * (x2 - x1) / (y2 - y1)
            inside ^= cond & (self.U < xi)
        return inside

    def fill(self, mask: np.ndarray, col: tuple[int, int, int, int], glow: tuple[int, int, int, int] | None = None) -> None:
        self.px[mask] = col
        if glow is not None:
            self.glow[mask] = glow
        else:
            self.glow[mask] = CLEAR

    def shaded(self, mask: np.ndarray, cols: list[tuple[int, int, int, int]], cuts: list[float]) -> None:
        """Fill a mask with a top-lit gradient decided column by column: cols[0] on top, then down; cuts are the t thresholds (1 = top, 0 = bottom)."""
        for x in range(self.n):
            col = mask[:, x]
            if not col.any():
                continue
            ys = np.nonzero(col)[0]
            y0, y1 = ys.min(), ys.max()
            span = max(1, y1 - y0)
            for y in ys:
                t = 1.0 - (y - y0) / span
                k = 0
                while k < len(cuts) and t < cuts[k]:
                    k += 1
                self.px[y, x] = cols[k]
                self.glow[y, x] = CLEAR

    def line(self, pts: list[tuple[float, float]], col: tuple[int, int, int, int], within: np.ndarray | None = None, glow: tuple[int, int, int, int] | None = None, r: float = 0.62) -> None:
        for (x1, y1), (x2, y2) in zip(pts[:-1], pts[1:]):
            dx, dy = x2 - x1, y2 - y1
            l2 = dx * dx + dy * dy or 1.0
            t = np.clip(((self.U - x1) * dx + (self.V - y1) * dy) / l2, 0.0, 1.0)
            d = np.hypot(self.U - (x1 + t * dx), self.V - (y1 + t * dy))
            m = d < r
            if within is not None:
                m &= within
            self.px[m] = col
            self.glow[m] = glow if glow is not None else col

    def spike(self, bu: float, bv: float, tu: float, tv: float, hw: float, tip: bool = True) -> None:
        """An amber crystal: a thin triangle from a base (centre bu, bv, half width hw) to a tip; left facet dark, right facet light, bright tip."""
        ax, ay = tu - bu, tv - bv
        ln = math.hypot(ax, ay) or 1.0
        nx, ny = -ay / ln, ax / ln
        pts = [(bu + nx * hw, bv + ny * hw), (tu, tv), (bu - nx * hw, bv - ny * hw)]
        m = self.poly(pts)
        rel = (self.U - bu) * nx + (self.V - bv) * ny
        along = ((self.U - bu) * ax + (self.V - bv) * ay) / (ln * ln)
        self.px[m & (rel >= 0)] = UMB2
        self.px[m & (rel < 0)] = UMB3
        self.glow[m & (rel >= 0)] = ICH3
        self.glow[m & (rel < 0)] = ICH4
        if tip:
            top = m & (along > 0.72)
            self.px[top] = UMB4
            self.glow[top] = ICH4

    def outline(self) -> None:
        a = self.px[..., 3] > 0
        pad = np.pad(a, 1)
        edge = ~a & (pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:])
        self.px[edge] = INK
        self.glow[edge] = CLEAR


# ---------------------------------------------------------------------------------------------------------------------- segment
def draw_segment(r: float) -> Cell:
    c = Cell(SEG)
    prof = r * (1.0 - 0.2 * (np.abs(c.U) / SEG_L) ** 3)
    body = (np.abs(c.U) <= SEG_L) & (np.abs(c.V) <= prof)
    c.shaded(body, [WHITE, BONE, TAN, MID], [0.86, 0.5, 0.18])
    # the plate edges: a dark seam at the back (it overlaps the plate behind), a lit bevel at the front, a belly stripe
    c.fill(body & (c.U < -SEG_L + 1.0), INK)
    c.fill(body & (c.U >= SEG_L - 1.0) & (c.V > -r * 0.3), WHITE)
    c.fill(body & (c.U >= -SEG_L + 1.0) & (c.U < -SEG_L + 2.0) & (c.V < r * 0.2), MID)
    c.fill(body & (c.V < -r * 0.62) & (c.U > -SEG_L + 2.0), MID)
    # the Ichor vein along the back, and the amber crystal crest
    vy = r * 0.42
    c.line([(-SEG_L + 2.5, vy), (-2.0, vy + 0.3), (SEG_L - 2.5, vy)], ICH2, within=body, glow=ICH3)
    c.fill(body & (np.abs(c.U) < 0.6) & (np.abs(c.V - vy) < 0.8), ICH3, ICH4)
    c.spike(0.0, r - 1.5, -1.0, r + 4.0 + (r - 5.0) * 0.25, 2.0 + (r - 5.0) * 0.1)
    c.outline()
    return c


def draw_tail() -> Cell:
    c = Cell(TAIL)
    r = SEG_R[-1]
    prof = np.where(c.U >= 0.0, r * (1.0 - 0.2 * (np.abs(c.U) / SEG_L) ** 3), r * np.clip(1.0 - (np.abs(np.minimum(c.U, 0.0)) / 15.0) ** 0.85, 0.0, 1.0))
    body = (c.U <= SEG_L) & (c.U >= -15.0) & (np.abs(c.V) <= prof + 0.2)
    c.shaded(body, [WHITE, BONE, TAN, MID], [0.86, 0.5, 0.18])
    c.fill(body & (c.U < -SEG_L + 1.0) & (c.U > -SEG_L - 0.5) & (np.abs(c.V) < 4.0), INK)
    c.line([(-9.0, 0.6), (-2.0, 2.0), (4.5, 2.0)], ICH2, within=body, glow=ICH3)
    c.spike(1.0, r - 1.2, 0.0, r + 4.0, 2.0)
    c.spike(-9.5, 0.8, -15.0, 1.6, 1.4)  # the stinger: a crystal tip
    c.outline()
    return c


# ---------------------------------------------------------------------------------------------------------------------- head
def rot_about(p: tuple[float, float], o: tuple[float, float], deg: float) -> tuple[float, float]:
    """Rotate p about o by `deg` degrees counter-clockwise in (u, v) space (v up)."""
    a = math.radians(deg)
    du, dv = p[0] - o[0], p[1] - o[1]
    return o[0] + du * math.cos(a) - dv * math.sin(a), o[1] + du * math.sin(a) + dv * math.cos(a)


HINGE = (-5.0, -3.0)
NECK = (-12.0, 0.0)
SKULL = [(-14, 1.5), (-13.5, 6), (-10.5, 10.5), (-5, 13), (1, 13.5), (6, 12), (11, 9.5), (15, 6.5), (19, 3.5), (20, 1), (19, -0.5), (14, -1), (8, -1.5), (2, -2), (-4, -2.5), (-10, -2.5), (-14, -1)]
JAW = [(-12, -2), (-10, -6.5), (-4, -9), (4, -8.5), (11, -6.5), (16, -3.5), (18.5, -1.2), (14, -1.4), (8, -2.0), (2, -2.5), (-4, -3.0), (-10, -3.0)]
UPPER_EDGE = [(-6.0, -2.2), (2.0, -2.0), (8.0, -1.5), (14.0, -1.0), (19.0, -0.5)]
LOWER_EDGE = [(-6.0, -3.2), (2.0, -2.6), (8.0, -2.1), (14.0, -1.6), (18.0, -1.3)]
POSE = {  # jaw opening (degrees), head tilt (degrees, + = nose up), smear, eye
    "closed": (0.0, 0.0, False, "open"),
    "open": (34.0, 4.0, False, "open"),
    "bite": (9.0, -6.0, True, "narrow"),
    "roar": (50.0, 16.0, False, "wide"),
    "hurt": (14.0, -12.0, False, "squint"),
}


def draw_head(pose: str) -> tuple[Cell, dict]:
    alpha, tilt, smear, eye = POSE[pose]
    c = Cell(HEAD)

    def T(p: tuple[float, float]) -> tuple[float, float]:  # the whole head tilts about the neck
        return rot_about(p, NECK, tilt)

    def jaw_pt(p: tuple[float, float]) -> tuple[float, float]:  # the lower jaw swings down about the hinge
        a = math.radians(alpha)
        du, dv = p[0] - HINGE[0], p[1] - HINGE[1]
        return T((HINGE[0] + du * math.cos(a) + dv * math.sin(a), HINGE[1] - du * math.sin(a) + dv * math.cos(a)))

    skull = [T(p) for p in SKULL]
    jaw = [jaw_pt(p) for p in JAW]
    skull_m = c.poly(skull)
    jaw_m = c.poly(jaw)
    if alpha > 3.0:  # the inside of the mouth: dark, with the throat glowing near the hinge
        inner = c.poly([T(p) for p in UPPER_EDGE] + [jaw_pt(p) for p in reversed(LOWER_EDGE)] + [T((-8.0, -2.4))])
        c.fill(inner, NIGHT)
        throat = inner & (np.hypot(c.U - T((-4.5, -3.2))[0], c.V - T((-4.5, -3.2))[1]) < 5.0 + alpha * 0.1)
        c.fill(throat, ICH2, ICH3)
        c.fill(throat & (np.hypot(c.U - T((-5.5, -3.0))[0], c.V - T((-5.5, -3.0))[1]) < 2.4), ICH3, ICH4)
    c.shaded(jaw_m, [BONE, TAN, MID], [0.7, 0.3])
    # lower teeth point up from the jaw's top edge (they swing with it), upper teeth hang from the skull
    for tu in (14.0, 9.5, 5.0):
        tri = [jaw_pt((tu - 1.4, -1.5)), jaw_pt((tu + 1.4, -1.5)), jaw_pt((tu + 0.2, 2.2))]
        c.fill(c.poly(tri) & ~skull_m, WHITE)
    c.shaded(skull_m, [WHITE, BONE, TAN, MID], [0.86, 0.5, 0.16])
    for tu in (16.0, 11.5, 7.0, 2.5):
        tri = [T((tu - 1.5, -0.8)), T((tu + 1.5, -0.8)), T((tu + 0.3, -4.4 if alpha > 3.0 else -3.0))]
        c.fill(c.poly(tri) & ~skull_m & ~c.poly(jaw), WHITE)
    c.fill(c.poly([T(p) for p in ((-3.5, 7.0), (7.5, 9.6), (7.5, 8.6), (-3.5, 6.0))]) & skull_m, MID)  # the brow ridge
    # veins: a gold line over the cheek into the eye, and one along the jaw
    cheek = [T(p) for p in ((-12.5, 3.0), (-8.0, 6.0), (-3.5, 7.8), (0.5, 7.0))]
    c.line(cheek, ICH2, within=skull_m, glow=ICH3)
    c.line([jaw_pt(p) for p in ((-9.0, -5.0), (-2.0, -6.3), (6.0, -5.4))], ICH2, within=jaw_m, glow=ICH3)
    # the eye (at u 6, v 6.5): a socket, a gold eye with a pupil slit; the pose changes it
    ex, ey = T((6.0, 6.2))
    sock = skull_m & (np.hypot(c.U - ex, c.V - ey) < 3.6)
    c.fill(sock, MID)
    if eye == "open":
        c.fill(skull_m & (np.abs(c.U - ex) <= 2.1) & (np.abs(c.V - ey) <= 1.6), ICH3, ICH4)
        c.fill(skull_m & (np.abs(c.U - ex) < 0.6) & (np.abs(c.V - ey) <= 1.6), INK, ICH3)
        c.fill(skull_m & (np.abs(c.U - (ex - 1.2)) < 0.6) & (np.abs(c.V - (ey + 1.0)) < 0.6), ICH4, ICH4)
    elif eye == "wide":
        c.fill(skull_m & (np.abs(c.U - ex) <= 2.6) & (np.abs(c.V - ey) <= 2.2), ICH4, ICH4)
        c.fill(skull_m & (np.abs(c.U - ex) < 0.6) & (np.abs(c.V - ey) <= 2.2), INK, ICH3)
    elif eye == "narrow":
        c.fill(skull_m & (np.abs(c.U - ex) <= 2.1) & (np.abs(c.V - ey) <= 0.6), ICH3, ICH4)
        c.fill(skull_m & (np.abs(c.U - ex) < 0.6) & (np.abs(c.V - ey) <= 0.6), INK, ICH3)
    else:  # squint (hurt): the eye is shut, a dark line with a gold seam under it
        c.fill(skull_m & (np.abs(c.U - ex) <= 2.1) & (np.abs(c.V - ey) <= 0.6), INK)
        c.fill(skull_m & (np.abs(c.U - ex) <= 1.1) & (np.abs(c.V - (ey - 1.2)) <= 0.6), ICH2, ICH3)
    # the crest: three amber crystals at the back of the skull
    for (bu, bv, tu, tv, hw) in ((-9.5, 10.0, -13.5, 16.5, 2.0), (-5.0, 12.4, -7.5, 19.0, 2.3), (-0.5, 13.0, -2.0, 19.0, 1.9)):
        b, t = T((bu, bv)), T((tu, tv))
        c.spike(b[0], b[1], t[0], t[1], hw)
    if smear:  # the bite's smear: a pale crescent swept ahead of the jaws (drawn pixels, ordered dither on the outside)
        hx, hy = T(HINGE)
        d = np.hypot(c.U - hx, c.V - hy)
        ang = np.degrees(np.arctan2(c.V - hy, c.U - hx)) - tilt
        outer = 22.5 + 5.0 * np.clip(1.0 - ((ang + 20.0) / 26.0) ** 2, 0.0, 1.0)  # a crescent: thick in the middle, thin at the ends
        band = (d >= 22.5) & (d < outer) & (ang > -46.0) & (ang < 6.0)
        c.fill(band & (d < outer - 1.8), WHITE)
        dither = ((np.indices(c.U.shape).sum(axis=0)) % 2 == 0)
        c.fill(band & (d >= outer - 1.8) & dither, BONE)
        c.glow[c.px[..., 3] == 0] = CLEAR
    c.outline()
    pts = {"eye": T((6.0, 6.2)), "mouth": jaw_pt((16.0, -1.4)) if alpha > 3.0 else T((19.0, 0.5)), "throat": T((-3.0, -3.0))}
    return c, pts


# ---------------------------------------------------------------------------------------------------------------------- baking
def recolour_dark(px: np.ndarray) -> np.ndarray:
    out = px.copy()
    for src, dst in DARK_MAP.items():
        m = np.all(px == np.array(src, dtype=np.uint8), axis=-1)
        out[m] = dst
    return out


def overlay(c: Cell) -> np.ndarray:
    """The lit overlay: only pixels that glow (crystal, veins, the eye), nothing else."""
    out = c.glow.copy()
    out[c.px[..., 3] == 0] = 0
    return out


def bake(img_arr: np.ndarray, k: int) -> Image.Image:
    """The drawing (facing right, back up) at angle k of 32: mirrored first on the left half, then RotSprite."""
    th = k * 360.0 / N_ANG
    left = math.cos(math.radians(th)) < -1e-6
    arr = img_arr[:, ::-1] if left else img_arr
    phi = th - 180.0 if left else th
    im = Image.fromarray(np.ascontiguousarray(arr), "RGBA")
    return rotsprite(im, phi) if abs(phi) > 1e-6 else im


def to_world(pt: tuple[float, float], k: int) -> list[int]:
    """Where a point (u, v) of the base drawing ends up for angle k: pixels from the cell centre (x right, y down), rounded."""
    th = k * 360.0 / N_ANG
    left = math.cos(math.radians(th)) < -1e-6
    u, v = pt
    x, y = (-u if left else u), -v
    phi = math.radians(th - 180.0 if left else th)
    rx, ry = x * math.cos(phi) - y * math.sin(phi), x * math.sin(phi) + y * math.cos(phi)
    return [int(round(rx)), int(round(ry))]


def sheet(rows: list[np.ndarray], n: int) -> Image.Image:
    im = Image.new("RGBA", (n * N_ANG, n * len(rows)), CLEAR)
    for r, arr in enumerate(rows):
        for k in range(N_ANG):
            im.paste(bake(arr, k), (k * n, r * n))
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    seg_rows: list[np.ndarray] = []
    for r in SEG_R:
        c = draw_segment(r)
        seg_rows += [c.px, recolour_dark(c.px), overlay(c)]
    tc = draw_tail()
    tail_rows = [tc.px, recolour_dark(tc.px), overlay(tc)]
    head_rows: list[np.ndarray] = []
    pts: dict[str, dict] = {}
    for name in POSES:
        c, p = draw_head(name)
        head_rows += [c.px, recolour_dark(c.px), overlay(c)]
        pts[name] = {key: [to_world(v, k) for k in range(N_ANG)] for key, v in p.items()}
    seg, head, tail = sheet(seg_rows, SEG), sheet(head_rows, HEAD), sheet(tail_rows, TAIL)
    # the pixel lint allows 320 px of height per sheet: one file per state (normal, dark, glow overlay), one row per size class / pose
    for fname, full, n, per in (("worm_seg", seg, SEG, len(SEG_R)), ("worm_head", head, HEAD, len(POSES))):
        for st, suffix in enumerate(("", "_dark", "_glow")):
            part = Image.new("RGBA", (full.width, n * per), CLEAR)
            for r in range(per):
                part.paste(full.crop((0, (r * 3 + st) * n, full.width, (r * 3 + st) * n + n)), (0, r * n))
            part.save(OUT / f"{fname}{suffix}.png")
    tail.save(OUT / "worm_tail.png")
    meta = {
        "angles": N_ANG, "angle_step_deg": 360.0 / N_ANG,
        "seg": {"cell": SEG, "classes": len(SEG_R), "radius": SEG_R, "states": ["normal", "dark", "crystal"], "plate_half_length": SEG_L},
        "head": {"cell": HEAD, "poses": POSES, "states": ["normal", "dark", "crystal"], "radius": 13},
        "tail": {"cell": TAIL, "states": ["normal", "dark", "crystal"], "radius": 5},
        "points": pts,
        "note": "angle k = k * 11.25 deg clockwise on screen, 0 = right; the back is always up (the left half is mirrored before it is rotated); files worm_seg / _dark / _glow with one row per size class, worm_head / _dark / _glow with one row per pose, worm_tail rows normal, dark, glow; the crystal row is drawn over the body with an HDR modulate when lit; points = px offsets from the cell centre per angle",
    }
    (OUT / "worm_meta.json").write_text(json.dumps(meta), encoding="utf-8")
    bed = (46, 39, 66, 255)
    cs = Image.new("RGBA", (head.width, seg.height + head.height + tail.height + 8), bed)
    cs.alpha_composite(seg, (0, 0))
    cs.alpha_composite(head, (0, seg.height + 4))
    cs.alpha_composite(tail, (0, seg.height + head.height + 8))
    cs.resize((cs.width * 2 // 2, cs.height * 2 // 2), Image.NEAREST).save(PROOF / "worm_sheets.png")
    assemble(seg, head, tail, pts)
    print("wrote", OUT, "and", PROOF)


def assemble(seg: Image.Image, head: Image.Image, tail: Image.Image, pts: dict) -> None:
    """A preview: a worm on an S curve, built the way the game draws it (tail first, head last), x3 for looking."""
    W, H = 360, 150
    im = Image.new("RGBA", (W, H), (46, 39, 66, 255))
    n_seg = 12
    spacing = 10.0
    path = []
    for i in range(0, 2200):
        t = i * 0.1
        path.append((260.0 - t * 1.0, 75.0 + 24.0 * math.sin(t / 18.0)))
    pos = []
    acc, j = 0.0, 0
    targets = [k * spacing for k in range(n_seg + 2)]
    for tg in targets:
        while j < len(path) - 1 and acc + math.dist(path[j], path[j + 1]) < tg:
            acc += math.dist(path[j], path[j + 1])
            j += 1
        pos.append(path[j])

    def angle_of(i: int) -> int:
        a = pos[i - 1] if i > 0 else (pos[0][0] + (pos[0][0] - pos[1][0]), pos[0][1] + (pos[0][1] - pos[1][1]))
        b = pos[i] if i > 0 else pos[0]
        if i == 0:
            a, b = pos[0], pos[1]
            d = (a[0] - b[0], a[1] - b[1])
        else:
            d = (pos[i - 1][0] - pos[i][0], pos[i - 1][1] - pos[i][1])
        return int(round(math.degrees(math.atan2(d[1], d[0])) / (360.0 / N_ANG))) % N_ANG

    for k in range(n_seg + 1, -1, -1):
        x, y = int(round(pos[k][0])), int(round(pos[k][1]))
        a = angle_of(k)
        if k == 0:
            cell = head.crop((a * HEAD, 3 * 3 * 0 * HEAD + 1 * 3 * HEAD, a * HEAD + HEAD, 1 * 3 * HEAD + HEAD))  # the open pose
            im.alpha_composite(cell, (x - HEAD // 2, y - HEAD // 2))
        elif k == n_seg + 1:
            cell = tail.crop((a * TAIL, 0, a * TAIL + TAIL, TAIL))
            im.alpha_composite(cell, (x - TAIL // 2, y - TAIL // 2))
        else:
            cls = min(len(SEG_R) - 1, int((k - 1) * len(SEG_R) / n_seg))
            cell = seg.crop((a * SEG, cls * 3 * SEG, a * SEG + SEG, cls * 3 * SEG + SEG))
            im.alpha_composite(cell, (x - SEG // 2, y - SEG // 2))
            if k in (3, 7):  # a lit segment, as a glow overlay on top
                ov = seg.crop((a * SEG, (cls * 3 + 2) * SEG, a * SEG + SEG, (cls * 3 + 2) * SEG + SEG))
                im.alpha_composite(ov, (x - SEG // 2, y - SEG // 2))
    im.resize((W * 3, H * 3), Image.NEAREST).save(PROOF / "worm_assembled.png")


if __name__ == "__main__":
    main()
