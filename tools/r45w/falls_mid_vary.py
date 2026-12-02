#!/usr/bin/env python3
"""Run 45 W (the lead 14:40, GG 084949 "the falls cliff's band repeated"): the Falls' cliff layer (art/arenas/snow/falls/mid_r38.png, 832 x 908, 12 colours) is one even basalt-column pattern; it slides
slowly behind the whole climb, so every screen shows the same wall. This writes mid_r45.png: the same picture with DARK RECESSES (tall irregular blobs darkened two ramp steps, 1 step at their rim) and a few
PALE SEEPS (thin streaks one step lighter) laid over the columns, every colour still one of the picture's own 12 (the blue ramp steps down / up, the teal curtain is left alone), the blob edges ordered-dithered
(4x4 Bayer, alpha stays 255): the wall gets caves and light, not a new tile.
  python tools/r45w/falls_mid_vary.py [--seed=45]      (reads mid_r38.png, writes mid_r45.png and proofs/r45/w/falls_mid_r45.png)
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "arenas" / "snow" / "falls" / "mid_r38.png"
OUT = ROOT / "art" / "arenas" / "snow" / "falls" / "mid_r45.png"
BLUE = ["#0d1024", "#131833", "#1a2142", "#222b54", "#2c3764", "#394572", "#4a577f", "#5e6a90", "#767f9e"]
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0 + 1.0 / 32.0


def rgb(h: str) -> tuple[int, int, int]:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16))


def noise(rng: np.random.Generator, h: int, w: int, cy: float, cx: float) -> np.ndarray:
    """smooth value noise 0..1 with cells of about cy x cx px (tall cells give vertical streaks)"""
    g = rng.random((int(h / cy) + 3, int(w / cx) + 3))
    z = ndimage.zoom(g, (cy, cx), order=1)[:h, :w]
    return (z - z.min()) / (z.max() - z.min() + 1e-6)


def main() -> int:
    seed = 45
    for a in sys.argv[1:]:
        if a.startswith("--seed="):
            seed = int(a[7:])
    im = np.array(Image.open(SRC).convert("RGBA"))
    h, w = im.shape[:2]
    rng = np.random.default_rng(seed)
    ramp = np.array([rgb(c) for c in BLUE], dtype=np.int32)
    idx = np.full((h, w), -1, dtype=np.int32)
    for k, c in enumerate(ramp):
        idx[(im[..., :3] == c.astype(np.uint8)).all(axis=2)] = k
    blue = idx >= 0  # the teal curtain (idx -1) is left alone
    # dark recesses: tall blobs (cells ~260 x 110), ~20 % of the wall; pale seeps: thin tall streaks (cells ~200 x 14), 5 %
    n1 = 0.7 * noise(rng, h, w, 260, 110) + 0.3 * noise(rng, h, w, 100, 40)
    dark_t = np.quantile(n1, 0.80)
    s_dark = np.clip((n1 - dark_t) / 0.03, 0.0, 1.0)  # 0 outside, 1 deep inside; the rim is the slope between
    n2 = 0.7 * noise(rng, h, w, 200, 14) + 0.3 * noise(rng, h, w, 80, 6)
    light_t = np.quantile(n2, 0.95)
    s_light = np.clip((n2 - light_t) / 0.04, 0.0, 1.0)
    thr = BAYER[np.arange(h)[:, None] % 4, np.arange(w)[None, :] % 4]
    down = np.floor(s_dark * 2.0 + thr).astype(np.int32)  # 0, 1 or 2 steps by ordered dither
    down = np.clip(down, 0, 2)
    up = np.floor(s_light * 1.0 + thr * 0.999).astype(np.int32)
    up = np.clip(up, 0, 1)
    new = idx.copy()
    new[blue] = np.clip(idx[blue] - down[blue] + (up[blue] * (down[blue] == 0)), 0, len(BLUE) - 1)
    out = im.copy()
    out[blue, :3] = ramp[new[blue]].astype(np.uint8)
    Image.fromarray(out, "RGBA").save(OUT)
    (ROOT / "proofs" / "r45" / "w").mkdir(parents=True, exist_ok=True)
    Image.fromarray(out[..., :3], "RGB").save(ROOT / "proofs" / "r45" / "w" / "falls_mid_r45.png")
    print("changed %.1f %% of the pixels (dark %.1f %%, light %.1f %%)" % (100.0 * (new != idx)[blue].sum() / (h * w), 100.0 * (down > 0)[blue].sum() / (h * w), 100.0 * (up > 0)[blue].sum() / (h * w)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
