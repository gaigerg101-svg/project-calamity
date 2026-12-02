#!/usr/bin/env python3
"""Run 45 W (GG 22 Nov, "the falls cliff's band repeated" 084949; the lead 14:40: the Falls screens are one repeated cliff mosaic with the same green strips over and over: "vary the tile, cut repeats,
dark gaps, fewer waterfall strips, one landmark per screen"). The Falls' green curtains are solid ice walls (chunk `ice_walls`): they stay. What changes is everything between them: ONE LANDMARK ON EACH
LEDGE LEVEL, a different ruin on each (the Snow's own kit, art/wip/r43a/props: broken gates, a column with fallen drums, fallen columns, a buried pedestal), standing on the ledge's walk line, in the Falls'
navy ramp (darkened), so no two screens of the climb read alike.
  python tools/r45w/falls_vary.py        (originals in art/wip/r45w/orig_falls/; writes art/arenas/snow/falls/play/falls_r38_N.png; re-running starts from the originals)
"""
from __future__ import annotations

import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PLAY = ROOT / "art" / "arenas" / "snow" / "falls" / "play"
ORIG = ROOT / "art" / "wip" / "r45w" / "orig_falls"
PROPS = ROOT / "art" / "wip" / "r43a" / "props"
TOP = -2940
NAVY = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in ("#0d1024", "#131833", "#1a2142", "#222b54", "#2c3764", "#394572", "#4a577f", "#5e6a90", "#767f9e", "#8f8aa0")], dtype=np.uint8)
SHIFT = 1
# (chunk, ledge level y (world), x centre in the chunk, prop): the ledge spans checked against rooms/snow/chunks/falls_r38_*.tscn (platforms) and the items (no ring / spawn / lantern under a prop)
LANDMARKS = [
    (0, -60, 330, "bury_0"),
    (1, -440, 510, "gate_3"),
    (0, -820, 380, "colon_0"),
    (1, -1200, 520, "fall_2"),
    (0, -1580, 90, "bury_4"),
    (0, -1960, 420, "gate_1"),
    (0, -2340, 110, "colon_2"),
    (0, -2720, 420, "gate_0"),
]


def nearest_navy(rgb: np.ndarray) -> np.ndarray:
    d = ((rgb[..., None, :].astype(np.int32) - NAVY[None, None].astype(np.int32)) ** 2).sum(axis=3)
    return d.argmin(axis=2)


def prop_img(name: str) -> np.ndarray:
    im = np.array(Image.open(PROPS / f"{name}.png").convert("RGBA"))
    idx = np.clip(nearest_navy(im[..., :3]) - SHIFT, 0, len(NAVY) - 1)
    out = np.zeros_like(im)
    out[..., :3] = NAVY[idx]
    out[..., 3] = np.where(im[..., 3] > 127, 255, 0)
    return out


def main() -> int:
    ORIG.mkdir(parents=True, exist_ok=True)
    pics: dict[int, np.ndarray] = {}
    for i in (0, 1):
        o = ORIG / f"falls_r38_{i}.png"
        if not o.exists():
            shutil.copy(PLAY / f"falls_r38_{i}.png", o)
        pics[i] = np.array(Image.open(o).convert("RGBA"))
    for chunk, level, xc, name in LANDMARKS:
        p = prop_img(name)
        h, w = p.shape[:2]
        row = level - TOP + 2  # the prop's lowest row: 2 px into the ledge's lip
        x0 = xc - w // 2
        img = pics[chunk]
        ys, xs = np.where(p[..., 3] > 0)
        for y, x in zip(ys, xs):
            ty, tx = row - (h - 1 - y), x0 + x
            if 0 <= ty < img.shape[0] and 0 <= tx < img.shape[1]:
                img[ty, tx] = p[y, x]
        print(f"landmark {name:8s} chunk {chunk} level {level:6d} x {x0}..{x0 + w} rows {row - h + 1}..{row}")
    for i in (0, 1):
        Image.fromarray(pics[i], "RGBA").save(PLAY / f"falls_r38_{i}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
