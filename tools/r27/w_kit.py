"""Run 27 lane W: the kit the story spaces are drawn with (tools/r27/w_spaces.py). Pure numpy + PIL, deterministic (seeded).

Surfaces are drawn at native size (1 image px = 1 game px), alpha 0 or 255. Light is BAKED on the surfaces it reaches (a lamp lights the faces
that see it, with real shadows from an occluder mask: no halo, no ring, no floor oval: GG_TASTE items 2-3, Run 26 LESSONS "light by faces").
Gold is parry only: every lit or generated pixel is kept out of the detector's gold band (hue 30-60, s >= .35, v >= .6).
"""
from __future__ import annotations

import colorsys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
GEN = ROOT / "art" / "wip" / "r27w" / "gen"


def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def canvas(w: int, h: int) -> np.ndarray:
    return np.zeros((h, w, 4), dtype=np.float32)


def rgb(hexs: str) -> np.ndarray:
    hexs = hexs.lstrip("#")
    return np.array([int(hexs[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def fill(c: np.ndarray, x0: int, y0: int, x1: int, y1: int, col) -> None:
    h, w = c.shape[:2]
    x0, x1 = max(0, x0), min(w, x1)
    y0, y1 = max(0, y0), min(h, y1)
    if x1 <= x0 or y1 <= y0:
        return
    c[y0:y1, x0:x1, :3] = col
    c[y0:y1, x0:x1, 3] = 255


def value_noise(w: int, h: int, cell: int, seed: int) -> np.ndarray:
    """Smooth-ish noise 0..1 (bilinear upsample of a random grid): stepped later by the palette, so no gradient survives."""
    r = rng(seed)
    gw, gh = w // cell + 2, h // cell + 2
    g = r.random((gh, gw)).astype(np.float32)
    ys = np.arange(h) / cell
    xs = np.arange(w) / cell
    y0 = ys.astype(int)
    x0 = xs.astype(int)
    fy = (ys - y0)[:, None]
    fx = (xs - x0)[None, :]
    a = g[y0][:, x0]
    b = g[y0][:, x0 + 1]
    c = g[y0 + 1][:, x0]
    d = g[y0 + 1][:, x0 + 1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def stones(w: int, h: int, size: float, seed: int, squash: float = 0.6) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Fieldstones: (id per px, mortar mask, edge-light mask: the top/left rim of each stone)."""
    r = rng(seed)
    n = int(w * h / (size * size * squash)) + 4
    pts = np.stack([r.random(n) * w, r.random(n) * h], axis=1)
    tree = cKDTree(pts * np.array([1.0, 1.0 / squash]))
    yy, xx = np.mgrid[0:h, 0:w]
    q = np.stack([xx.ravel(), yy.ravel() / squash], axis=1)
    d, i = tree.query(q, k=2)
    gap = (d[:, 1] - d[:, 0]).reshape(h, w)
    sid = i[:, 0].reshape(h, w)
    mortar = gap < 1.6
    up = np.roll(mortar, 1, axis=0) | np.roll(mortar, 1, axis=1)
    rim = up & ~mortar
    low = np.roll(mortar, -1, axis=0)
    return sid, mortar, rim & ~low


def paste(c: np.ndarray, im: Image.Image | np.ndarray, x: int, y: int) -> None:
    a = np.asarray(im.convert("RGBA") if isinstance(im, Image.Image) else im, dtype=np.float32)
    h, w = a.shape[:2]
    H, W = c.shape[:2]
    sx0, sy0 = max(0, -x), max(0, -y)
    dx0, dy0 = max(0, x), max(0, y)
    dx1, dy1 = min(W, x + w), min(H, y + h)
    if dx1 <= dx0 or dy1 <= dy0:
        return
    src = a[sy0:sy0 + dy1 - dy0, sx0:sx0 + dx1 - dx0]
    m = src[..., 3] >= 128
    dst = c[dy0:dy1, dx0:dx1]
    dst[m, :3] = src[m, :3]
    dst[m, 3] = 255


def load_gen(name: str, crop: tuple[int, int, int, int] | None = None, no_green: bool = False) -> Image.Image:
    im = Image.open(GEN / f"{name}.png").convert("RGBA")
    if crop:
        im = im.crop(crop)
    a = np.asarray(im).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    if no_green:  # leaves and ivy off an indoor piece
        f = a[..., :3].astype(int)
        a[(f[..., 1] > f[..., 0] + 8) & (f[..., 1] > f[..., 2] + 8), 3] = 0
    im = Image.fromarray(a)
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def mask_of(im: Image.Image) -> np.ndarray:
    return np.asarray(im)[..., 3] >= 128


def grade(c: np.ndarray, mul, add=(0, 0, 0)) -> None:
    m = c[..., 3] > 0
    c[m, :3] = np.clip(c[m, :3] * np.asarray(mul, dtype=np.float32) + np.asarray(add, dtype=np.float32), 0, 255)


def shadow_mask(occ: np.ndarray, lx: float, ly: float, steps: int = 48) -> np.ndarray:
    """1 where the lamp at (lx, ly) sees the pixel, 0 where an occluder pixel lies on the way (the pixel's own occluder blob excluded:
    a few px next to the target are skipped so a surface lights its own face)."""
    h, w = occ.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = lx - xx, ly - yy
    dist = np.sqrt(dx * dx + dy * dy) + 1e-3
    seen = np.ones((h, w), dtype=bool)
    for k in range(1, steps):
        t = k / steps
        sx = xx + dx * t
        sy = yy + dy * t
        near = dist * t < 3.0  # own face
        far_lamp = dist * (1 - t) < 4.0  # the lamp's own body
        ix = np.clip(sx.round().astype(int), 0, w - 1)
        iy = np.clip(sy.round().astype(int), 0, h - 1)
        hit = occ[iy, ix] & ~near & ~far_lamp
        seen &= ~hit
    return seen


def lamp_light(c: np.ndarray, lx: float, ly: float, radius: float, warm, power: float, seen: np.ndarray, gain: np.ndarray | None = None,
               dither: np.ndarray | None = None, levels: int = 6) -> None:
    """Warm light on every drawn pixel the lamp sees: falloff by distance, stepped into 5 levels (flat steps, never a smooth wash), shaped by
    the surface's own texture (the multiply keeps every stone and crack), and the per-pixel `gain` (a face that looks at the lamp: 1, a
    face turned away: low)."""
    h, w = c.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt((xx - lx) ** 2 + ((yy - ly) * 1.15) ** 2)
    f = np.clip(1.0 - d / radius, 0.0, 1.0) ** 1.6
    if levels > 0:  # stepped, the step edges following the surface (each stone one level), never a drawn ring
        f = np.floor(f * levels + (dither if dither is not None else 0.35)) / levels
    f *= seen
    if gain is not None:
        f *= gain
    m = c[..., 3] > 0
    warm = np.asarray(warm, dtype=np.float32) / 255.0
    base = c[..., :3]
    lit = base + (base * 0.9 + 40.0) * warm[None, None, :] * (power * f)[..., None]
    c[m, :3] = np.clip(lit[m], 0, 255)


def no_gold(c: np.ndarray) -> int:
    """Push every pixel in the detector's gold band (hue 30-60, s >= .35, v >= .6) down to hue 22 (ember): gold is parry only. Returns the count."""
    a = c[..., :3] / 255.0
    mx = a.max(axis=2)
    mn = a.min(axis=2)
    d = mx - mn
    s = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    hue = np.zeros_like(mx)
    mm = d > 1e-6
    rm = mm & (mx == r)
    hue[rm] = ((g[rm] - b[rm]) / d[rm]) % 6 * 60
    gm = mm & (mx == g) & ~rm
    hue[gm] = ((b[gm] - r[gm]) / d[gm] + 2) * 60
    bad = (hue >= 27) & (hue <= 63) & (s >= 0.30) & (mx >= 0.55) & (c[..., 3] > 0)
    ys, xs = np.nonzero(bad)
    for y, x in zip(ys, xs):
        hh, ss, vv = colorsys.rgb_to_hsv(*a[y, x])
        nr, ng, nb = colorsys.hsv_to_rgb(22 / 360.0, ss, min(vv, 0.9))
        c[y, x, :3] = (nr * 255, ng * 255, nb * 255)
    return int(bad.sum())


def save(c: np.ndarray, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    a = np.clip(c, 0, 255).round().astype(np.uint8)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    a[a[..., 3] == 0, :3] = 0
    Image.fromarray(a, "RGBA").save(path)


def rim_light(c: np.ndarray, mask: np.ndarray, lx: float, ly: float, warm, power: float, radius: float, seen: np.ndarray | None = None) -> None:
    """A 1 px lit edge on every face of `mask` that looks at the lamp (the neighbour toward the lamp is not part of the mask): the light
    sits on the object's own contour, so it can never read as a shape of its own."""
    h, w = mask.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = lx - xx, ly - yy
    d = np.sqrt(dx * dx + dy * dy) + 1e-3
    sx = np.sign(dx).astype(int)
    sy = np.sign(dy).astype(int)
    ix = np.clip(xx.astype(int) + sx, 0, w - 1)
    iy = np.clip(yy.astype(int) + sy, 0, h - 1)
    face = mask & (~mask[yy.astype(int), ix] | ~mask[iy, xx.astype(int)])
    if seen is not None:
        face &= seen
    f = np.clip(1.0 - d / radius, 0, 1) * power
    warm = np.asarray(warm, dtype=np.float32)
    m = face & (f > 0.05)
    c[m, :3] = np.clip(c[m, :3] * (1 - f[m, None] * 0.6) + warm[None, :] * f[m, None] * 0.6 + 18 * f[m, None], 0, 255)


def key_corner(im: Image.Image, tol: int = 10) -> Image.Image:
    """A flat-background generation (over 200x200 PixelLab returns one flat colour): every pixel within `tol` of the top-left corner's
    colour that is connected to a border becomes alpha 0."""
    a = np.asarray(im.convert("RGBA")).copy()
    h, w = a.shape[:2]
    ref = a[0, 0, :3].astype(int)
    close = (np.abs(a[..., :3].astype(int) - ref).max(axis=2) <= tol)
    from scipy.ndimage import label
    lab, n = label(close)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    m = np.isin(lab, list(border))
    a[m, 3] = 0
    return Image.fromarray(a)


def as_array(im: Image.Image) -> np.ndarray:
    return np.asarray(im.convert("RGBA"), dtype=np.float32).copy()


def to_image(a: np.ndarray) -> Image.Image:
    b = np.clip(a, 0, 255).round().astype(np.uint8)
    b[..., 3] = np.where(b[..., 3] >= 128, 255, 0)
    return Image.fromarray(b, "RGBA")


def night_grass(a: np.ndarray) -> None:
    """Bright generated grass to a night moss (the hue kept green-teal, value and saturation far down)."""
    f = a[..., :3]
    g = (f[..., 1] > f[..., 0] + 18) & (f[..., 1] > f[..., 2] + 10) & (a[..., 3] > 0)
    l = (0.3 * f[..., 0] + 0.59 * f[..., 1] + 0.11 * f[..., 2]) / 255.0
    base = np.array([24, 40, 40], dtype=np.float32)
    hi = np.array([58, 84, 74], dtype=np.float32)
    f[g] = base + (hi - base) * np.clip(l[g] * 1.3 - 0.25, 0, 1)[:, None]


def ember(e: np.ndarray) -> None:
    """The emissive layer's pixels on an ember ramp that stays out of the gold band after the gain (x1.6 clamps R first: G must stay low)."""
    m = e[..., 3] > 0
    f = e[..., :3]
    l = (0.3 * f[..., 0] + 0.59 * f[..., 1] + 0.11 * f[..., 2]) / 255.0
    lo = np.array([150, 52, 34], dtype=np.float32)
    hi = np.array([214, 92, 52], dtype=np.float32)
    f[m] = lo + (hi - lo) * np.clip(l[m] * 1.4 - 0.2, 0, 1)[:, None]
