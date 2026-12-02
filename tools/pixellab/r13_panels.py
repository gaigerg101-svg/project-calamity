#!/usr/bin/env python3
"""r13_panels: the finale's close-up panels (lane C's `panel(id, f)`: assets/approved/panels/<id>.png, drawn centred at native size). Run 13 lane B.

    python -I tools/pixellab/r13_panels.py        then an import

Sources: create_image_pro takes in assets/wip/panels_r13/<take>/f00.png (256x96, palette-locked, opaque). Hard alpha, and any light 1 px column or row at the
edge (the model's frame line) is cropped away, so the panel has no border of its own.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "wip" / "panels_r13"
OUT = ROOT / "assets" / "approved" / "panels"
PANELS = {"her_eye": "her_eye", "his_hand": "his_hand_b", "both_hands": "both_hands_c"}


def clean_edges(a: np.ndarray) -> np.ndarray:
    """Crops away the model's frame line: every edge row or column that is at least 90% light (it can be several pixels wide). Lane C centres a panel at any size."""
    lum = a[..., :3].astype(float) @ np.array([0.2126, 0.7152, 0.0722])
    light = lum > 180
    y0, y1, x0, x1 = 0, a.shape[0], 0, a.shape[1]
    while y1 - y0 > 8 and light[y0, x0:x1].mean() >= 0.9:
        y0 += 1
    while y1 - y0 > 8 and light[y1 - 1, x0:x1].mean() >= 0.9:
        y1 -= 1
    while x1 - x0 > 8 and light[y0:y1, x0].mean() >= 0.9:
        x0 += 1
    while x1 - x0 > 8 and light[y0:y1, x1 - 1].mean() >= 0.9:
        x1 -= 1
    return a[y0:y1, x0:x1].copy()


SKIN = ("#6b4230", "#9c6a42", "#b08d57", "#d9cbb0")  ## the hero's skin ramp: shade, mid shade, his hand's tan, highlight
HAND_SWAP = {"#d9cbb0": "#b08d57", "#b08d57": "#d9cbb0"}  ## critic b2: his hand was pale in his_hand, tan in both_hands; the game's hand is tan with a few highlights


def rgb(h: str) -> np.ndarray:
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.uint8)


def match_skin(a: np.ndarray) -> np.ndarray:
    """His hand (connected areas of at least 200 px that mix two or more skin colours; the glow and the cuff are one colour each) gets the game's tan as its main tone."""
    from scipy import ndimage  # noqa: PLC0415
    m = np.zeros(a.shape[:2], bool)
    for h in SKIN:
        m |= (a[..., :3] == rgb(h)).all(axis=2)
    lbl, n = ndimage.label(m, structure=np.ones((3, 3)))
    out = a.copy()
    for k in range(1, n + 1):
        part = lbl == k
        cols = {h for h in SKIN if ((a[..., :3] == rgb(h)).all(axis=2) & part).any()}
        if part.sum() < 200 or len(cols) < 2:
            continue
        light = int(((a[..., :3] == rgb("#d9cbb0")).all(axis=2) & part).sum())
        tan = int(((a[..., :3] == rgb("#b08d57")).all(axis=2) & part).sum())
        if light <= tan:
            continue  # already tan-led
        for src, dst in HAND_SWAP.items():
            sel = (a[..., :3] == rgb(src)).all(axis=2) & part
            out[sel, :3] = rgb(dst)
    return out


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for pid, take in PANELS.items():
        p = SRC / take / "f00.png"
        if not p.exists():
            print("missing", take)
            continue
        a = np.array(Image.open(p).convert("RGBA"))
        a[..., 3] = 255
        Image.fromarray(match_skin(clean_edges(a)), "RGBA").save(OUT / f"{pid}.png")
        print(pid, "<-", take)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
