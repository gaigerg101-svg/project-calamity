"""Run 55 lane A: tools/r52e/bake52.py's rig bake with three additions for the bake-off (docs/goal55/ANIM_BAKEOFF.md):
  * owner maps: every baked frame also returns which part wrote each pixel (-1 = none), and each part's world transform, so the still-part check
    (a part whose transform did not change between neighbouring drawings must keep identical pixels) can run on any rig clip (tools/r55a/still55.py);
  * drawn parts: a part may carry "layer": <png path, the cell's size> instead of being cut from the source: a NEW rigid part (method ii) is placed
    where it belongs on the cell once, then posed like any other part; the cut part it replaces is dropped with "drop": [part names];
  * every part keeps bake52's keep_top / keep_cols stubs on the body plate.
bake(rig, out_dir) -> list of (image, owner map, {part: (rot, dx, dy) world chain key}).
"""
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


def bake(rig: dict, out_dir: Path | None = None) -> list[tuple[Image.Image, np.ndarray, dict]]:
    src = np.array(Image.open(ROOT / rig["source"]).convert("RGBA"))
    H, W = src.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    owner = np.full((H, W), -1, dtype=np.int32)
    parts = rig["parts"]
    for pi, p in enumerate(parts):
        if p.get("poly") is None or p.get("layer"):
            continue
        sel = bake52.point_in_poly(xx + 0.5, yy + 0.5, p["poly"]) & bake52.colour_mask(src, p.get("colours", "any")) & (owner < 0)
        owner[sel] = pi
    alpha = src[..., 3] > 0
    for pi, p in enumerate(parts):
        if p.get("poly") is None or p.get("layer") or not p.get("islands", True):
            continue
        inpoly = bake52.point_in_poly(xx + 0.5, yy + 0.5, p["poly"])
        free = alpha & (owner < 0) & inpoly
        lab = bake52.label4(free)
        for li in range(1, int(lab.max()) + 1):
            isl = lab == li
            if isl.sum() <= 40:
                owner[isl] = pi
    for pi, p in enumerate(parts):
        if p.get("poly") is None and not p.get("layer"):
            owner[(owner < 0) & alpha] = pi
    dropped = set()
    for p in parts:
        for d in p.get("drop", []):
            dropped.add(d)
    layers: list[np.ndarray] = []
    for pi, p in enumerate(parts):
        if p.get("layer"):
            lay = np.array(Image.open(ROOT / p["layer"]).convert("RGBA"))
            assert lay.shape == src.shape, (p["name"], lay.shape, src.shape)
        else:
            lay = np.zeros_like(src)
            if p["name"] not in dropped:
                lay[owner == pi] = src[owner == pi]
            if p.get("poly") is None:
                for qi, q in enumerate(parts):
                    if q.get("layer") or q.get("poly") is None or q["name"] in dropped and not q.get("stub_when_dropped"):
                        continue
                    kt = q.get("keep_top")
                    if kt:
                        top = min(py for _, py in q["poly"])
                        m2 = (owner == qi) & (yy < top + kt)
                        lay[m2] = src[m2]
                    kc = q.get("keep_cols")
                    if kc:
                        left = min(px for px, _ in q["poly"])
                        m3 = (owner == qi) & (xx < left + kc)
                        lay[m3] = src[m3]
        big = bake52.pack(lay)
        for _ in range(3):
            big = bake52.scale2x(big)
        layers.append(big)
    pal = bake52.palette()
    if rig.get("keep_source_colours"):
        cols = [src[src[..., 3] > 0][:, :3]]
        for p in parts:
            if p.get("layer"):
                la = np.array(Image.open(ROOT / p["layer"]).convert("RGBA"))
                cols.append(la[la[..., 3] > 0][:, :3])
        pal = np.unique(np.concatenate([pal] + [c.astype(np.int32) for c in cols]), axis=0)
    name_ix = {p["name"]: i for i, p in enumerate(parts)}
    out: list[tuple[Image.Image, np.ndarray, dict]] = []
    for fi, fr in enumerate(rig["frames"]):
        def xf(pi: int) -> tuple[float, float, float]:
            k = fr.get(parts[pi]["name"], {})
            return math.radians(float(k.get("rot", 0.0))), float(k.get("dx", 0.0)), float(k.get("dy", 0.0))

        def chain(pi: int) -> list[int]:
            c = []
            q = pi
            while q is not None:
                c.append(q)
                par = parts[q].get("parent")
                q = name_ix[par] if par else None
            return c

        def world(pi: int, x, y):
            for q in chain(pi):
                ang, tx, ty = xf(q)
                px, py = parts[q]["pivot"]
                c, s = math.cos(ang), math.sin(ang)
                x, y = px + (x - px) * c - (y - py) * s + tx, py + (x - px) * s + (y - py) * c + ty
            return x, y

        def inverse(pi: int, x, y):
            for q in reversed(chain(pi)):
                ang, tx, ty = xf(q)
                px, py = parts[q]["pivot"]
                c, s = math.cos(-ang), math.sin(-ang)
                x, y = x - tx, y - ty
                x, y = px + (x - px) * c - (y - py) * s, py + (x - px) * s + (y - py) * c
            return x, y

        canvas = np.zeros((H, W, 4), dtype=np.uint8)
        own = np.full((H, W), -1, dtype=np.int32)
        order = sorted(range(len(parts)), key=lambda i: parts[i].get("z", 0))
        for pi in order:
            sx, sy = inverse(pi, xx + 0.5, yy + 0.5)
            bx = np.floor(sx * 8.0).astype(int)
            by = np.floor(sy * 8.0).astype(int)
            ok = (bx >= 0) & (by >= 0) & (bx < W * 8) & (by < H * 8)
            vals = np.zeros((H, W), dtype=np.uint32)
            vals[ok] = layers[pi][by[ok], bx[ok]]
            px = bake52.unpack(vals)
            m = px[..., 3] > 0
            canvas[m] = px[m]
            own[m] = pi
        joints = [world(name_ix[p["name"]], np.array(float(p["pivot"][0])), np.array(float(p["pivot"][1]))) for p in parts if p.get("parent")]
        before = canvas[..., 3] > 0
        canvas = bake52.cleanup(canvas, pal, [(float(a), float(b)) for a, b in joints])
        own[before & (canvas[..., 3] == 0)] = -1
        g = rig.get("ground")
        shift = 0
        if g is not None:
            ys = np.where(canvas[..., 3] > 0)[0]
            if len(ys):
                shift = int(g) - int(fr.get("lift", 0)) - int(ys.max())
                canvas = np.roll(canvas, shift, axis=0)
                own = np.roll(own, shift, axis=0)
                if shift > 0:
                    canvas[:shift] = 0
                    own[:shift] = -1
                elif shift < 0:
                    canvas[shift:] = 0
                    own[shift:] = -1
        key = {}
        for pi, p in enumerate(parts):
            key[p["name"]] = tuple(round(v, 6) for q in chain(pi) for v in xf(q)) + (shift,)
        im = Image.fromarray(canvas)
        if out_dir is not None:
            out_dir.mkdir(parents=True, exist_ok=True)
            im.save(out_dir / f"rig_{fi:02d}.png")
        out.append((im, own, key))
    return out
