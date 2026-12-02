"""Run 27 lane W, the cliff take 2 (the judge kept take 1 weakly; the lead's notes): Cairnspire's Edge at night.

  python tools/r27/w_cliff.py

* both rocks are sky islands (the opening's world: islands float): each ends in a jagged underside above the plate's foot (600), so the camera
  can ease down past them into open sky = the fall's first frame (CamDrop (320, 780): nothing but the screen-fixed sky);
* the rock: strata (horizontal bedding lines), cracks (random walks), moss in the cracks and on the ledges (dark teal), slab shading (lit top,
  dark foot), moonlit rims on every top/left face (the moon is up and to the right in the sky picture: rims on the top and right faces);
* the academy's lamp post (it lit nothing) is painted out; the crag under the academy is the same rock;
* rain: the space draws a near rain in front of the rock (rooms/story/spaces/story_space.gd, rain_front) leaning with the wind; T's scene
  keeps its own far rain behind.
"""
from __future__ import annotations

import json

import numpy as np
from PIL import Image

from w_kit import GEN, as_array, canvas, ember, fill, key_corner, night_grass, no_gold, paste, rgb, rng, save, stones, value_noise
from w_spaces import FLOOR, OUT, item, manifest

W, H = 640, 600


def rock(w: int, h: int, seed: int, dim: float = 1.0) -> tuple[np.ndarray, dict]:
    """A rock body at native size: bedding (strata lines every 9-16 rows, wavy), vertical joints between them, a few long cracks, moss, slab
    shading. Returns RGBA (opaque everywhere) and the masks the caller lights (rims are added after the silhouette is cut)."""
    r = rng(seed)
    base = rgb("221f33") * dim
    out = np.zeros((h, w, 4), dtype=np.float32)
    nz = value_noise(w, h, 3, seed + 1)
    nz2 = value_noise(w, h, 17, seed + 2)
    out[..., :3] = base[None, None, :] + ((nz - 0.5) * 7 + (nz2 - 0.5) * 12)[..., None] * dim
    out[..., 3] = 255
    xs = np.arange(w)
    # strata: wavy bedding lines; each bed lit at its top row, darker at its foot
    y = int(r.integers(2, 8))
    beds = []
    while y < h:
        beds.append(y)
        y += int(r.integers(9, 17))
    wave = (3 * np.sin(xs / float(r.uniform(30, 60))) + 2 * value_noise(w, 1, 23, seed + 3)[0] * 2).astype(int)
    line = np.zeros((h, w), dtype=bool)
    top = np.zeros((h, w), dtype=bool)
    for by in beds:
        yy = np.clip(by + wave, 0, h - 1)
        line[yy, xs] = True
        top[np.clip(yy + 1, 0, h - 1), xs] = True
        foot = np.clip(yy - 1, 0, h - 1)
        out[foot, xs, :3] *= 0.8
    # joints: short vertical cracks inside each bed, staggered
    for i, by in enumerate(beds[:-1]):
        nb = beds[i + 1]
        x = int(r.integers(0, 30))
        while x < w:
            yy0 = by + int(wave[x]) + 1
            yy1 = nb + int(wave[x])
            xx = x
            for yy in range(max(0, yy0), min(h, yy1)):
                if 0 <= xx < w:
                    line[yy, xx] = True
                xx += int(r.integers(-1, 2)) if r.random() < 0.3 else 0
            x += int(r.integers(28, 72))
    # long cracks through several beds
    for _ in range(max(3, w // 60)):
        x, yy = float(r.integers(0, w)), float(r.integers(0, h // 2))
        for _k in range(int(r.integers(40, 120))):
            ix, iy = int(x), int(yy)
            if 0 <= ix < w and 0 <= iy < h:
                line[iy, ix] = True
            x += float(r.uniform(-1.2, 1.2))
            yy += 1
    out[line, :3] = rgb("0e0c18") * dim + 4
    out[top & ~line, :3] = out[top & ~line, :3] * 1.18 + 6 * dim
    # moss: in the cracks' shoulders and along some bed tops, upper rock only
    moss = (nz2 > 0.62) & (top | np.roll(line, 1, axis=1)) & ~line
    moss &= (np.arange(h)[:, None] < h * 0.55)
    out[moss, :3] = rgb("26413c") * dim
    return out, {"line": line}


def cut(rk: np.ndarray, mask: np.ndarray) -> np.ndarray:
    o = rk.copy()
    o[~mask, 3] = 0
    return o


def rims(a: np.ndarray, col: np.ndarray, side: str = "right") -> None:
    """Moonlit rims on the silhouette: every opaque pixel whose upper neighbour is empty (2 px) or whose neighbour on the moon's side is."""
    op = a[..., 3] > 0
    up = op & ~np.roll(op, 1, axis=0)
    up2 = op & ~np.roll(op, 2, axis=0) & ~up
    sx = -1 if side == "right" else 1
    sd = op & ~np.roll(op, sx, axis=1)
    a[up, :3] = col
    a[up2, :3] = a[up2, :3] * 0.5 + col * 0.5
    a[sd & ~up, :3] = a[sd & ~up, :3] * 0.45 + col * 0.55


def underside(x0: int, x1: int, y_top: int, y_deep: int, seed: int) -> np.ndarray:
    """The bottom row of a sky island for each column in [x0, x1): shallow at both ends, deepest a third in, jagged (stalactite teeth)."""
    r = rng(seed)
    n = x1 - x0
    t = np.linspace(0, 1, n)
    prof = y_top + (y_deep - y_top) * np.sin(np.pi * np.clip(t * 1.1, 0, 1)) ** 0.8
    jag = value_noise(n, 1, 5, seed)[0] * 22 + value_noise(n, 1, 2, seed + 1)[0] * 8
    teeth = np.zeros(n)
    x = 0
    while x < n:
        wdt = int(r.integers(5, 14))
        depth = float(r.integers(6, 26))
        for k in range(wdt):
            if x + k < n:
                teeth[x + k] = depth * (1 - abs(k - wdt / 2) / (wdt / 2))
        x += wdt + int(r.integers(4, 18))
    return (prof + jag + teeth).astype(int)


def build(edge_x: int = 412) -> None:
    r = rng(301)
    # ---- far: the academy across the gap on its own island
    far = canvas(W, H)
    cs = key_corner(Image.open(GEN / "cliff_cairnspire.png"), 14)
    ca = as_array(cs)
    ca[..., :3] *= np.array([0.8, 0.8, 0.95], dtype=np.float32)
    ca[:188, :48, 3] = 0  # the lamp post on the crag's lip: it lit nothing (the lead), painted out
    CX = 404
    FOOT = 190
    castle = ca[:FOOT].copy()
    rims(castle, rgb("4a4878"), "right")
    paste(far, castle, CX, 96)
    row_on = np.nonzero(ca[FOOT - 1, :, 3] > 0)[0]
    lft = CX + int(row_on.min()) - 4
    crag_rk, _ = rock(W, H, 311, dim=0.78)
    bottom = underside(lft, W, 380, 560, 312)
    m = np.zeros((H, W), dtype=bool)
    edge = lft
    topn = value_noise(W, 1, 4, 313)[0]
    for y in range(96 + FOOT - 12, H):
        edge = int(np.clip(edge + int(r.integers(-1, 2)) + (1 if y % 5 == 0 else 0), lft - 6, lft + 40))
        for x in range(edge, W):
            if y < bottom[x - lft] and y >= 96 + FOOT - 9 + int(topn[x] * 7):  # a ragged top over the castle's foot: no seam
                m[y, x] = True
    crag = cut(crag_rk, m)
    rims(crag, rgb("4a4672") * 0.85, "right")
    rims(crag[:, ::-1], rgb("3a365a"), "right")  # the left (gap) side a dimmer rim
    paste(far, crag, 0, 0)
    no_gold(far)
    fe = canvas(W, H)
    f = far[..., :3]
    lt = (f[..., 0] > 120) & (f[..., 0] > f[..., 2] + 20) & (far[..., 3] > 0)
    fe[lt] = far[lt]
    ember(fe)
    # ---- play: his island, the grass ledge on top, the face under the Edge, the underside below
    play = canvas(W, H)
    ce = key_corner(Image.open(GEN / "cliff_edge.png"), 14)
    a = as_array(ce)
    night_grass(a)
    a[..., :3] *= np.array([0.7, 0.68, 0.82], dtype=np.float32)
    am = a[..., 3] > 0
    grass_top = int(np.nonzero(am.any(axis=1))[0][0])
    band = a[grass_top:grass_top + 14]
    bon = np.nonzero(band[8, :, 3] > 0)[0]
    right = int(bon.max())
    oy = FLOOR - 4
    rk, _ = rock(W, H, 321, dim=1.0)
    bot = underside(-40, edge_x + 10, 470, 590, 322)
    m = np.zeros((H, W), dtype=bool)
    x_end = edge_x
    for y in range(oy + 8, H):
        if y > oy + 16:
            lean = -1 if (y // 37) % 3 == 0 else (1 if (y // 37) % 3 == 2 else 0)
            x_end = int(np.clip(x_end + int(r.integers(-2, 3)) + lean, edge_x - 90, edge_x + 2))
            if x_end <= edge_x - 88:
                x_end += 3
        for x in range(0, min(W, x_end)):
            if y < bot[x + 40]:
                m[y, x] = True
    body = cut(rk, m)
    rims(body, rgb("5a5486"), "right")
    paste(play, body, 0, 0)
    seg = band[:, 30:right + 1]
    sw = seg.shape[1]
    x = edge_x - sw
    while x > -sw:
        paste(play, seg, x, oy)
        x -= sw - 6
    # wet: the walk line's stones catch the moon (a 1 px sheen under the grass, broken)
    for x in range(0, edge_x - 2):
        if (x * 7) % 11 < 6 and play[oy + 9, x, 3] > 0:
            play[oy + 9, x, :3] = play[oy + 9, x, :3] * 0.5 + rgb("6a6494") * 0.5
    no_gold(play)
    sp = OUT / "cliff"
    save(far, sp / "far.png")
    save(fe, sp / "far_emit.png")
    save(play, sp / "play.png")
    items = [item("ledge_1", "gen:cliff_edge + code:rock", "structure", [0, FLOOR - 4, edge_x, H - FLOOR + 4], cls="structure"),
             item("cairnspire", "gen:cliff_cairnspire + code:rock", "building", [CX, 96, W - CX, H - 96], layer="far", cls="structure")]
    m2 = manifest("cliff", 640, items, True, {"far": 640}, made="tools/r27/w_cliff.py (Run 27 lane W, take 2)")
    m2["edge_x"] = edge_x
    m2["islands"] = "both rocks end in jagged undersides above y 600: below them, open sky (CamDrop (320, 780) = the fall's first frame)"
    (sp / "props.json").write_text(json.dumps(m2, indent=1))
    print("cliff take 2")


if __name__ == "__main__":
    build()
