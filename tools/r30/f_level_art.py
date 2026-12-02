"""Run 30 F item 2: the Forest-as-a-level's three pictures, all from our own pixels (no generation; the brief: reuse before you generate).
  art/arenas/forest/r30_pit.png    the dash gap in screen 4: the ground band cut away (ragged lips, hanging roots, a dark fall) as an
                                   overlay over the play strip, so F2 WORLD > R30 FOREST LEVEL OFF shows the unbroken ground again
  art/arenas/forest/r30_snag.png   the secret's perch in screen 3: a snapped trunk from our painted mid trunk (as the Crows' snags), its
                                   jagged top at the ledge's height, standing on the walk line; its vein left lit (the lure, seen early)
  art/arenas/forest/r30_shrine.png the first Ichor shrine: the stump shrine piece (gen:forest_props_0) graded to the Forest, seated 2 px
                                   into the ground, a 2-row contact shadow baked under it; r30_shrine_emit.png its veins (lit once Ichor is his)
Every picture passes through tools/r30/f_grade.py's grade (the Forest's blacks). Positions live in game/world/forest/forest_level.gd.
  python tools/r30/f_level_art.py
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r28"))
sys.path.insert(0, str(ROOT / "tools" / "r30"))
import w_forest as F  # noqa: E402
import f_grade as G  # noqa: E402

A = ROOT / "art" / "arenas" / "forest"
PIT_W = 190  ## the gap (world 2600..2790): wider than his longest jump, inside a dash-jump
PIT_X0 = 2600
PIT_PAD = 10  ## the lips drawn past the gap's edges
SNAG_TOP = 44  ## world y of the secret ledge (the snag's top)
SNAG_W = 60
SHADOW = np.array((12.0, 22.0, 27.0))


def save(a: np.ndarray, p: Path, y0: int = 0) -> None:
    a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    a[a[..., 3] == 0, :3] = 0
    a[..., :3] = G.grade(a[..., :3], G.row_weight(a.shape[0], y0))
    a[a[..., 3] == 0, :3] = 0
    Image.fromarray(a, "RGBA").save(p)


def pit() -> None:
    """Local x 0 = PIT_PAD px before the gap; rows from 16 px above the walk line to the strip's foot (y 320-16 .. 360)."""
    w = PIT_W + 2 * PIT_PAD
    h = 56
    r = F.rng(3031)
    a = np.zeros((h, w, 4), dtype=np.float32)
    top = 16  # the walk line's row
    band = np.array(Image.open(A / "s4_play_r30.png").convert("RGBA")).astype(np.float32)  # the ground band itself (the pit's back wall)
    bx0 = int(F.CHUNK_X[4])
    for x in range(w):
        inside = PIT_PAD <= x < PIT_PAD + PIT_W
        if inside:
            wx = int(PIT_X0) - PIT_PAD + x - bx0
            for y in range(top - 2, h):  # the trench: the far wall is the band, dropped 7 px and darkened in 3 steps, the gap's lip a black line
                d = y - top
                src = band[min(band.shape[0] - 1, F.FR + max(0, d - 7)), wx, :3]
                k = 0.0 if d < 2 else (0.42 if d < 14 else (0.3 if d < 28 else 0.18))
                a[y, x, :3] = F.rgb("070e15") * (1.0 - k) + src * k if k > 0.0 else F.rgb("070e15")
                a[y, x, 3] = 255
        else:  # the lips: the ground's own top crumbling toward the gap
            d = (PIT_PAD - x) if x < PIT_PAD else (x - (PIT_PAD + PIT_W - 1))
            eat = int(r.integers(0, 3)) + max(0, 4 - d)
            for y in range(top - 2, top + eat):
                a[y, x, :3] = F.rgb("12242f")
                a[y, x, 3] = 255
    for side in (PIT_PAD, PIT_PAD + PIT_W - 1):  # the lips' faces: bark-dark earth with a lit edge, 3-5 px into the gap
        for y in range(top - 1, h - 6):
            depth = int(3 + 2 * np.sin(y / 3.0) + r.integers(0, 2))
            for k in range(depth):
                xx = side + k if side == PIT_PAD else side - k
                a[y, xx, :3] = F.rgb("193340") if k == 0 else F.rgb("1c120f")
                a[y, xx, 3] = 255
    for _ in range(14):  # roots hanging into the fall from both lips, 1 px wide, some 2
        x = PIT_PAD + int(r.integers(2, 18)) if r.random() < 0.5 else PIT_PAD + PIT_W - int(r.integers(2, 18))
        ln = int(r.integers(6, 30))
        for y in range(top, min(h, top + ln)):
            xx = x + int(np.sin((y + x) / 4.0))
            a[y, xx, :3] = F.rgb("2c1a18")
            a[y, xx, 3] = 255
    save(a, A / "r30_pit.png", 304)


def snag() -> None:
    pa = np.asarray(Image.open(F.GEN / "forest_paint_mid.png").convert("RGBA")).astype(np.float32).copy()
    pa[..., 3] = np.where(pa[..., 3] >= 128, 255, 0)
    f_ = pa[..., :3]
    lm = 0.2126 * f_[..., 0] + 0.7152 * f_[..., 1] + 0.0722 * f_[..., 2]
    pa[(lm > 40) & (np.abs(f_[..., 0] - f_[..., 1]) < 34) & (f_[..., 2] >= f_[..., 1] - 16) & (np.arange(pa.shape[0])[:, None] > 200), 3] = 0
    hgt = F.FLOOR + 6 - SNAG_TOP
    col0 = 240  # the painted vein trunk's densest columns (its vein left lit: the lure)
    s = pa[338 - min(hgt, 338):338, col0:col0 + SNAG_W].copy()
    r = F.rng(3032)
    for xx in range(s.shape[1]):  # snapped: a jagged top
        s[:int(r.integers(0, 5)), xx, 3] = 0
    for y in range(s.shape[0]):
        s[y, :int(r.integers(0, 5)), 3] = 0
        s[y, s.shape[1] - int(r.integers(0, 5)):, 3] = 0
    s[:4, 6:SNAG_W - 6, :3] = s[:4, 6:SNAG_W - 6, :3] * 0.5 + F.rgb("3b666a") * 0.5  # the flat break, moss on it (the ledge he lands on)
    s[:4, 6:SNAG_W - 6, 3] = 255
    save(s, A / "r30_snag.png", 44)


def shrine() -> None:
    p = F.gen("forest_props_0")
    bh = min(8, p.shape[0])  # the generator's own steps: no pale slab under it
    fb = p[-bh:, :, :3]
    pale = (fb[..., 1] > 95) & (fb[..., 1] >= fb[..., 0]) & (p[-bh:, :, 3] > 0)
    p[-bh:, :, 3][pale] = 0
    ys, _ = np.nonzero(p[..., 3])
    p = p[:ys.max() + 1].copy()
    v = F.veins(p)
    p[..., :3] *= 0.86
    h, w = p.shape[:2]
    out = np.zeros((h + 2, w + 6, 4), dtype=np.float32)
    xs = np.nonzero(p[..., 3].max(axis=0))[0]
    for y in (h, h + 1):  # the contact shadow: 2 rows, the foot's width + 2 px each side, under the walk line
        for x in range(xs.min() + 1, xs.max() + 6):
            out[y, x, :3] = SHADOW
            out[y, x, 3] = 255
    sub = out[:h, 3:3 + w]
    m = p[..., 3] > 0
    sub[m] = p[m]
    save(out, A / "r30_shrine.png", 267)
    e = np.zeros_like(out)
    ev = np.zeros((h, w), dtype=bool)
    ev[:] = v & m
    e[:h, 3:3 + w][ev] = p[ev]
    e[..., 3] = np.where(e[..., 3] > 0, 255, 0)
    Image.fromarray(np.clip(np.round(e), 0, 255).astype(np.uint8), "RGBA").save(A / "r30_shrine_emit.png")
    print(f"shrine {out.shape[1]}x{out.shape[0]} (vein px {int(ev.sum())})")


if __name__ == "__main__":
    pit()
    snag()
    shrine()
    print("F LEVEL ART ok")
