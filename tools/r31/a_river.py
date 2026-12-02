# Run 31 lane A (leftover from Run 30's NEXT: "the river ribbon reads a little like a line"). The road's far plate river was a 4 px band
# of one width from x 300 to 640. Now: it widens as it comes toward the viewer (2 -> 9 px), darker banks under it, the sky's reflection as
# broken whole-pixel streaks on its middle, and the forest's crowns cut it where they stand in front (gaps every so often), so the eye
# reads water seen between trees, not a drawn line. Usage: python tools/r31/a_river.py (rewrites art/arenas/road/far.png; git has it)
import math
import os
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(W, 'art', 'arenas', 'road', 'far.png')
far = np.asarray(Image.open(P).convert('RGBA')).copy()
src = far.copy()
for xx in range(300, 640):
    yc = 302 + int(round(3 * math.sin(xx / 47.0) + 1.5 * math.sin(xx / 13.0)))
    # first clear the old ribbon: carry the forest floor from just above it
    for yy in range(yc - 1, yc + 5):
        far[yy, xx, :3] = src[yc - 6 + (yy - yc + 1) % 4, xx, :3]
    t = (xx - 300) / 340.0
    w = 2 + int(round(7 * t))
    top = yc + 2 - w // 2
    gap = any(a <= xx < b for a, b in ((300, 306), (309, 312), (356, 365), (448, 455), (531, 543)))  # a few crowns in front (irregular, never a dash rhythm)
    if gap:
        continue
    # the B1 critic: the ribbon 'floats across the gorge, a flat panel'. Only where the valley floor opens (x >= 470) and low contrast:
    # the water is a darker, slightly bluer floor between the trees with a few reflections, not a pale band.
    if True:  # removed (02:40, the critic twice): at this size a band of water among the crowns only reads as a floating panel
        continue
    for k in range(w):
        yy = top + k
        if k == 0:
            c = (40, 46, 72)
        elif k == w - 1:
            c = (32, 36, 58)
        else:
            c = (46, 54, 82)
        far[yy, xx, :3] = c
    far[top + w, xx, :3] = (np.array(far[top + w, xx, :3], float) * 0.7).astype(np.uint8)  # the bank's shadow
    if w >= 4 and ((xx // 5) * 7) % 6 == 0:
        far[top + w // 2, xx, :3] = (70, 78, 108)  # the sky's reflection
        if w >= 6 and (xx // 5) % 2:
            far[top + w // 2 - 1, xx, :3] = (58, 66, 96)
Image.fromarray(far, 'RGBA').save(P)
print('river redrawn')
