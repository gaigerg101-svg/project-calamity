# Run 30 lane A (the lead: "the home's attic band: grade it down so the eye stays on the room below"): in art/arenas/home28/play.png
#  1. the inpaint's leftover sky slab over the valley thatch (x 296-400, y 90-115: opaque sky pasted with the crop) cleared, and the
#     single stray pixels it leaves on the thatch's top edge removed;
#  2. the attic storage (y 150-193) darker (x0.68), half the saturation, capped at luma 70 (no hot spots); y 140-149 eased in (the thatch's
#     lowest rows), so no ruler line crosses the roof.
# Usage: python tools/r30/a_home_attic.py
from PIL import Image
import numpy as np
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(W, 'art', 'arenas', 'home28', 'play.png')
a = np.asarray(Image.open(P).convert('RGBA')).copy()
for y in range(90, 115):
    for x in range(296, 400):
        r, g, b, al = (int(v) for v in a[y, x])
        if al and b > r + 8 and b > g + 15 and max(r, g, b) < 140:
            a[y, x] = 0
for _ in range(2):  # strays: an opaque pixel with < 3 opaque neighbours
    al = a[..., 3] > 0
    for y in range(88, 118):
        for x in range(296, 400):
            if al[y, x] and al[y - 1:y + 2, x - 1:x + 2].sum() - 1 < 3:
                a[y, x] = 0
for y in range(140, 194):
    w = 1.0 if y >= 170 else (y - 139) / 31.0  # a long ease: no band across the roof
    for x in range(a.shape[1]):
        if a[y, x, 3] == 0:
            continue
        c = a[y, x, :3].astype(float)
        L = c.mean()
        g = np.minimum((c * 0.5 + L * 0.5) * 0.68, 70.0)
        a[y, x, :3] = (c * (1 - w) + g * w).astype(np.uint8)
Image.fromarray(a).save(P)
print('attic graded')
