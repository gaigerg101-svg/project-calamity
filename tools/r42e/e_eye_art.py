#!/usr/bin/env python3
"""Run 42 lane E: the Warden's Eye's poses. Sources (PixelLab, material named: riveted iron, ground glass, rust, brass): assets/wip/r42e/eye_idle.png (create_image_pro 96x64 candidate 0), eye_tell.png and eye_hot.png
(edit_image_pixen of the idle, seed 29: ribs open + iris wide / vented + steam). Here: palette snap, the tell pose's amber glow -> the danger crimson, `dark` (the lamp unlit: the amber iris gone),
`sky` (the spared Eye turned up: the idle baked rotated 32 degrees about its mount, nearest, no antialiasing). python tools/r42e/e_eye_art.py -> assets/bosses/wasteland/eye_<pose>.png + proofs/r42/e/en_eye_x3.png"""
from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import e_common as C  # noqa: E402

OUT = os.path.join(C.ROOT, "assets", "bosses", "wasteland")


def load(name: str) -> np.ndarray:
    a = np.array(Image.open(os.path.join(C.WIP, name + ".png")).convert("RGBA"))
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    return a


def snap(a: np.ndarray) -> Image.Image:
    return C.de_gold(C.snap_keep(Image.fromarray(a, "RGBA"), C.KEEP))


def glow_mask(a: np.ndarray) -> np.ndarray:
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    return (a[..., 3] > 0) & ((r - b) > 70) & (r > 150) & (r >= g)


def build() -> None:
    os.makedirs(OUT, exist_ok=True)
    idle, tell, hot = load("eye_idle"), load("eye_tell"), load("eye_hot")
    # the tell: the bright glow goes crimson (danger is the brightest thing); the dark red-brown seams stay
    tell_red = C.to_red(tell, glow_mask(tell), 3)
    # dark: the lamp unlit (the iris's amber pixels become the housing's own dark)
    dark = idle.copy()
    gm = glow_mask(dark)
    dark[gm, :3] = (0x2a, 0x21, 0x1d)
    # sky: the idle housing tilted up about its mount (bottom centre), nearest-neighbour: a baked rotation, never a Godot one
    im = Image.fromarray(idle, "RGBA")
    big = Image.new("RGBA", (128, 112), (0, 0, 0, 0))
    big.alpha_composite(im, (16, 32))
    rot = big.rotate(32, resample=Image.NEAREST, center=(64, 32 + 62))
    a = np.array(rot)
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    calm = a.copy()
    cm = glow_mask(calm)
    calm[cm, :3] = (0xe0, 0xa0, 0x40)
    poses = {"idle": idle, "tell": tell_red, "hot": hot, "dark": dark, "sky": calm}
    sheet = Image.new("RGBA", (5 * 136, 124), (28, 36, 64, 255))
    d = ImageDraw.Draw(sheet)
    for i, (n, arr) in enumerate(poses.items()):
        out = snap(arr)
        out.save(os.path.join(OUT, "eye_%s.png" % n))
        big3 = out.resize((out.width * 1, out.height * 1), Image.NEAREST)
        sheet.alpha_composite(big3, (i * 136 + 4, 14))
        d.text((i * 136 + 6, 2), n, fill=(255, 255, 255, 255))
    sheet = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
    os.makedirs(C.PROOF, exist_ok=True)
    sheet.save(os.path.join(C.PROOF, "en_eye_x3.png"))
    print("wrote", OUT, list(poses))


if __name__ == "__main__":
    build()
