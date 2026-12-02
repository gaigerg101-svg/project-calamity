"""Run 38 W: rock by role (docs/goal38/WORLD_RULES.md R7). GG, 20 Nov: "the rock is one brick-like texture on every block". Three procedural rocks, palette colours only (the belltower blues + the dream violets,
the ice a little cooler), each tileable across (period W) and mirrored down by snow_blocks.mirror:
  slate  layered strata of different thickness (7-22 px), warped by a slow wave, broken vertical joints inside a layer, a light top edge and a dark underside to every layer, a few chips
  slab   irregular chiselled facets (jittered-Voronoi cells stretched wide): flat tone per facet, a dark seam between facets, a lit upper-left edge; no rows, no mortar, never a brick
  glaze  ice-glazed rock: the slate under a cool glaze: long pale vertical drip streaks, a few frozen pools (flat light patches)
Deterministic by seed. np arrays (H, W, 3) uint8.
"""
from __future__ import annotations

import math

import numpy as np

from snowkit import Pal, _names, hx

W, H = 256, 192
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
_CACHE: dict[str, np.ndarray] = {}

# ramp, darkest -> lightest (belltower 02 .. 09; indices used below)
RAMP = [hx(c) for c in ("1a2142", "222b54", "2c3764", "394572", "4a577f", "5e6a90", "767f9e", "8f8aa0")]
GLAZE = [hx(c) for c in ("222b54", "2c3764", "394572", "4a577f", "5e6a90", "767f9e", "8f8aa0")]


def _periodic_wave(x: np.ndarray, rng: np.random.RandomState, terms: int = 3) -> np.ndarray:
    out = np.zeros_like(x, dtype=np.float32)
    for k in range(1, terms + 1):
        out += rng.uniform(1.5, 5.0) / k * np.sin(2 * math.pi * (x * rng.randint(1, 4) / W + rng.uniform(0, 1)))
    return out


def slate(seed: int = 1, wave: float = 1.2, thick: tuple = (7, 23)) -> np.ndarray:
    rng = np.random.RandomState(seed)
    ys, xs = np.mgrid[0:H, 0:W]
    wy = ys + _periodic_wave(xs[0], rng)[None, :] * wave
    edges = [0.0]
    while edges[-1] < H + 40:
        edges.append(edges[-1] + rng.randint(thick[0], thick[1]))
    edges = np.array(edges)
    layer = np.searchsorted(edges, wy, side="right") - 1
    tone = np.clip(np.cumsum(rng.choice([-1, 0, 0, 1], size=len(edges))) + 3, 1, 5)
    idx = tone[layer].astype(np.int32)
    top = wy - edges[layer]
    thick = (np.diff(np.append(edges, edges[-1] + 12))[layer]).astype(np.float32)
    idx = np.where(top < 2, idx + 1, idx)
    idx = np.where(top > thick - 2, idx - 1, idx)
    # joints: broken vertical lines inside a layer
    for li in range(len(edges) - 1):
        for _ in range(rng.randint(0, 3)):
            jx = rng.randint(0, W)
            lean = rng.choice([-1, 0, 1])
            m = (layer == li) & (((xs - jx - (top * 0.12 * lean).astype(np.int32)) % W) == 0) & (rng.rand(H, W) > 0.12)
            idx = np.where(m, idx - 2, idx)
    # chips
    chip = (rng.rand(H, W) > 0.985)
    idx = np.where(chip, idx + rng.choice([-1, 1], size=(H, W)), idx)
    # a Bayer dither on layer tops so a layer's edge is not a ruler line
    near = (top >= 2) & (top < 4) & (BAY[ys % 4, xs % 4] < 0.5)
    idx = np.where(near, idx + 1, idx)
    idx = np.clip(idx, 0, len(RAMP) - 1)
    return np.array(RAMP, dtype=np.uint8)[idx]


def slab(seed: int = 2) -> np.ndarray:
    rng = np.random.RandomState(seed)
    cw, ch = 118.0, 30.0
    pts = []
    for gy in range(-1, int(H / ch) + 2):
        for gx in range(int(W / cw)):
            pts.append(((gx + rng.uniform(0.1, 0.9)) * cw, (gy + rng.uniform(0.1, 0.9)) * ch))
    pts = np.array(pts)
    ys, xs = np.mgrid[0:H, 0:W]
    wx_ = (3.5 * np.sin(ys / 9.0 + xs / 31.0) + 2.0 * np.sin(xs / 7.0)).astype(np.float32)  # warped edges: no straight facet lines
    wy_ = (3.0 * np.sin(xs / 13.0 + ys / 17.0)).astype(np.float32)
    best = np.full((H, W), 1e9, dtype=np.float32)
    second = np.full((H, W), 1e9, dtype=np.float32)
    who = np.zeros((H, W), dtype=np.int32)
    for i, (px, py) in enumerate(pts):
        for off in (-W, 0, W):
            dx = (xs + wx_ - (px + off)) * 0.42
            dy = (ys + wy_ - py) * 1.0
            d = np.sqrt(dx * dx + dy * dy)
            upd = d < best
            second = np.where(upd, best, np.minimum(second, d))
            who = np.where(upd, i, who)
            best = np.where(upd, d, best)
    tone = (rng.rand(len(pts)) * 3.2 + 2.0).astype(np.int32)  # 2..5
    idx = tone[who].astype(np.int32)
    seam = (second - best) < 1.3
    idx = np.where(seam, 0, idx)
    # a lit upper-left edge inside a facet: pixels whose facet centre is below-right of them
    cx, cy = pts[who][..., 0], pts[who][..., 1]
    lit = (~seam) & ((second - best) < 3.6) & ((xs - cx) * 0.42 + (ys - cy) < 0)
    idx = np.where(lit, idx + 1, idx)
    shade = (~seam) & ((second - best) < 3.6) & ((xs - cx) * 0.42 + (ys - cy) > 0)
    idx = np.where(shade, idx - 1, idx)
    # gentle facet shading: a Bayer step toward the facet's lower edge
    idx = np.where((ys - cy > 8) & (BAY[ys % 4, xs % 4] < 0.35), idx - 1, idx)
    idx = np.clip(idx, 0, len(RAMP) - 1)
    return np.array(RAMP, dtype=np.uint8)[idx]


def glaze(seed: int = 3) -> np.ndarray:
    base = slate(seed + 10, wave=0.3, thick=(11, 31)).astype(np.int32)
    rng = np.random.RandomState(seed)
    # cooler: re-map the slate's value to the glaze ramp, then streaks
    lum = (0.299 * base[..., 0] + 0.587 * base[..., 1] + 0.114 * base[..., 2])
    q = np.clip(((lum - 34.0) / 110.0 * (len(GLAZE) - 2)).astype(np.int32), 0, len(GLAZE) - 3)
    idx = q.copy()
    ys, xs = np.mgrid[0:H, 0:W]
    for _ in range(14):  # a drip streak: a long vertical pale line, 1-2 px, broken
        sx = rng.randint(0, W)
        sy = rng.randint(0, H)
        ln = rng.randint(30, 110)
        for k in range(ln):
            y = sy + k
            if y >= H:
                break
            if rng.rand() > 0.12:
                idx[y, (sx + int(2 * math.sin(k / 17.0))) % W] = min(len(GLAZE) - 1, idx[y, (sx + int(2 * math.sin(k / 17.0))) % W] + 3)
    for _ in range(5):  # a frozen pool: a flat light patch with a dither edge
        px, py = rng.randint(0, W), rng.randint(0, H)
        rx, ry = rng.randint(10, 24), rng.randint(3, 7)
        m = (((xs - px) / rx) ** 2 + ((ys - py) / ry) ** 2) < 1.0
        idx = np.where(m, np.minimum(len(GLAZE) - 2, idx + 2), idx)
    return np.array(GLAZE, dtype=np.uint8)[np.clip(idx, 0, len(GLAZE) - 1)]


def get(kind: str) -> np.ndarray:
    """RGBA (H, W, 4) of the named rock (cached)."""
    if kind not in _CACHE:
        rgb = {"slate": slate, "slab": slab, "glaze": glaze}[kind]()
        out = np.zeros((H, W, 4), dtype=np.uint8)
        out[..., :3] = rgb
        out[..., 3] = 255
        _CACHE[kind] = out
    return _CACHE[kind]


def kind_for(scene: str, wx: int, rise: int, wd: int) -> str:
    """Rock by role: the Fir Line's low blocks are slate, tall faces and the Cairn Trail's cliffs are slab, the Cairn Trail's far end (near the falls) and the Ridge's high cliffs glaze."""
    h = ((wx // 70) * 2654435761 >> 7) % 7
    if scene == "ridge":
        return ("slab", "slate", "glaze")[h % 3]
    if scene == "trail":
        if wx > 9200:
            return ("glaze", "slate", "slab")[h % 3]
        return ("slate", "slab", "slate", "slab", "slate", "glaze", "slab")[h]
    return ("slab", "slate")[h % 2]


if __name__ == "__main__":
    from PIL import Image
    for k in ("slate", "slab", "glaze"):
        Image.fromarray(get(k)).resize((W * 3, H * 3), Image.NEAREST).save(f"rock_{k}.png")
