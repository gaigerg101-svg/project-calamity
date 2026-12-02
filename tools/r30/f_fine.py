"""Run 30 F: the true picture from a capture's half-float 2D buffer (<name>.rgbah: u32 w, u32 h, u32 channels, RGB(A) float16 linear), to sRGB in float, then
8-bit (<name>_fine.png). Godot's Image.linear_to_srgb() works on 8-bit only, so a capture that converts to RGBA8 first stores LINEAR 8-bit:
every dark below sRGB ~28 snaps to 0 / 13 / 22 (tools/r29/w_strip.gd's frames). This is what the screen shows.
  python tools/r30/f_fine.py <dir>
"""
from __future__ import annotations

import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def fine(p: Path) -> Path:
    b = p.read_bytes()
    w, h, ch = struct.unpack("<III", b[:12])
    a = np.frombuffer(b[12:12 + w * h * ch * 2], dtype=np.float16).reshape(h, w, ch).astype(np.float32)
    c = np.clip(a[..., :3], 0.0, 1.0)
    s = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)
    out = p.with_name(p.stem + "_fine.png")
    Image.fromarray(np.clip(np.round(s * 255.0), 0, 255).astype(np.uint8), "RGB").save(out)
    return out


if __name__ == "__main__":
    for q in sorted(Path(sys.argv[1]).glob("*.rgbah")):
        print(fine(q))
