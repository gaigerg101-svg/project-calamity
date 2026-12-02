"""Run 52 E: a COPY of tools/rig/rig_bake.py with one addition: a part may carry "keep_top": N (the body plate keeps the top N rows of that limb).
Run 20 C: rig-and-bake for pixel art (the pipeline test, method 1).

Cut one native drawing into parts on pivots, pose the parts per frame with real easing and secondary motion, and bake each
frame back to native pixels offline:
  * RotSprite-style rotation: the part is upscaled 8x by Scale2x three times (keeps edges and colour clusters), each output
    pixel samples the 8x image at its inverse-rotated centre (nearest), so no new colours appear and lines stay 1 px.
  * every pixel is snapped to art/palette.json (master + extended);
  * outline clean-up: lone pixels dropped, a 1-px ink outline closed where a joint opened a gap to the background.
Zero-mixel holds: the game only ever shows the baked native frames (rotation happens here, never in Godot).

Usage: python tools/rig/rig_bake.py <rig.json> <out_dir>
The rig file: {"source": png, "parts": [{"name", "poly": [[x,y]...], "colours": "pale|brown|any|not_pale", "pivot": [x,y],
"parent": name|null, "z": int}], "frames": [{"<part>": {"rot": deg, "dx": px, "dy": px}}...]}.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def palette() -> np.ndarray:
    d = json.loads((ROOT / "art/palette.json").read_text(encoding="utf-8"))
    cols: list[tuple[int, int, int]] = []

    def walk(o: object) -> None:
        if isinstance(o, dict):
            h = o.get("hex")
            if isinstance(h, str) and h.startswith("#") and len(h) == 7:
                cols.append(tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)))
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                if isinstance(v, str) and v.startswith("#") and len(v) == 7:
                    cols.append(tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)))
                else:
                    walk(v)

    walk(d)
    return np.array(sorted(set(cols)), dtype=np.int32)


def scale2x(a: np.ndarray) -> np.ndarray:
    """EPX / Scale2x on a packed uint32 image."""
    p = np.pad(a, 1, mode="edge")
    B = p[:-2, 1:-1]
    D = p[1:-1, :-2]
    E = p[1:-1, 1:-1]
    F = p[1:-1, 2:]
    H = p[2:, 1:-1]
    e0 = np.where((D == B) & (B != F) & (D != H), D, E)
    e1 = np.where((B == F) & (B != D) & (F != H), F, E)
    e2 = np.where((D == H) & (D != B) & (H != F), D, E)
    e3 = np.where((H == F) & (D != H) & (B != F), F, E)
    out = np.empty((a.shape[0] * 2, a.shape[1] * 2), dtype=a.dtype)
    out[0::2, 0::2] = e0
    out[0::2, 1::2] = e1
    out[1::2, 0::2] = e2
    out[1::2, 1::2] = e3
    return out


def pack(rgba: np.ndarray) -> np.ndarray:
    r = rgba.astype(np.uint32)
    return (r[..., 0] << 24) | (r[..., 1] << 16) | (r[..., 2] << 8) | r[..., 3]


def unpack(u: np.ndarray) -> np.ndarray:
    return np.stack([(u >> 24) & 255, (u >> 16) & 255, (u >> 8) & 255, u & 255], axis=-1).astype(np.uint8)


def point_in_poly(x: np.ndarray, y: np.ndarray, poly: list[list[float]]) -> np.ndarray:
    inside = np.zeros(x.shape, dtype=bool)
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        cond = ((yi > y) != (yj > y)) & (x < (xj - xi) * (y - yi) / ((yj - yi) if yj != yi else 1e-9) + xi)
        inside ^= cond
        j = i
    return inside


PALE = {(0xf4, 0xee, 0xe0), (0xb8, 0xa5, 0x8a), (0xd9, 0xcb, 0xb0), (0xf8, 0xf2, 0xe0)}
BROWN = {(0x9c, 0x6a, 0x42), (0x6b, 0x42, 0x30), (0x3b, 0x22, 0x1f)}
INK = {(0x0b, 0x09, 0x12), (0x1a, 0x15, 0x26), (0x2e, 0x27, 0x42), (0x23, 0x20, 0x2b)}


def colour_mask(rgba: np.ndarray, kind: str) -> np.ndarray:
    rgb = [tuple(int(c) for c in p) for p in rgba[..., :3].reshape(-1, 3)]
    def m(s: set[tuple[int, int, int]]) -> np.ndarray:
        return np.array([c in s for c in rgb]).reshape(rgba.shape[:2])
    a = rgba[..., 3] > 0
    if kind == "pale":
        base = m(PALE) | m(INK) | m({(0x76, 0x6c, 0x98), (0x4a, 0x41, 0x66), (0x6b, 0x4c, 0x8a), (0xb5, 0xb4, 0xd0)})
    elif kind == "brown":
        base = m(BROWN) | m(INK) | m({(0x4a, 0x41, 0x66), (0x7a, 0x3f, 0x48), (0x4a, 0x4e, 0x5c)})
    elif kind == "not_pale":
        base = ~m(PALE)
    elif kind == "not_orange":  # Run 52 E: a limb never claims the harness (orange) pixels that sit in its polygon: they stay on the body
        base = ~((rgba[..., 0].astype(int) > rgba[..., 1].astype(int) + 40) & (rgba[..., 0] > 90))
    else:
        base = np.ones(a.shape, dtype=bool)
    return base & a


def bake(rig: dict, out_dir: Path) -> list[Path]:
    src = np.array(Image.open(ROOT / rig["source"]).convert("RGBA"))
    H, W = src.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    owner = np.full((H, W), -1, dtype=np.int32)
    parts = rig["parts"]
    # limbs first (explicit polygons), the body takes what is left
    for pi, p in enumerate(parts):
        if p.get("poly") is None:
            continue
        sel = point_in_poly(xx + 0.5, yy + 0.5, p["poly"]) & colour_mask(src, p.get("colours", "any")) & (owner < 0)
        owner[sel] = pi
    # stray bits: a small body-owned island inside a limb's polygon (claw tips, a toe's outline) goes with that limb
    alpha = src[..., 3] > 0
    for pi, p in enumerate(parts):
        if p.get("poly") is None or not p.get("islands", True):
            continue
        inpoly = point_in_poly(xx + 0.5, yy + 0.5, p["poly"])
        free = alpha & (owner < 0) & inpoly
        lab = label4(free)
        for li in range(1, int(lab.max()) + 1):
            isl = lab == li
            if isl.sum() <= 40:
                owner[isl] = pi
    rest = [pi for pi, p in enumerate(parts) if p.get("poly") is None]
    for pi in rest:
        owner[(owner < 0) & (src[..., 3] > 0)] = pi
    layers: list[np.ndarray] = []
    for pi in range(len(parts)):
        lay = np.zeros_like(src)
        lay[owner == pi] = src[owner == pi]
        if parts[pi].get("poly") is None:  # Run 52 E: the body plate keeps a stub (the top `keep_top` rows) of every limb that asks for it, so a swung limb leaves no hole at its joint
            for qi, q in enumerate(parts):
                kt = q.get("keep_top")
                if kt and q.get("poly") is not None:
                    top = min(py for _, py in q["poly"])
                    m2 = (owner == qi) & (yy < top + kt)
                    lay[m2] = src[m2]
                kc = q.get("keep_cols")  # Run 52 E: the body plate also keeps the leftmost `keep_cols` columns of the part (a head that tips away from its neck leaves no hole)
                if kc and q.get("poly") is not None:
                    left = min(px for px, _ in q["poly"])
                    m3 = (owner == qi) & (xx < left + kc)
                    lay[m3] = src[m3]
        big = pack(lay)
        for _ in range(3):
            big = scale2x(big)
        layers.append(big)
    pal = palette()
    if rig.get("keep_source_colours"):  # Run 45 M: a shipped enemy sheet is not on the global palette: its own colours stay exact (the new clips must match its idle / hurt / death)
        sc = src[src[..., 3] > 0][:, :3].astype(np.int32)
        pal = np.unique(np.concatenate([pal, sc]), axis=0)
    out_dir.mkdir(parents=True, exist_ok=True)
    paths: list[Path] = []
    name_ix = {p["name"]: i for i, p in enumerate(parts)}
    for fi, fr in enumerate(rig["frames"]):
        # world transform per part: parent chain (rotation about own pivot, then the parent's)
        def xf(pi: int) -> tuple[float, float, float]:
            p = parts[pi]
            k = fr.get(p["name"], {})
            ang = math.radians(float(k.get("rot", 0.0)))
            tx, ty = float(k.get("dx", 0.0)), float(k.get("dy", 0.0))
            return ang, tx, ty

        def world(pi: int, x: np.ndarray, y: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
            # forward map of a source point through the part's chain
            chain = []
            q = pi
            while q is not None:
                chain.append(q)
                par = parts[q].get("parent")
                q = name_ix[par] if par else None
            for q in chain:
                ang, tx, ty = xf(q)
                px, py = parts[q]["pivot"]
                c, s = math.cos(ang), math.sin(ang)
                x, y = px + (x - px) * c - (y - py) * s + tx, py + (x - px) * s + (y - py) * c + ty
            return x, y

        def inverse(pi: int, x: np.ndarray, y: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
            chain = []
            q = pi
            while q is not None:
                chain.append(q)
                par = parts[q].get("parent")
                q = name_ix[par] if par else None
            for q in reversed(chain):
                ang, tx, ty = xf(q)
                px, py = parts[q]["pivot"]
                c, s = math.cos(-ang), math.sin(-ang)
                x, y = x - tx, y - ty
                x, y = px + (x - px) * c - (y - py) * s, py + (x - px) * s + (y - py) * c
            return x, y

        canvas = np.zeros((H, W, 4), dtype=np.uint8)
        order = sorted(range(len(parts)), key=lambda i: parts[i].get("z", 0))
        for pi in order:
            sx, sy = inverse(pi, xx + 0.5, yy + 0.5)
            bx = np.floor(sx * 8.0).astype(int)
            by = np.floor(sy * 8.0).astype(int)
            ok = (bx >= 0) & (by >= 0) & (bx < W * 8) & (by < H * 8)
            vals = np.zeros((H, W), dtype=np.uint32)
            vals[ok] = layers[pi][by[ok], bx[ok]]
            px = unpack(vals)
            m = px[..., 3] > 0
            canvas[m] = px[m]
        joints = [world(name_ix[p['name']], np.array(float(p['pivot'][0])), np.array(float(p['pivot'][1]))) for p in parts if p.get('parent')]
        canvas = cleanup(canvas, pal, [(float(a), float(b)) for a, b in joints])
        g = rig.get("ground")
        if g is not None:  # feet on the ground line, minus this frame's lift (the airborne frames of a bound)
            ys = np.where(canvas[..., 3] > 0)[0]
            if len(ys):
                shift = int(g) - int(fr.get("lift", 0)) - int(ys.max())
                canvas = np.roll(canvas, shift, axis=0)
                if shift > 0:
                    canvas[:shift] = 0
                elif shift < 0:
                    canvas[shift:] = 0
        p = out_dir / f"rig_{fi:02d}.png"
        Image.fromarray(canvas).save(p)
        paths.append(p)
    return paths


def label4(m: np.ndarray) -> np.ndarray:
    lab = np.zeros(m.shape, dtype=np.int32)
    n = 0
    H, W = m.shape
    for y in range(H):
        for x in range(W):
            if m[y, x] and lab[y, x] == 0:
                n += 1
                st = [(y, x)]
                lab[y, x] = n
                while st:
                    cy, cx = st.pop()
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < H and 0 <= nx < W and m[ny, nx] and lab[ny, nx] == 0:
                            lab[ny, nx] = n
                            st.append((ny, nx))
    return lab


def cleanup(c: np.ndarray, pal: np.ndarray, joints: list[tuple[float, float]]) -> np.ndarray:
    a = c[..., 3] > 0
    c[..., 3] = np.where(a, 255, 0)
    # palette snap
    rgb = c[..., :3].reshape(-1, 3).astype(np.int32)
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    c[..., :3] = pal[d.argmin(1)].reshape(c.shape[0], c.shape[1], 3).astype(np.uint8)
    # lone pixels: no 8-neighbour
    p = np.pad(a, 1)
    n8 = sum(np.roll(np.roll(p, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx)[1:-1, 1:-1]
    lone = a & (n8 == 0)
    c[lone] = 0
    a = c[..., 3] > 0
    # close the outline: a light body pixel touching the background (4-neighbour) becomes ink
    lum = c[..., :3].astype(np.int32).sum(-1)
    p = np.pad(a, 1)
    edge4 = ~(np.roll(p, 1, 0) & np.roll(p, -1, 0) & np.roll(p, 1, 1) & np.roll(p, -1, 1))[1:-1, 1:-1]
    light = lum > 3 * 150
    near = np.zeros(a.shape, dtype=bool)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    for jx, jy in joints:
        near |= (xx - jx) ** 2 + (yy - jy) ** 2 <= 49.0
    fix = a & edge4 & light & near  # only where a joint can open a gap; the drawing's own light edges (hair, halo) stay
    c[fix, :3] = (0x0b, 0x09, 0x12)
    return c


if __name__ == "__main__":
    rig = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    for q in bake(rig, Path(sys.argv[2])):
        print(q)
