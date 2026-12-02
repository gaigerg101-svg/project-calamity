"""Run 44 A (item 2, far half): the Wasteland's far band from a new drawn picture (PixelLab create_image_pro 792 x 336, style = our own kept art/arenas/wasteland/r41/far.png),
built exactly as Run 41's wl_bands built far.png from sky_far: + a mirrored 60 px tail (852 px wide: place44's far scroll 0.011 needs 851), extended 180 px down in the fog tone.
usage: python tools/r44a/far_band.py <src.png> <out.png>"""
import sys
import numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
a = np.array(Image.open(src).convert("RGBA"))
a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
h, w = a.shape[:2]
far = np.zeros((h + 180, w + 60, 4), np.uint8)
far[:h, :w] = a
far[:h, w:w + 60] = a[:, w - 1:w - 61:-1]
fog = np.array([0x29, 0x26, 0x36], np.float32)
for y in range(h, h + 180):
    k = min(1.0, (y - h) / 120.0)
    base = far[h - 1, :, :3].astype(np.float32)
    c = base + (fog - base) * (0.35 + 0.5 * k)
    far[y, :, :3] = c.astype(np.uint8)
    far[y, :, 3] = 255
Image.fromarray(far, "RGBA").save(out)
print(out, far.shape[1], "x", far.shape[0])
