#!/usr/bin/env python3
"""Run 56 lane B: put a painted band into its depth (the lead's order, light to dark: sky and far snow, far rock, the mid ridge, the near
pieces, the fence and ground) and snap it to art/palette.json (background colours only: `extended`; alpha 0 or 255).

    python tools/r56b/tone.py band <in.png> <out.png> --lo=0.11 --hi=0.27 [--chroma=0.6] [--gamma=1.0] [--vgrad=1.0 (the bottom row's share of the range)]
        [--ramp=#hex,#hex,...] snaps to those palette colours only
        rank-maps luminance into [lo, hi] (Rec. 709 on sRGB, 0-1), scales chroma, snaps each pixel to the nearest background colour
        whose luminance lies in [lo - 0.02, hi + 0.02]. The brightest pixel lands at hi (no lighter than the far's rock: 0.285).
    python tools/r56b/tone.py silhouette <in.png> <out.png> --lo=0.07 --hi=0.13 [--rim=#5b3d6e] [--rim_px=1] [--keep_warm=1]
        a dusk silhouette: the body rank-mapped into [lo, hi] (2-3 tones), a thin warm rim on its top edge (pixels with sky above).
    python tools/r56b/tone.py snap <in.png> <out.png> [--max=0.30]   the painting's own colours, palette-snapped, none lighter than max
    python tools/r56b/tone.py lum <png> [...]          prints the luminance median / p5 / p95 of the opaque pixels
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def palette(kind: str = "bg") -> np.ndarray:
    p = json.loads((ROOT / "art/palette.json").read_text())
    hexes = [c["hex"] for c in p["extended"]] if kind == "bg" else [c["hex"] for c in p["master"]] + [c["hex"] for c in p["extended"]]
    return np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in hexes], dtype=float)


def lum(rgb: np.ndarray) -> np.ndarray:
    c = rgb / 255.0
    return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


def _rank(v: np.ndarray) -> np.ndarray:
    order = v.argsort(kind="stable")
    r = np.empty_like(order, dtype=float)
    r[order] = np.linspace(0.0, 1.0, len(v)) if len(v) > 1 else 0.0
    return r


def snap(rgb: np.ndarray, pal: np.ndarray) -> np.ndarray:
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    return pal[d.argmin(1)]


def tone(arr: np.ndarray, lo: float, hi: float, chroma: float, pal: np.ndarray, gamma: float = 1.0, vgrad: float = 1.0) -> np.ndarray:
    a = arr.copy()
    m = a[..., 3] > 127
    rgb = a[..., :3][m].astype(float)
    L = lum(rgb)
    t = lo + _rank(L) ** gamma * (hi - lo)
    if vgrad < 1.0:  # the band's lower rows sink toward lo (the fighters' band stays dark; the ridge keeps its light)
        ys = np.nonzero(m)[0].astype(float)
        y0, y1 = ys.min(), ys.max()
        k = 1.0 - (1.0 - vgrad) * np.clip((ys - y0) / max(1.0, y1 - y0), 0.0, 1.0)
        t = lo + (t - lo) * k
    grey = L[:, None] * 255.0
    rgb2 = grey + (rgb - grey) * chroma
    l2 = lum(rgb2)
    rgb2 = np.clip(rgb2 * (t / np.maximum(l2, 1e-3))[:, None], 0, 255)
    pl = lum(pal)
    sub = pal[(pl >= lo - 0.02) & (pl <= hi + 0.02)]
    out = snap(rgb2, sub)
    a[..., :3][m] = out.astype(np.uint8)
    a[..., 3] = np.where(m, 255, 0)
    return a


def main() -> int:
    cmd = sys.argv[1]
    opts = {k.lstrip("-"): v for k, _, v in (a.partition("=") for a in sys.argv[2:] if a.startswith("--"))}
    files = [a for a in sys.argv[2:] if not a.startswith("--")]
    if cmd == "lum":
        for f in files:
            a = np.asarray(Image.open(f).convert("RGBA")).astype(float)
            L = lum(a[..., :3][a[..., 3] > 127])
            print(f, f"median {np.median(L):.3f} p5 {np.percentile(L, 5):.3f} p95 {np.percentile(L, 95):.3f}")
        return 0
    src, dst = files[0], files[1]
    arr = np.asarray(Image.open(src).convert("RGBA")).copy()
    pal = palette("bg")
    if opts.get("ramp"):  # restrict the snap to a named list of palette hexes (a night: the indigo ramp only)
        pal = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in opts["ramp"].split(",")], dtype=float)
    if cmd == "band":
        out = tone(arr, float(opts.get("lo", 0.11)), float(opts.get("hi", 0.27)), float(opts.get("chroma", 0.6)), pal, float(opts.get("gamma", 1.0)), float(opts.get("vgrad", 1.0)))
    elif cmd == "silhouette":
        out = tone(arr, float(opts.get("lo", 0.07)), float(opts.get("hi", 0.13)), float(opts.get("chroma", 0.5)), pal, float(opts.get("gamma", 1.0)))
        rim = opts.get("rim", "#5b3d6e")
        rc = np.array([int(rim[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.uint8)
        m = out[..., 3] > 0
        top = m.copy()
        top[1:] &= ~m[:-1]  # opaque with sky right above
        for _ in range(int(opts.get("rim_px", 1)) - 1):
            top[1:] |= top[:-1] & m[1:]
        out[..., :3][top] = rc
        if opts.get("keep_warm", "0") == "1":  # a lit window keeps its warm light (snapped), everything else is silhouette
            src_rgb = arr[..., :3].astype(int)
            warm = (arr[..., 3] > 127) & (src_rgb[..., 0] > 150) & (src_rgb[..., 0] - src_rgb[..., 2] > 60) & (src_rgb[..., 0] - src_rgb[..., 1] > 30)
            if warm.any():
                out[..., :3][warm] = snap(src_rgb[warm].astype(float), pal).astype(np.uint8)
    elif cmd == "snap":  # keep the painting's own colours; snap to the background palette, nothing lighter than --max
        mx = float(opts.get("max", 1.0))
        out = arr.copy()
        m = out[..., 3] > 127
        sub = pal[lum(pal) <= mx]
        out[..., :3][m] = snap(out[..., :3][m].astype(float), sub).astype(np.uint8)
        out[..., 3] = np.where(m, 255, 0)
    else:
        raise SystemExit("band | silhouette | snap | lum")
    Image.fromarray(out.astype(np.uint8), "RGBA").save(dst)
    print(dst)
    return 0


if __name__ == "__main__":
    sys.exit(main())
