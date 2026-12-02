# Run 31 lane A (the B1 critic: "the bridge is a one-row plank line with a 1 px rope, no posts, no supports"). On Run 30's deck
# (art/arenas/road/deck_r30.png, read from git so this is idempotent): posts every ~70 px (3 px, lit left face, a cap, the rail's rope
# wrapped round each), the rail a shade heavier underneath, a stringer beam under the planks, and an underslung rope sagging between the
# anchors tied up to the deck at every post: a bridge that hangs, readable at 640x360. The break (BreakX 1540) stays open: nothing crosses it.
# Usage: python tools/r31/a_bridge31.py
import io
import math
import os
import subprocess
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REL = 'art/arenas/road/deck_r30.png'
b = subprocess.run(['git', '-C', W, 'show', '2f8615d10~1:' + REL], capture_output=True, check=True).stdout
d = np.asarray(Image.open(io.BytesIO(b)).convert('RGBA')).copy()
X0, X1 = 1162, 1919
BREAK = (1528, 1556)
POSTS = [1232, 1302, 1372, 1442, 1626, 1696, 1766, 1836]


def rail_y(x):
    col = np.where(d[280:320, x, 3] > 0)[0]
    return 280 + int(col[0]) if col.size else 300


def put(x, y, c):
    if 0 <= x < d.shape[1] and 0 <= y < d.shape[0]:
        d[y, x, :3] = c
        d[y, x, 3] = 255


def in_break(x):
    return BREAK[0] <= x < BREAK[1]


# the rail a shade heavier: a dark row under it
for x in range(X0 + 4, X1 + 1):
    if in_break(x):
        continue
    ry = rail_y(x)
    if d[ry + 1, x, 3] > 0 and d[ry + 2, x, 3] == 0:
        put(x, ry + 2, (64, 48, 46))
# the stringer under the planks
for x in range(X0, X1 + 1):
    if in_break(x):
        continue
    put(x, 326, (40, 28, 32))
    put(x, 327, (30, 22, 28))
# the underslung rope and its ties
span = X1 - X0
for x in range(X0, X1 + 1):
    if in_break(x):
        continue
    y = 330 + int(round(16 * math.sin(math.pi * (x - X0) / span)))
    put(x, y, (92, 76, 76))
for px in POSTS:
    y = 330 + int(round(16 * math.sin(math.pi * (px + 1 - X0) / span)))
    for yy in range(328, y):
        put(px + 1, yy, (66, 50, 50))
# the posts
for px in POSTS:
    top = rail_y(px + 1) - 3
    for yy in range(top, 328):
        put(px, yy, (104, 78, 64))
        put(px + 1, yy, (66, 46, 46))
        put(px + 2, yy, (46, 32, 36))
    for xx in range(px - 1, px + 4):
        put(xx, top, (120, 92, 74))
    ry = rail_y(px + 1)
    for xx in (px - 1, px + 3):
        put(xx, ry, (132, 112, 104))
        put(xx, ry + 1, (92, 76, 76))
Image.fromarray(d, 'RGBA').save(os.path.join(W, REL))
print('bridge posts + underslung rope drawn')
