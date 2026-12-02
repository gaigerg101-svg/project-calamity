"""Run 57 lane D: the Iron Procession's rigid parts, cut ONCE from the in-context drawings and baked offline (RotSprite 8x by Scale2x, nearest,
alpha 0/255; the drawing's own colours). Coordinates: the boss's origin (the floor under the hull's centre), y up negative, facing right.

Sources (proofs/r57/d/batches/):
  * 07_roof/cand_71.png (drawn on the stand drawing, canvas origin (128, 188)): the turret (dome + lamp + barrel on a ring base), the mortar pod
    (three tube mouths), the exhaust stack, two low vent boxes;
  * the hull layer (rig parts/hull.png, cell origin (120, 172)): its wedge = the plate (glow states are recolours of the wedge's own pixels).
Moved to W's v2 places (docs/goal57/BOSS_DESIGN.md 2c71f92d1, section 1; as drawn: see BOSS_ART.md): the turret's ring to RING, the vents to the
roof's middle. The ring base, the stack and the vent boxes are FIXED to the hull: they are composited into the hull layer before the rig bakes (so
they tilt with it); the turret head, the pod, the stumps, the plate's glow, the vents' glow and the lower blade are OVERLAYS the rig player places
on each drawing's anchors (pre-rotated for the hull's tilt in ROT_STEPS).
python tools/r57d/parts57.py   -> proofs/r57/d/parts57/*.png (layers + a 3x look)"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
import bake52  # noqa: E402

B = ROOT / "tools/r57d/src"  # the kept candidates (copied out of proofs/: a merge drops sparse proofs from disk)
OUT = ROOT / "tools/r57d/src/parts57"
ROOF_SEED = "71"
CAN_O = (128, 188)  # the origin inside the 256 x 192 context canvas of batches 07+
RING_SEED = (-3, -130)  # the turret's ring pivot as drawn in seed 71
RING = (34, -130)  # where it stands now (W v2: the glacis; the flat roof ends at x ~55, so the base 13..55 sits on it)
TURRET_HEAD_BOX = (-24, -158, 34, -129)  # x0, y0, x1, y1 (inclusive-exclusive) in seed coords: dome, lamp, barrel
BARREL_BOX = (10, -137, 34, -125)
BASE_BOX = (-26, -129, 20, -118)
POD_BOX = (-83, -152, -45, -118)
POD_HINGE = (-84, -119)  # the pod rears up about its rear-bottom corner
STACK_BOX = (-93, -158, -84, -118)
VENT_A_SEED = (-43, -128, -23, -118)
VENT_B_SEED = (25, -125, 55, -118)
VENT_A_AT = -20  # the one vent box left of the turret's base (two steam mouths: W's two vent columns)
POD_DX = 21  # the pod onto the flat roof (-64..-24): the rear corner is rounded, a box there would float
STACK_AT = -60  # the stack stands BEHIND the pod (peeks above it), on the flat roof
PLATE_POLY = [(67, -104), (77, -107), (99, -80), (99, -75), (88, -65), (78, -65), (70, -90), (66, -100)]
ROT_STEPS = [-12, -8, -4, 0, 4, 8, 12, 16, 20, 24]  # the hull's tilt in the poses, degrees (image space: + = clockwise = the front DOWN; the plea tips 22)
CW, CH, OX, OY = 240, 176, 120, 172


def cut(src: np.ndarray, box: tuple[int, int, int, int], o: tuple[int, int]) -> np.ndarray:
    """a copy of src keeping only the box (origin coords; o = the origin inside src)."""
    x0, y0, x1, y1 = box
    out = np.zeros_like(src)
    sl = (slice(y0 + o[1], y1 + o[1]), slice(x0 + o[0], x1 + o[0]))
    out[sl] = src[sl]
    return out


def shift(a: np.ndarray, dx: int, dy: int) -> np.ndarray:
    out = np.zeros_like(a)
    H, W = a.shape[:2]
    ys, xs = np.nonzero(a[..., 3] > 0)
    ty, tx = ys + dy, xs + dx
    ok = (ty >= 0) & (ty < H) & (tx >= 0) & (tx < W)
    out[ty[ok], tx[ok]] = a[ys[ok], xs[ok]]
    return out


def rotsprite(a: np.ndarray, pivot: tuple[float, float], deg: float, size: tuple[int, int], at: tuple[float, float]) -> np.ndarray:
    """a rotated about pivot (its own px) by deg (image space, clockwise +), into a (w, h) canvas with the pivot at `at`. RotSprite: 8x by
    Scale2x three times, nearest sample at each output pixel's inverse-rotated centre: no new colours, 1 px lines stay 1 px."""
    big = bake52.pack(a)
    for _ in range(3):
        big = bake52.scale2x(big)
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w]
    th = math.radians(-deg)
    c, s = math.cos(th), math.sin(th)
    x = xx + 0.5 - at[0]
    y = yy + 0.5 - at[1]
    sx = pivot[0] + x * c - y * s
    sy = pivot[1] + x * s + y * c
    bx = np.floor(sx * 8.0).astype(int)
    by = np.floor(sy * 8.0).astype(int)
    H, W = a.shape[:2]
    ok = (bx >= 0) & (by >= 0) & (bx < W * 8) & (by < H * 8)
    vals = np.zeros((h, w), dtype=np.uint32)
    vals[ok] = big[by[ok], bx[ok]]
    out = bake52.unpack(vals)
    out[..., 3] = np.where(out[..., 3] > 0, 255, 0)
    return out


def ramp_recolour(a: np.ndarray, ramp: list[tuple[int, int, int]], keep_dark: int = 40) -> np.ndarray:
    """the part's own shading mapped onto a hot ramp by luminance (the ink outline, lum < keep_dark, stays ink)."""
    out = a.copy()
    m = out[..., 3] > 0
    rgb = out[..., :3].astype(np.float32)
    lum = rgb[..., 0] * 0.3 + rgb[..., 1] * 0.59 + rgb[..., 2] * 0.11
    lit = m & (lum >= keep_dark)
    lo, hi = float(lum[lit].min()) if lit.any() else 0.0, float(lum[lit].max()) if lit.any() else 1.0
    t = np.clip((lum - lo) / max(1.0, hi - lo), 0, 0.999)
    idx = (t * len(ramp)).astype(int)
    pal = np.array(ramp, dtype=np.uint8)
    out[lit, :3] = pal[idx[lit]]
    return out


def tint(a: np.ndarray, hue: float, sat: float, gain: float, lift: float = 0.0) -> np.ndarray:
    """the part's OWN drawing kept (every value step, rivet and scrape), only its hue and saturation set: HSV with V scaled by `gain` (+ `lift`
    on the lit half). The lead (00:31): "the hue carries the meaning, the drawing stays" (a ramp by luminance read as a flat slab)."""
    out = a.copy()
    m = out[..., 3] > 0
    rgb = out[..., :3].astype(np.float32) / 255.0
    v = rgb.max(-1)
    v2 = np.clip(v * gain + lift * (v > 0.35), 0.0, 1.0)
    s2 = np.full_like(v, sat) * np.clip(v * 3.0, 0.0, 1.0)  # the ink stays near-neutral dark
    h6 = hue * 6.0
    i = int(h6) % 6
    f = h6 - int(h6)
    p_ = v2 * (1 - s2)
    q = v2 * (1 - s2 * f)
    t = v2 * (1 - s2 * (1 - f))
    r, g, b = [(v2, t, p_), (q, v2, p_), (p_, v2, t), (p_, q, v2), (t, p_, v2), (v2, p_, q)][i]
    new = np.stack([r, g, b], -1)
    out[m, :3] = (np.clip(new[m], 0, 1) * 255).astype(np.uint8)
    return out


# danger and parry ramps (crimson-magenta = danger; gold = the parry beat only; amber = the vents and the cab, clearly more orange than the gold)
RED = [(58, 8, 32), (110, 14, 52), (170, 24, 74), (222, 46, 104), (255, 96, 150)]
GOLD = [(92, 58, 12), (168, 112, 20), (232, 172, 36), (255, 214, 72), (255, 244, 170)]
AMBER = [(80, 30, 10), (150, 62, 14), (214, 104, 24), (246, 150, 44), (255, 196, 110)]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    roof = np.array(Image.open(B / "07_roof" / f"cand_{ROOF_SEED}.png").convert("RGBA"))
    # the turret head = dome + lamp + barrel; the base = the ring band under it
    head = cut(roof, TURRET_HEAD_BOX, CAN_O)
    head[cut(roof, BASE_BOX, CAN_O)[..., 3] > 0] = 0
    head = np.where(cut(roof, BARREL_BOX, CAN_O)[..., 3:4] > 0, cut(roof, BARREL_BOX, CAN_O), head)
    base = cut(roof, BASE_BOX, CAN_O)
    base[cut(roof, BARREL_BOX, CAN_O)[..., 3] > 0] = 0
    pod = cut(roof, POD_BOX, CAN_O)
    stack = cut(roof, STACK_BOX, CAN_O)
    va = cut(roof, VENT_A_SEED, CAN_O)
    vb = cut(roof, VENT_B_SEED, CAN_O)
    dxr = RING[0] - RING_SEED[0]
    dyr = RING[1] - RING_SEED[1]
    base = shift(base, dxr, dyr)
    head = shift(head, dxr, dyr)
    va = shift(va, VENT_A_AT - VENT_A_SEED[0], 0)
    vb = np.zeros_like(vb)  # vent B dropped: no room on the flat roof between the pod and the turret's base
    pod = shift(pod, POD_DX, 0)
    stack = shift(stack, STACK_AT - STACK_BOX[0], 0)
    fixed = np.zeros_like(roof)
    for layer in (stack, va, vb, base):
        m = layer[..., 3] > 0
        fixed[m] = layer[m]
    for n, a in (("head", head), ("base", base), ("pod", pod), ("stack", stack), ("vents", np.maximum(va, vb)), ("fixed", fixed)):
        Image.fromarray(a).save(OUT / f"{n}_canvas.png")
    print("cut: head", int((head[..., 3] > 0).sum()), "base", int((base[..., 3] > 0).sum()), "pod", int((pod[..., 3] > 0).sum()),
          "stack", int((stack[..., 3] > 0).sum()), "vents", int((va[..., 3] > 0).sum() + (vb[..., 3] > 0).sum()))


if __name__ == "__main__":
    main()
