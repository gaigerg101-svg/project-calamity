"""Run 49 R: bake poses of the layered Rimefang rig to native pixels (the RotSprite bake of tools/rig/rig_bake.py, reading each part from
its OWN layer PNG, painting in z order, on a canvas that may be taller than the source cell).

  * RotSprite-style: each layer upscaled 8x with Scale2x x3 (edges and colour clusters kept); each output pixel samples the 8x layer at
    its inverse-transformed centre (nearest), so no new colours appear and lines stay 1 px. Rotation / squash happen HERE, never in Godot.
  * a pose is {part: {"rot": deg, "dx": px, "dy": px, "sx": 1.0, "sy": 1.0}}; a part's transform is about its own pivot and composes
    with its parent chain (forward kinematics, the same as rig_bake.py).
  * output alpha is 0 / 255; colours are exactly the source's.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RIG_DIR = ROOT / "tools/r49r/rig"


def scale2x(a: np.ndarray) -> np.ndarray:
    p = np.pad(a, 1, mode="edge")
    B, D, E, F, H = p[:-2, 1:-1], p[1:-1, :-2], p[1:-1, 1:-1], p[1:-1, 2:], p[2:, 1:-1]
    e0 = np.where((D == B) & (B != F) & (D != H), D, E)
    e1 = np.where((B == F) & (B != D) & (F != H), F, E)
    e2 = np.where((D == H) & (D != B) & (H != F), D, E)
    e3 = np.where((H == F) & (D != H) & (B != F), F, E)
    out = np.empty((a.shape[0] * 2, a.shape[1] * 2), dtype=a.dtype)
    out[0::2, 0::2], out[0::2, 1::2], out[1::2, 0::2], out[1::2, 1::2] = e0, e1, e2, e3
    return out


def pack(rgba: np.ndarray) -> np.ndarray:
    r = rgba.astype(np.uint32)
    return (r[..., 0] << 24) | (r[..., 1] << 16) | (r[..., 2] << 8) | r[..., 3]


def unpack(u: np.ndarray) -> np.ndarray:
    return np.stack([(u >> 24) & 255, (u >> 16) & 255, (u >> 8) & 255, u & 255], axis=-1).astype(np.uint8)


class Rig:
    quant_rot: float = 2.0  # degrees; 0 = off

    def __init__(self, rig_dir: Path = RIG_DIR) -> None:
        meta = json.loads((rig_dir / "rig.json").read_text(encoding="utf-8"))
        self.cell: tuple[int, int] = (int(meta["cell"][0]), int(meta["cell"][1]))
        self.parts: list[dict] = meta["parts"]
        self.ix = {p["name"]: i for i, p in enumerate(self.parts)}
        self.layers: list[tuple[np.ndarray, int, int]] = []
        for p in self.parts:
            rgba = np.array(Image.open(rig_dir / f"{p['name']}.png").convert("RGBA"))
            ys, xs = np.where(rgba[..., 3] > 0)
            if len(xs) == 0:
                self.layers.append((np.zeros((8, 8), dtype=np.uint32), 0, 0))
                continue
            x0, x1, y0, y1 = max(0, xs.min() - 1), xs.max() + 2, max(0, ys.min() - 1), ys.max() + 2
            big = pack(rgba[y0:y1, x0:x1])
            for _ in range(3):
                big = scale2x(big)
            self.layers.append((big, int(x0), int(y0)))
        self.order = sorted(range(len(self.parts)), key=lambda i: (self.parts[i]["z"], i))
        cols = np.unique(np.concatenate([np.array(Image.open(rig_dir / f"{p['name']}.png").convert("RGBA")).reshape(-1, 4) for p in self.parts]), axis=0)
        self.palette = cols[cols[:, 3] > 0][:, :3].astype(np.int32)

    # ---- kinematics
    def local(self, pi: int, k: dict) -> np.ndarray:
        px, py = self.parts[pi]["pivot"]
        q = self.quant_rot
        rot = float(k.get("rot", 0.0))
        if q > 0:
            rot = round(rot / q) * q  # a part that turns slowly keeps the SAME angle across neighbouring drawings: its pixels are then identical, not re-sampled
        a = math.radians(rot)
        c, s = math.cos(a), math.sin(a)
        sx, sy = float(k.get("sx", 1.0)), float(k.get("sy", 1.0))
        tx, ty = float(k.get("dx", 0.0)), float(k.get("dy", 0.0))
        if self.quant_rot > 0:
            tx, ty = round(tx), round(ty)  # whole-pixel moves for the same reason
        T = np.array([[1, 0, tx], [0, 1, ty], [0, 0, 1]], float)
        P = np.array([[1, 0, px], [0, 1, py], [0, 0, 1]], float)
        R = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], float)
        S = np.array([[sx, 0, 0], [0, sy, 0], [0, 0, 1]], float)
        Pi = np.array([[1, 0, -px], [0, 1, -py], [0, 0, 1]], float)
        return T @ P @ R @ S @ Pi

    def root_matrix(self, pose: dict) -> np.ndarray:
        """pose["__root"] = {rot, dx, dy, sx, sy, pivot: [x, y]}: one extra transform in front of every part (the ball's spin about its centre, the squash)."""
        k = pose.get("__root")
        if not k:
            return np.eye(3)
        px, py = k.get("pivot", [128.0, 100.0])
        a = math.radians(round(float(k.get("rot", 0.0)) / self.quant_rot) * self.quant_rot if self.quant_rot > 0 else float(k.get("rot", 0.0)))
        c, s = math.cos(a), math.sin(a)
        sx, sy = float(k.get("sx", 1.0)), float(k.get("sy", 1.0))
        T = np.array([[1, 0, round(float(k.get("dx", 0.0)))], [0, 1, round(float(k.get("dy", 0.0)))], [0, 0, 1]], float)
        P = np.array([[1, 0, px], [0, 1, py], [0, 0, 1]], float)
        R = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], float)
        S = np.array([[sx, 0, 0], [0, sy, 0], [0, 0, 1]], float)
        Pi = np.array([[1, 0, -px], [0, 1, -py], [0, 0, 1]], float)
        return T @ P @ R @ S @ Pi

    def worlds(self, pose: dict) -> list[np.ndarray]:
        W: list[np.ndarray | None] = [None] * len(self.parts)

        def get(i: int) -> np.ndarray:
            if W[i] is None:
                m = self.local(i, pose.get(self.parts[i]["name"], {}))
                par = self.parts[i]["parent"]
                W[i] = (get(self.ix[par]) @ m) if par else m
            return W[i]  # type: ignore[return-value]

        root = self.root_matrix(pose)
        return [root @ get(i) for i in range(len(self.parts))]

    def render(self, pose: dict, canvas: tuple[int, int] | None = None, offset: tuple[int, int] = (0, 0), only: list[str] | None = None, owner: bool = False):
        W_, H_ = canvas or self.cell
        yy, xx = np.mgrid[0:H_, 0:W_]
        pts = np.stack([xx + 0.5 - offset[0], yy + 0.5 - offset[1], np.ones_like(xx, dtype=float)], axis=0).reshape(3, -1)
        out = np.zeros((H_, W_, 4), dtype=np.uint8)
        own = np.full((H_, W_), -1, dtype=np.int32)
        worlds = self.worlds(pose)
        for pi in self.order:
            if only is not None and self.parts[pi]["name"] not in only:
                continue
            big, ox, oy = self.layers[pi]
            wm = worlds[pi].copy()
            if abs(wm[0, 1]) < 1e-6 and abs(wm[1, 0]) < 1e-6 and abs(wm[0, 0] - 1.0) < 1e-6 and abs(wm[1, 1] - 1.0) < 1e-6:
                wm[0, 2], wm[1, 2] = round(wm[0, 2]), round(wm[1, 2])  # a part that only translates moves by whole pixels: its pixels stay IDENTICAL
            inv = np.linalg.inv(wm)
            s = inv @ pts
            bx = np.floor((s[0] - ox) * 8.0).astype(np.int64)
            by = np.floor((s[1] - oy) * 8.0).astype(np.int64)
            ok = (bx >= 0) & (by >= 0) & (bx < big.shape[1]) & (by < big.shape[0])
            vals = np.zeros(bx.shape, dtype=np.uint32)
            vals[ok] = big[by[ok], bx[ok]]
            px = unpack(vals.reshape(H_, W_))
            m = px[..., 3] > 0
            out[m] = px[m]
            own[m] = pi
        out[..., 3] = np.where(out[..., 3] > 0, 255, 0)
        return (out, own) if owner else out

    def point(self, part: str, xy: tuple[float, float], pose: dict) -> tuple[float, float]:
        w = self.worlds(pose)[self.ix[part]]
        v = w @ np.array([xy[0], xy[1], 1.0])
        return float(v[0]), float(v[1])


def snap_to(rgba: np.ndarray, pal: np.ndarray) -> np.ndarray:
    a = rgba[..., 3] > 0
    rgb = rgba[..., :3].reshape(-1, 3).astype(np.int32)
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    out = rgba.copy()
    out[..., :3] = pal[d.argmin(1)].reshape(rgba.shape[0], rgba.shape[1], 3).astype(np.uint8)
    out[..., 3] = np.where(a, 255, 0)
    return out
