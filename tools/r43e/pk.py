"""Run 43 E: packing helpers for the PixelLab takes (proofs/r43/e/takes/<take>/f##.png, one canvas each) -> game sheets through tools/r42e/e_common.pack
(palette snap, de-gold, alpha 0/255, one row per clip, json + the labelled 3x contact sheet)."""
from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r42e"))
import e_common as C  # noqa: E402

TAKES = os.path.join(ROOT, "proofs", "r43", "e", "takes")


def take(name: str, idx: list[int] | None = None) -> list[np.ndarray]:
    d = os.path.join(TAKES, name)
    fs = sorted(f for f in os.listdir(d) if f.startswith("f") and f.endswith(".png"))
    out = []
    for i, f in enumerate(fs):
        if idx is not None and i not in idx:
            continue
        a = np.array(Image.open(os.path.join(d, f)).convert("RGBA"))
        a[a[..., 3] < 128] = 0
        a[a[..., 3] >= 128, 3] = 255
        out.append(a)
    if idx is not None:
        out = [out[i] for i in idx] if len(out) == len(fs) else out
    return out


def pick(name: str, idx: list[int]) -> list[np.ndarray]:
    allf = take(name)
    return [allf[i] for i in idx]


def crop(frames: list[np.ndarray], box: tuple[int, int, int, int], mirror: bool = False) -> list[np.ndarray]:
    x0, y0, x1, y1 = box
    out = []
    for a in frames:
        c = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
        sy0, sy1, sx0, sx1 = max(0, y0), min(a.shape[0], y1), max(0, x0), min(a.shape[1], x1)
        c[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] = a[sy0:sy1, sx0:sx1]
        out.append(c[:, ::-1].copy() if mirror else c)
    return out


def shift(a: np.ndarray, dx: int, dy: int) -> np.ndarray:
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    ys, xs = slice(max(0, dy), min(h, h + dy)), slice(max(0, dx), min(w, w + dx))
    ys0, xs0 = slice(max(0, -dy), min(h, h - dy)), slice(max(0, -dx), min(w, w - dx))
    out[ys, xs] = a[ys0, xs0]
    return out


def bottom(a: np.ndarray) -> int:
    ys = np.nonzero(a[..., 3] > 0)[0]
    return int(ys.max()) if len(ys) else 0
