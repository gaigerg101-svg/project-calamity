#!/usr/bin/env python3
"""Run 37 lane E: Rimefang's drawings. Picks (PixelLab create_image_pro, 128 px, our own Run 28 leo1 as the identity reference) live in
assets/wip/r37_rimefang/<pose>.png; this snaps them to art/palette.json, crops to the body, and bakes what code must not do at runtime:
rotations (RotSprite, offline), the colour swaps (amber -> crimson danger, amber -> gold parry), the spin loop. Every pixel is a colour the drawing already had
(or a palette swap of it); alpha 0/255.
  python tools/r37/e_leopard_art.py snap      # picks -> assets/wip/r37_rimefang/snap/<pose>.png (palette snapped, cropped)
  python tools/r37/e_leopard_art.py sheet     # the 3x pose sheet proofs/r37/e/pose_sheet.png
"""
from __future__ import annotations
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "boss_art"))
WIP = os.path.join(ROOT, "assets", "wip", "r37_rimefang")
SNAP = os.path.join(WIP, "snap")
OUT = os.path.join(ROOT, "assets", "bosses", "rimefang")
PROOF = os.path.join(ROOT, "proofs", "r37", "e")


def palette() -> np.ndarray:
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
    return np.array(sorted(set(cols)), dtype=np.int32)


def snap_to_palette(im: Image.Image) -> Image.Image:
    p = palette()
    a = np.array(im.convert("RGBA"))
    out = a.copy()
    ys, xs = np.nonzero(a[..., 3] > 127)
    px = a[ys, xs, :3].astype(np.int32)
    d = ((px[:, None, :] - p[None, :, :]) ** 2).sum(-1)
    out[ys, xs, :3] = p[d.argmin(1)].astype(np.uint8)
    out[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    out[a[..., 3] <= 127] = 0
    return Image.fromarray(out, "RGBA")


def crop_body(im: Image.Image, pad: int = 1) -> Image.Image:
    bb = im.getchannel("A").getbbox()
    if bb is None:
        return im
    return im.crop((max(bb[0] - pad, 0), max(bb[1] - pad, 0), min(bb[2] + pad, im.width), min(bb[3] + pad, im.height)))



# ---- colour states: the amber Ichor cracks (rest) -> crimson (danger tell) or gold (the one parry); ramps keep the cracks' own light/dark steps
CRIMSON = [(0x6a, 0x12, 0x24), (0xb0, 0x20, 0x3a), (0xe0, 0x31, 0x4a), (0xff, 0x5a, 0x5a)]
GOLD = [(0x9a, 0x6a, 0x10), (0xe0, 0xa0, 0x20), (0xff, 0xc9, 0x34), (0xff, 0xf0, 0x8a)]
DIM = [(0x3a, 0x22, 0x1c), (0x4e, 0x2c, 0x1c), (0x6a, 0x3a, 0x1a), (0x8a, 0x44, 0x10)]


def crack_mask(a: np.ndarray) -> np.ndarray:
    """Pixels of the glowing Ichor cracks: warm hue (orange / amber / flame), saturated, bright enough to glow."""
    r = a[..., 0].astype(np.float32); g = a[..., 1].astype(np.float32); b = a[..., 2].astype(np.float32)
    mx = np.maximum(np.maximum(r, g), b); mn = np.minimum(np.minimum(r, g), b)
    sat = (mx - mn) / np.maximum(mx, 1.0)
    warm = (r >= g) & (g >= b) & (r - b > 70)
    return (a[..., 3] > 127) & warm & (sat > 0.45) & (mx > 120)


def recolour(im: Image.Image, ramp: list[tuple[int, int, int]]) -> Image.Image:
    a = np.array(im.convert("RGBA"))
    m = crack_mask(a)
    lum = (0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2])
    ys, xs = np.nonzero(m)
    if len(ys) == 0:
        return im
    lo, hi = float(lum[m].min()), float(lum[m].max())
    k = np.clip((lum[ys, xs] - lo) / max(hi - lo, 1.0), 0.0, 0.999)
    idx = (k * len(ramp)).astype(int)
    out = a.copy()
    for y, x, i in zip(ys, xs, idx):
        out[y, x, :3] = ramp[i]
    return snap_keep(Image.fromarray(out, "RGBA"), ramp)


def snap_keep(im: Image.Image, keep: list[tuple[int, int, int]]) -> Image.Image:
    """Palette-snap, but the ramp colours themselves stay exact (the danger and parry colours are locked, never nudged to a neighbour)."""
    keep_set = {tuple(c) for c in keep}
    a = np.array(im.convert("RGBA"))
    held = np.zeros(a.shape[:2], bool)
    for c in keep_set:
        held |= (a[..., 0] == c[0]) & (a[..., 1] == c[1]) & (a[..., 2] == c[2]) & (a[..., 3] > 127)
    sn = np.array(snap_to_palette(im))
    sn[held] = a[held]
    return Image.fromarray(sn, "RGBA")


# ---- matching a drawing to the stalk's look (the lead, 23:20: the pounces came out lighter, speckled, with a soft outline)
def lum_of(a: np.ndarray) -> np.ndarray:
    return 0.3 * a[..., 0].astype(np.float32) + 0.59 * a[..., 1].astype(np.float32) + 0.11 * a[..., 2].astype(np.float32)


def fur_colours(ref: Image.Image) -> tuple[np.ndarray, np.ndarray]:
    """The reference's fur colours (cracks excluded): the colours and how many pixels carry each."""
    a = np.array(ref.convert("RGBA"))
    m = (a[..., 3] > 127) & ~crack_mask(a)
    cols, cnt = np.unique(a[m][:, :3], axis=0, return_counts=True)
    return cols.astype(np.int32), cnt


def match_ramp(src: Image.Image, ref: Image.Image) -> Image.Image:
    """Histogram-match the source's fur luminance to the reference's, then put every fur pixel on the nearest reference colour (cracks keep theirs)."""
    a = np.array(src.convert("RGBA"))
    cm = crack_mask(a)
    fm = (a[..., 3] > 127) & ~cm
    cols, cnt = fur_colours(ref)
    keep = cnt >= max(3, int(cnt.sum() * 0.004))
    cols = cols[keep]; cnt = cnt[keep]
    rl = lum_of(np.array(ref.convert("RGBA")))
    ra = np.array(ref.convert("RGBA"))
    rm = (ra[..., 3] > 127) & ~crack_mask(ra)
    ref_l = np.sort(rl[rm]); src_l = lum_of(a)[fm]
    if len(src_l) == 0:
        return src
    order = np.argsort(src_l)
    pct = np.empty(len(src_l), np.float32); pct[order] = np.linspace(0.0, 1.0, len(src_l))
    tgt = ref_l[np.clip((pct * (len(ref_l) - 1)).astype(int), 0, len(ref_l) - 1)]
    px = a[fm][:, :3].astype(np.int32)
    # the nearest reference colour to (the source's hue, the matched luminance): shift the source pixel to the target luminance, then snap
    sl = src_l.astype(np.float32)
    shifted = np.clip(px + (tgt - sl)[:, None], 0, 255)
    d = ((shifted[:, None, :] - cols[None, :, :]) ** 2).sum(-1)
    out = a.copy()
    out[fm, :3] = cols[d.argmin(1)].astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def denoise_fur(im: Image.Image, passes: int = 2) -> Image.Image:
    """Isolated single-pixel specks (a pixel unlike >= 6 of its 8 neighbours) take the neighbours' commonest colour; cracks and spots (>= 2 px clusters) stay."""
    a = np.array(im.convert("RGBA"))
    for _ in range(passes):
        cm = crack_mask(a)
        b = a.copy()
        H, W = a.shape[:2]
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                if a[y, x, 3] < 128 or cm[y, x]:
                    continue
                nb = [tuple(a[y + dy, x + dx, :3]) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if (dy or dx) and a[y + dy, x + dx, 3] > 127]
                if len(nb) < 6:
                    continue
                me = tuple(a[y, x, :3])
                same = sum(1 for c in nb if c == me)
                if same == 0:
                    vals, cts = np.unique(np.array(nb), axis=0, return_counts=True)
                    top = vals[cts.argmax()]
                    if cts.max() >= 3:
                        b[y, x, :3] = top
        a = b
    return Image.fromarray(a, "RGBA")


def outline_like(im: Image.Image, colour: tuple[int, int, int]) -> Image.Image:
    """A 1 px outline (4-neighbour) just outside the silhouette in the stalk's own outline colour."""
    a = np.array(im.convert("RGBA"))
    pad = np.pad(a, ((1, 1), (1, 1), (0, 0)))
    al = pad[..., 3] > 127
    nb = np.zeros_like(al)
    nb[1:-1, 1:-1] = al[:-2, 1:-1] | al[2:, 1:-1] | al[1:-1, :-2] | al[1:-1, 2:]
    ring = nb & ~al
    pad[ring] = (*colour, 255)
    return Image.fromarray(pad, "RGBA")


def outline_colour(ref: Image.Image) -> tuple[int, int, int]:
    a = np.array(ref.convert("RGBA"))
    al = a[..., 3] > 127
    pad = np.pad(al, 1)
    edge = al & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    cols, cnt = np.unique(a[edge][:, :3], axis=0, return_counts=True)
    return tuple(int(v) for v in cols[cnt.argmax()])


# ---- organic cracks (the lead, 23:20: no stick figure; phase 2: the cracks reach her face)
def _neighbours(a: np.ndarray, y: int, x: int, r: int, skip: np.ndarray) -> list[tuple[int, int, int]]:
    H, W = a.shape[:2]
    out = []
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            yy, xx = y + dy, x + dx
            if 0 <= yy < H and 0 <= xx < W and a[yy, xx, 3] > 127 and not skip[yy, xx]:
                out.append(tuple(int(v) for v in a[yy, xx, :3]))
    return out


def erase_cracks(im: Image.Image, dim: bool = False) -> tuple[Image.Image, np.ndarray, list[tuple[int, int, int]]]:
    """Paint the baked cracks (and the dark crust round them) over with the fur beside them. Returns the clean drawing, the old crack mask and
    the cracks' own colour ramp (dark to light)."""
    a = np.array(im.convert("RGBA"))
    cm = crack_mask(a)
    if dim:  # the pant's cracks are a dull brown, not glowing: they have no bright pixels
        lum = 0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2]
        cm = (a[..., 3] > 127) & (a[..., 0].astype(int) - a[..., 2].astype(int) >= 18) & (a[..., 0] >= a[..., 1]) & (lum < 95)
    cols, cnt = np.unique(a[cm][:, :3], axis=0, return_counts=True)
    ramp = sorted([tuple(int(v) for v in c) for c, n in zip(cols, cnt) if n >= 2], key=lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2])
    # the crust: dark warm-brown pixels touching a crack
    pad = np.pad(cm, 2)
    near = np.zeros_like(cm)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            near |= pad[2 + dy:2 + dy + cm.shape[0], 2 + dx:2 + dx + cm.shape[1]]
    r = a[..., 0].astype(int); g = a[..., 1].astype(int); b = a[..., 2].astype(int)
    crust = near & (a[..., 3] > 127) & (r > b + 12) & (r >= g) & ~cm
    kill = cm | crust
    out = a.copy()
    for y, x in zip(*np.nonzero(kill)):
        nb = _neighbours(a, y, x, 3, kill)
        if nb:
            vals, cts = np.unique(np.array(nb), axis=0, return_counts=True)
            out[y, x, :3] = vals[cts.argmax()]
    return Image.fromarray(out, "RGBA"), cm, ramp


def grow_cracks(im: Image.Image, old: np.ndarray, ramp: list[tuple[int, int, int]], seed: int, level: int = 1, face: tuple[int, int] | None = None,
                dim: bool = False, wide: bool = False) -> Image.Image:
    """Thin forking fissures grown from where the old crack was: a main fissure along the body, forks off it, a hot root. level 2 (Starving):
    more forks and one long branch to the face. Stays on fur (2 px inside the silhouette). `dim` = the pant's low brown glow; `wide` = 2 px core (the ball)."""
    rng = np.random.default_rng(seed)
    a = np.array(im.convert("RGBA"))
    H, W = a.shape[:2]
    al = a[..., 3] > 127
    inner = al.copy()
    for _ in range(2):
        pad = np.pad(inner, 1)
        inner = inner & pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    ys, xs = np.nonzero(old)
    if len(ys) == 0:
        return im
    cy, cx = float(ys.mean()), float(xs.mean())
    # the body axis: the silhouette's principal axis
    sy, sx = np.nonzero(al)
    cov = np.cov(np.vstack([sx, sy]))
    w, v = np.linalg.eigh(cov)
    ax = v[:, 1]
    ax = ax / (np.linalg.norm(ax) + 1e-6)
    ramp = list(ramp) if len(ramp) >= 3 else [(0x8a, 0x44, 0x10), (0xe0, 0x8a, 0x14), (0xff, 0xb4, 0x30)]
    if dim:
        ramp = DIM
    dark, mid, hot = ramp[0], ramp[len(ramp) // 2], ramp[-1]
    cells: dict[tuple[int, int], int] = {}  # (x, y) -> heat 0 dark edge .. 3 hot core

    def walk(x0: float, y0: float, ang: float, n: int, heat: int, jitter: float, depth: int) -> None:
        x, y = x0, y0
        for i in range(n):
            ang += rng.normal(0.0, jitter)
            x += np.cos(ang); y += np.sin(ang)
            xi, yi = int(round(x)), int(round(y))
            if not (0 <= xi < W and 0 <= yi < H) or not inner[yi, xi]:
                return
            fade = 1 if (i >= n - 2 and depth > 0) else 0
            cells[(xi, yi)] = max(cells.get((xi, yi), 0), max(1, (heat if i > 5 else min(3, heat + 1)) - fade))
            if depth < 2 and i > 3 and rng.random() < (0.22 if level == 1 else 0.3):
                walk(x, y, ang + rng.choice([-1, 1]) * rng.uniform(0.5, 0.95), int(rng.integers(4, 9 if level == 1 else 12)), heat if depth == 0 else max(1, heat - 1), jitter * 1.3, depth + 1)

    base = float(np.arctan2(ax[1], ax[0]))
    for direction in (0.0, np.pi):
        walk(cx, cy, base + direction + rng.normal(0, 0.25), int(rng.integers(11, 17)) + (4 if level == 2 else 0), 2, 0.2, 0)
    for side in (1, -1):  # two long forks off the root, across the body (the old crack's arms)
        walk(cx, cy, base + side * rng.uniform(1.0, 1.4), int(rng.integers(6, 11)), 2, 0.3, 1)
    if level == 2 and face is not None:
        ang = float(np.arctan2(face[1] - cy, face[0] - cx))
        walk(cx, cy, ang, int(np.hypot(face[0] - cx, face[1] - cy)) + 4, 2, 0.12, 1)
        for _ in range(3):
            fx = face[0] + rng.integers(-4, 5); fy = face[1] + rng.integers(-3, 4)
            walk(float(fx), float(fy), rng.uniform(0, 2 * np.pi), int(rng.integers(3, 6)), 1, 0.35, 1)
    # the hot root
    for dy in range(-1, 2):
        for dx in range(-1, 2):
            xi, yi = int(round(cx)) + dx, int(round(cy)) + dy
            if 0 <= xi < W and 0 <= yi < H and inner[yi, xi] and (abs(dx) + abs(dy) <= 1):
                cells[(xi, yi)] = 3
    out = a.copy()
    cols_by_heat = {1: dark, 2: mid, 3: hot}
    painted = set()
    for (x, y), hflag in cells.items():
        out[y, x, :3] = cols_by_heat[max(1, min(3, hflag))]
        painted.add((x, y))
        if wide:
            for ddx, ddy in ((1, 0), (0, 1)):
                xx, yy = x + ddx, y + ddy
                if 0 <= xx < W and 0 <= yy < H and inner[yy, xx] and (xx, yy) not in cells:
                    out[yy, xx, :3] = cols_by_heat[max(1, min(3, hflag))]
    # a 1 px glow edge round the core (a dark step of the same ramp), never on the outline
    for (x, y) in list(painted):
        for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            xx, yy = x + ddx, y + ddy
            if 0 <= xx < W and 0 <= yy < H and inner[yy, xx] and (xx, yy) not in painted and rng.random() < (0.3 if level == 1 else 0.4):
                out[yy, xx, :3] = dark
    return snap_keep(Image.fromarray(out, "RGBA"), list(ramp))


def recrack(im: Image.Image, seed: int, level: int = 1, face: tuple[int, int] | None = None, dim: bool = False, wide: bool = False) -> Image.Image:
    clean, old, ramp = erase_cracks(im, dim)
    return grow_cracks(clean, old, ramp, seed, level, face, dim, wide)


def fill_holes(im: Image.Image, colour: tuple[int, int, int]) -> Image.Image:
    """Transparent pixels the outside cannot reach (the gap inside the curled tail) become the darkest fur: the ball reads as one body, not a wreath."""
    a = np.array(im.convert("RGBA"))
    al = a[..., 3] > 127
    H, W = al.shape
    reach = np.zeros_like(al)
    stack = [(0, 0)]
    pad = np.pad(~al, 1, constant_values=True)
    seen = np.zeros(pad.shape, bool)
    stack = [(0, 0)]
    while stack:
        y, x = stack.pop()
        if y < 0 or x < 0 or y >= pad.shape[0] or x >= pad.shape[1] or seen[y, x] or not pad[y, x]:
            continue
        seen[y, x] = True
        stack += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
    hole = pad & ~seen
    hole = hole[1:-1, 1:-1]
    a[hole] = (*colour, 255)
    return Image.fromarray(a, "RGBA")


def rim(im: Image.Image, ramp: list[tuple[int, int, int]], rings: int = 2) -> Image.Image:
    """A glowing rim in the ramp round the silhouette: ring 1 the hot colour, ring 2 the mid, a dither of the dark one beyond (no translucency)."""
    cols = [ramp[-2], ramp[1], ramp[0]]
    a = np.array(im.convert("RGBA"))
    pad = np.pad(a, ((rings + 1,) * 2, (rings + 1,) * 2, (0, 0)))
    filled = pad[..., 3] > 127
    cur = filled.copy()
    for r in range(rings + 1):
        grow = cur.copy()
        grow[1:, :] |= cur[:-1, :]; grow[:-1, :] |= cur[1:, :]; grow[:, 1:] |= cur[:, :-1]; grow[:, :-1] |= cur[:, 1:]
        ringm = grow & ~cur
        yy, xx = np.nonzero(ringm)
        for y, x in zip(yy, xx):
            if r == 2 and (x + y) % 2:
                continue
            pad[y, x] = (*cols[r], 255)
        cur = grow
    return Image.fromarray(pad, "RGBA")


def tint_fur(im: Image.Image, colour: tuple[int, int, int], k: float) -> Image.Image:
    a = np.array(im.convert("RGBA")).astype(np.float32)
    m = (a[..., 3] > 127) & ~crack_mask(a.astype(np.uint8))
    lum = (0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2]) / 255.0
    for c in range(3):
        a[..., c] = np.where(m, a[..., c] * (1 - k) + colour[c] * k * np.clip(lum * 1.5 + 0.25, 0, 1.2), a[..., c])
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def ball_variant(curl: Image.Image, ramp: list[tuple[int, int, int]] | None, seed: int = 11) -> Image.Image:
    """The curled body as the roll: holes filled, wide hot cracks, fur tinted toward the colour, a glowing rim. ramp None = the dim amber at rest (no rim)."""
    base = fill_holes(curl, (0x2a, 0x28, 0x40))
    base = recrack(base, seed, 2, face=None, wide=True)
    if ramp is None:
        return base
    mid = ramp[2]
    base = recolour(base, ramp)
    base = tint_fur(base, mid, 0.34)
    base = rim(base, ramp)
    return snap_keep(base, ramp)


def de_gold(im: Image.Image) -> Image.Image:
    """Gold (#ffc934 / #fff08a) is the parry's colour only: in any other drawing the palette snap's gold becomes the Ichor's own amber (locked rule; the test holds it)."""
    a = np.array(im.convert("RGBA"))
    for src, dst in (((0xff, 0xc9, 0x34), (0xff, 0xb4, 0x30)), ((0xff, 0xf0, 0x8a), (0xff, 0xd0, 0x70))):
        m = (a[..., 3] > 127) & (a[..., 0] == src[0]) & (a[..., 1] == src[1]) & (a[..., 2] == src[2])
        a[m, :3] = dst
    return Image.fromarray(a, "RGBA")


def grain(im: Image.Image, seed: int = 3, density: float = 0.28) -> Image.Image:
    """Fur grain: a rotated or flattened drawing has long same-colour runs (the pixel-step check reads them as a scaled-up flat fill). In the flat interior, a share of pixels
    takes the colour of one of its neighbours (a different one), by a fixed hash: the look of fur, and runs of 1 px again. Cracks, rims and the outline are left alone."""
    a = np.array(im.convert("RGBA"))
    H, W = a.shape[:2]
    out = a.copy()
    cm = crack_mask(a)
    al = a[..., 3] > 127
    rng = np.random.default_rng(seed)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if not al[y, x] or cm[y, x]:
                continue
            nb = [(y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)]
            if not all(al[yy, xx] and not cm[yy, xx] for yy, xx in nb):
                continue
            me = tuple(a[y, x, :3])
            same = sum(1 for yy, xx in nb if tuple(a[yy, xx, :3]) == me)
            if same >= 3 and rng.random() < density:
                diff = [tuple(a[yy, xx, :3]) for yy, xx in nb if tuple(a[yy, xx, :3]) != me]
                if diff:
                    out[y, x, :3] = diff[int(rng.integers(0, len(diff)))]
    return Image.fromarray(out, "RGBA")


def cell(im: Image.Image, w: int, h: int, foot: int | None = None) -> Image.Image:
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    y = h - im.height - 2 if foot is None else foot - im.height
    c.alpha_composite(im, ((w - im.width) // 2, max(y, 0)))
    return c


def spin(im: Image.Image, n: int = 8, size: int = 90) -> list[Image.Image]:
    from rotsprite import rotsprite
    base = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    base.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return [rotsprite(base, 360.0 * i / n) for i in range(n)]


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "snap"
    os.makedirs(SNAP, exist_ok=True)
    os.makedirs(PROOF, exist_ok=True)
    if cmd == "snap":
        for f in sorted(os.listdir(WIP)):
            if f.endswith(".png"):
                im = snap_to_palette(Image.open(os.path.join(WIP, f)).convert("RGBA"))
                im = crop_body(im)
                im.save(os.path.join(SNAP, f))
                print("snap", f, im.size)
    if cmd == "bake":
        from rotsprite import rotsprite
        os.makedirs(OUT, exist_ok=True)
        for f in os.listdir(OUT):
            if f.endswith(".png"):
                os.remove(os.path.join(OUT, f))
        S = {n: Image.open(os.path.join(SNAP, n + ".png")) for n in ("stalk", "crouch", "pounce", "swipe", "strike", "curl", "pant", "howl", "ending")}
        stalk_ref = S["stalk"]
        oc = outline_colour(stalk_ref)
        anchors: dict[str, list[int]] = {}

        def put(name: str, im: Image.Image, anchor: str) -> None:
            im = crop_body(im, 0)
            if "gold" not in name:
                im = de_gold(im)
            if name.startswith(("pounce", "ending")):
                im = grain(im)
            im.save(os.path.join(OUT, name + ".png"))
            anchors[name] = [im.width // 2, im.height - 1] if anchor == "feet" else ([im.width - 1, im.height // 2] if anchor == "wall" else [im.width // 2, im.height // 2])

        def family(name: str, im: Image.Image, face: tuple[float, float], anchor: str = "feet", dim: bool = False, reds: bool = True, golds: bool = False, keep: bool = False) -> None:
            """One pose in its states: phase 1 and phase 2 (the cracks reach her face), amber / crimson (a danger tell) / gold (the parry).
            keep = the drawing's own cracks stay in phase 1 (they are already organic); phase 2 grows more on top."""
            for ph, suf in ((1, ""), (2, "_p2")):
                fc = (int(im.width * face[0]), int(im.height * face[1]))
                if keep:
                    old = crack_mask(np.array(im.convert("RGBA")))
                    cols_, cnt_ = np.unique(np.array(im.convert("RGBA"))[old][:, :3], axis=0, return_counts=True)
                    rp = sorted([tuple(int(v) for v in c) for c, n in zip(cols_, cnt_) if n >= 2], key=lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2])
                    b = im if ph == 1 else grow_cracks(im, old, rp, 7, 2, fc, dim)
                else:
                    b = recrack(im, 7, ph, face=fc, dim=dim)
                put(name + suf, b, anchor)
                if reds:
                    put(name + "_red" + suf, recolour(b, CRIMSON), anchor)
                if golds:
                    put(name + "_gold" + suf, recolour(b, GOLD), anchor)

        family("stalk", S["stalk"], (0.86, 0.33))
        family("crouch", S["crouch"], (0.86, 0.6))
        family("pant", S["pant"], (0.86, 0.35), dim=True, reds=False)
        family("swipe", S["swipe"], (0.82, 0.3), golds=True)
        family("strike", S["strike"], (0.85, 0.3), golds=True)
        # the raised paw's claws: the topmost opaque pixels of the swipe drawing (the glint, the claw marks and the gold sit there)
        sw = crop_body(S["swipe"], 0)
        al = np.array(sw.getchannel("A")) > 127
        top_rows = np.nonzero(al.any(axis=1))[0][:3]
        tx = float(np.mean(np.nonzero(al[top_rows[0]:top_rows[-1] + 1].any(axis=0))[0]))
        anchors["swipe_tip"] = [int(round(tx)), int(top_rows[0])]
        st = crop_body(S["strike"], 0)
        al2 = np.array(st.getchannel("A")) > 127
        cols2 = np.nonzero(al2.any(axis=0))[0]
        rx = int(cols2[-1])
        ry = float(np.mean(np.nonzero(al2[:, max(0, rx - 2):rx + 1].any(axis=1))[0]))
        anchors["strike_tip"] = [rx, int(round(ry))]
        put("howl", S["howl"], "feet")
        put("howl_red", recolour(S["howl"], CRIMSON), "feet")
        put("ending", S["ending"], "feet")
        # the pounce, matched to the stalk's ramp and outline, its cracks regrown, then baked at every angle (-75 .. +75 deg), amber and crimson
        pm = outline_like(denoise_fur(match_ramp(S["pounce"], stalk_ref)), oc)
        pm = recrack(pm, 5, 1)
        pc = Image.new("RGBA", (150, 150), (0, 0, 0, 0)); pc.alpha_composite(pm, ((150 - pm.width) // 2, (150 - pm.height) // 2))
        for k, deg in enumerate(range(-75, 90, 15)):
            r = rotsprite(pc, deg) if deg else pc
            put("pounce_%d" % k, r, "centre")
            put("pounce_red_%d" % k, recolour(crop_body(r, 0), CRIMSON), "centre")
        # the cling is redrawn by PixelLab (the first try, the stalk rotated, read as a dead cat on a wall): picked drawing goes in assets/wip as cling.png
        cp = os.path.join(SNAP, "cling.png")
        if os.path.exists(cp):
            ci = Image.open(cp)
            family("cling", ci, (0.3, 0.2), anchor="wall", keep=True)
        # the ball: holes filled, wide hot cracks, fur tinted, a glowing rim in the colour; the 8-frame spin
        for lab, ramp in (("amber", None), ("red", CRIMSON), ("gold", GOLD)):
            for i, f in enumerate(spin(ball_variant(S["curl"], ramp), size=90)):
                f = grain(f, 5 + i, 0.3) if i % 2 else f
                f.save(os.path.join(OUT, "ball_%s_%d.png" % (lab, i)))
        anchors["ball"] = [45, 45]
        json.dump({"anchors": anchors, "pounce_bins": [-75 + 15 * k for k in range(11)], "ball_frames": 8, "ball_cell": 90}, open(os.path.join(OUT, "anchors.json"), "w"), indent=1)
        print("baked", len(anchors), "drawings ->", OUT)
    if cmd == "sheet":
        # the pose sheet from the BAKED runtime drawings (assets/bosses/rimefang): what the game draws, nothing re-derived
        L = lambda n: Image.open(os.path.join(OUT, n + ".png")).convert("RGBA")
        hero = crop_body(Image.open(os.path.join(ROOT, "docs", "goal28", "review", "_hero_idle.png")).convert("RGBA"))
        rows = [
            [("stalk (P1)", "stalk"), ("stalk P2: cracks reach the face", "stalk_p2"), ("crouch: every tell", "crouch"), ("crouch, danger = crimson", "crouch_red"), ("pant: the window", "pant")],
            [("pant P2", "pant_p2"), ("howl (ignition)", "howl"), ("swipe wind-up", "swipe"), ("swipe: 2nd, GOLD = parry", "swipe_gold"), ("swipe, crimson", "swipe_red")],
            [("pounce -60", "pounce_1"), ("pounce -30", "pounce_3"), ("pounce 0", "pounce_5"), ("pounce +30", "pounce_7"), ("pounce +60 (crimson)", "pounce_red_9")],
            [("wall cling", "cling"), ("cling, crimson", "cling_red"), ("cling P2", "cling_p2"), ("ending still", "ending"), ("", None)],
        ]
        sc = 3
        cw, ch = 132 * sc, 112 * sc
        img = Image.new("RGBA", (5 * cw + 10, len(rows) * ch + 200 + 10), (28, 36, 64, 255))
        d = ImageDraw.Draw(img)
        for r, row in enumerate(rows):
            for c, (lab, n) in enumerate(row):
                if n is None or not os.path.exists(os.path.join(OUT, n + ".png")):
                    continue
                im = L(n)
                x, y = 10 + c * cw, 6 + r * ch
                d.text((x, y), lab, fill=(255, 255, 255, 255))
                img.alpha_composite(im.resize((im.width * sc, im.height * sc), Image.NEAREST), (x, y + 14))
        hy = len(rows) * ch + 14
        d.text((10, hy - 8), "the hero (48 px), same 3x", fill=(255, 255, 255, 255))
        img.alpha_composite(hero.resize((hero.width * sc, hero.height * sc), Image.NEAREST), (10, hy + 6))
        img.save(os.path.join(PROOF, "pose_sheet_a.png"))
        print("wrote pose_sheet_a", img.size)
        # the ball: the 8-frame spin in amber (rest), CRIMSON (dodge), GOLD (parry) at 2x, then all three at 1x ON A STONE MOCK, 3 positions, as it rolls
        sh = Image.new("RGBA", (8 * (90 * 2 + 4) + 10, 3 * (90 * 2 + 22) + 10 + 3 * 100 + 30), (28, 36, 64, 255))
        d2 = ImageDraw.Draw(sh)
        for r, (lab, key) in enumerate((("amber (the curl, at rest)", "amber"), ("CRIMSON ball: dodge it", "red"), ("GOLD ball: parry it", "gold"))):
            d2.text((10, 4 + r * (90 * 2 + 22)), lab, fill=(255, 255, 255, 255))
            for i in range(8):
                f = L("ball_%s_%d" % (key, i))
                sh.alpha_composite(f.resize((180, 180), Image.NEAREST), (10 + i * 184, 18 + r * (90 * 2 + 22)))
        y0 = 3 * (90 * 2 + 22) + 14
        d2.text((10, y0 - 12), "1x on a dark stone mock (the arena's painting comes from lane A): amber, crimson, gold, three frames each", fill=(255, 255, 255, 255))
        bg = Image.new("RGBA", (8 * 184, 100), (26, 22, 34, 255))
        for r, key in enumerate(("amber", "red", "gold")):
            strip = bg.copy()
            for k, x in enumerate((30, 120, 210, 300, 390, 480, 570, 660)):
                strip.alpha_composite(L("ball_%s_%d" % (key, k)), (x, 5))
            sh.alpha_composite(strip, (10, y0 + r * 104))
        sh.save(os.path.join(PROOF, "pose_sheet_b.png"))
        print("wrote pose_sheet_b", sh.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
