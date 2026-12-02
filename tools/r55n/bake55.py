"""Run 55 lane N: rig-and-bake from LAYERS (one RGBA image per part, all in the same cell coordinates), so parts may overlap: a plate painted in
behind an arm (PixelLab inpaint) and the arm itself are two layers. Everything else is tools/r52e/bake52.py (RotSprite 8x Scale2x, nearest
sampling, palette snap, joint outline close, feet on the ground line): no new colours, no redraw between frames (a part that did not move keeps
identical pixels).
bake_layers(layers, parts, frames, ground=None, pal=None) -> [np.ndarray HxWx4]
  layers: {"<part>": rgba, "<part>@<variant>": rgba (a drawn swap, picked per frame with "img": "<variant>")}
  parts:  [{"name", "pivot": [x, y], "parent": name | None, "z": int}]
  frames: [{"<part>": {"rot": deg, "dx": px, "dy": px, "img": variant, "hide": bool, "z": int}}]; "lift": px (airborne)
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
import bake52  # noqa: E402


def _big(lay: np.ndarray) -> np.ndarray:
    b = bake52.pack(lay)
    for _ in range(3):
        b = bake52.scale2x(b)
    return b


def bake_layers(layers: dict, parts: list[dict], frames: list[dict], ground: int | None = None, pal: np.ndarray | None = None,
                snap: bool = True, shifts: list[int] | None = None) -> list[np.ndarray]:
    """shifts (optional out list): the vertical shift each frame got from the ground clamp (add it to a world point of that frame)."""
    any_lay = next(iter(layers.values()))
    H, W = any_lay.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    big = {k: _big(v) for k, v in layers.items()}
    if pal is None:
        pal = bake52.palette()
        cols = [v[v[..., 3] > 0][:, :3].astype(np.int32) for v in layers.values()]
        pal = np.unique(np.concatenate([pal] + cols), axis=0)
    ix = {p["name"]: i for i, p in enumerate(parts)}
    out: list[np.ndarray] = []
    for fr in frames:
        def xf(pi: int) -> tuple[float, float, float]:
            k = fr.get(parts[pi]["name"], {})
            return math.radians(float(k.get("rot", 0.0))), float(k.get("dx", 0.0)), float(k.get("dy", 0.0))

        def chain(pi: int) -> list[int]:
            c = []
            q: int | None = pi
            while q is not None:
                c.append(q)
                par = parts[q].get("parent")
                q = ix[par] if par else None
            return c

        def world(pi: int, x: float, y: float) -> tuple[float, float]:
            for q in chain(pi):
                ang, tx, ty = xf(q)
                px, py = parts[q]["pivot"]
                c, s = math.cos(ang), math.sin(ang)
                x, y = px + (x - px) * c - (y - py) * s + tx, py + (x - px) * s + (y - py) * c + ty
            return x, y

        def inverse(pi: int, x: np.ndarray, y: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
            for q in reversed(chain(pi)):
                ang, tx, ty = xf(q)
                px, py = parts[q]["pivot"]
                c, s = math.cos(-ang), math.sin(-ang)
                x, y = x - tx, y - ty
                x, y = px + (x - px) * c - (y - py) * s, py + (x - px) * s + (y - py) * c
            return x, y

        canvas = np.zeros((H, W, 4), dtype=np.uint8)
        order = sorted(range(len(parts)), key=lambda i: int(fr.get(parts[i]["name"], {}).get("z", parts[i].get("z", 0))))
        for pi in order:
            nm = parts[pi]["name"]
            k = fr.get(nm, {})
            if k.get("hide"):
                continue
            key = nm + ("@" + k["img"] if k.get("img") else "")
            if key not in big:
                continue
            sx, sy = inverse(pi, xx + 0.5, yy + 0.5)
            bx = np.floor(sx * 8.0).astype(int)
            by = np.floor(sy * 8.0).astype(int)
            ok = (bx >= 0) & (by >= 0) & (bx < W * 8) & (by < H * 8)
            vals = np.zeros((H, W), dtype=np.uint32)
            vals[ok] = big[key][by[ok], bx[ok]]
            px = bake52.unpack(vals)
            m = px[..., 3] > 0
            canvas[m] = px[m]
        joints = [world(ix[p["name"]], float(p["pivot"][0]), float(p["pivot"][1])) for p in parts if p.get("parent")]
        if snap:
            canvas = bake52.cleanup(canvas, pal, joints)
        shift = 0
        if ground is not None:
            ys = np.where(canvas[..., 3] > 0)[0]
            if len(ys):
                shift = int(ground) - int(fr.get("lift", 0)) - int(ys.max())
                if fr.get("no_ground"):
                    shift = 0
                else:
                    canvas = np.roll(canvas, shift, axis=0)
                    if shift > 0:
                        canvas[:shift] = 0
                    elif shift < 0:
                        canvas[shift:] = 0
        if shifts is not None:
            shifts.append(shift)
        out.append(canvas)
    return out


def world_point(parts: list[dict], fr: dict, part: str, p: tuple[float, float]) -> tuple[float, float]:
    """Where a point of `part` (cell coordinates at rest) lands in frame `fr` (before the ground clamp): the bake's own forward map."""
    ix = {q["name"]: i for i, q in enumerate(parts)}
    x, y = float(p[0]), float(p[1])
    q: int | None = ix[part]
    while q is not None:
        k = fr.get(parts[q]["name"], {})
        ang = math.radians(float(k.get("rot", 0.0)))
        px, py = parts[q]["pivot"]
        c, s = math.cos(ang), math.sin(ang)
        x, y = px + (x - px) * c - (y - py) * s + float(k.get("dx", 0.0)), py + (x - px) * s + (y - py) * c + float(k.get("dy", 0.0))
        par = parts[q].get("parent")
        q = ix[par] if par else None
    return x, y
