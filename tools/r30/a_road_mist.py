# Run 30 lane A: the hero on the bridge read against the gorge's mist (r29 value separation 5.9 -> >= 24): in the road's far plate, the LIGHT
# mist under a wavy line (~y 246) is pulled down toward the forest's value; the dark rock and trees are left alone (a luma ramp 60..110),
# so no band crosses the cliffs. Usage: python tools/r30/a_road_mist.py
from PIL import Image
import numpy as np
import math
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(W, 'art', 'arenas', 'road', 'far.png')
a = np.asarray(Image.open(P).convert('RGBA')).astype(float)
L = a[..., :3] @ np.array([0.299, 0.587, 0.114])
for x in range(a.shape[1]):
    top = 240 + int(5 * math.sin(x / 41.0) + 3 * math.sin(x / 13.0))
    for y in range(top, 360):
        t = min(1.0, max(0.0, (L[y, x] - 45.0) / 40.0)) * min(1.0, (y - top) / 14.0)
        k = 1.0 - 0.5 * t
        a[y, x, :3] *= k * np.array([0.96, 0.98, 1.02])
Image.fromarray(np.clip(a, 0, 255).round().astype('uint8')).save(P)
print('mist darkened')
