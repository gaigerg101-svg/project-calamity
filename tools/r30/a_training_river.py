# Run 30 lane A (the brief's "by the river", the lead 18:50): a river band painted into the training ground's far plate behind the back
# fence (rows ~298-321, the plate is screen-fixed: a distant river), banks dark, the water one flat colour with ripples and the sky's
# glints as short whole-pixel dashes (no dots, no dither, no stripes). Run after a_training_paint.py + the grade + the valley shade.
# Usage: python tools/r30/a_training_river.py
from PIL import Image
import numpy as np
import math
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(W, 'art', 'arenas', 'training', 'far.png')
a = np.asarray(Image.open(P).convert('RGBA')).copy()
w = a.shape[1]
BANK, WATER, RIP, HI, PINK = (34, 32, 48), (58, 62, 96), (68, 74, 110), (132, 128, 168), (150, 104, 132)
rng = np.random.default_rng(7)
for x in range(w):
    top = 298 + int(round(1.5 * math.sin(x / 29.0)))
    a[top:top + 2, x, :3] = BANK
    a[top + 2:318, x, :3] = WATER
    a[318:322, x, :3] = BANK
for i in range(140):  # ripples: longer, dimmer dashes
    x, y, n = int(rng.integers(0, w - 16)), int(rng.integers(302, 317)), int(rng.integers(6, 16))
    a[y, x:x + n, :3] = RIP
for i in range(60):  # glints
    x, y, n = int(rng.integers(0, w - 10)), int(rng.integers(302, 316)), int(rng.integers(3, 8))
    a[y, x:x + n, :3] = HI if rng.random() < 0.7 else PINK
Image.fromarray(a).save(P)
print('river painted')
