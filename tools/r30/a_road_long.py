# Run 30 lane A (the lead's pace map: the road lasted 14 s vs a 30-45 s target): the road one painted screen longer, a walk-in from the
# town's side before the old road. Everything of the old road moves right by SHIFT (640); the new x 0..640 is painted from the road's own
# pieces (no generation, rule 3):
#   the ground = the road's own ground strip and the rock under it (props masked, tiled with flips);
#   a fence end and a post at the far left (the training ground's fence, A8) = the town behind him;
#   the sick tree = the road's own dead tree on its root mound, its roots veined with dim amber (the rot: Ichor in the roots; never gold);
#   the river glinting far below = a thin winding ribbon of whole-pixel glints painted into the far plate's valley floor.
# Rewrites play.png, play_r29.png, deck.png, deck_r29.png, deck_r30.png, gorge_r30.png (1920 wide) and far.png in place; run once
# (it refuses a picture already 1920 wide). The scene's markers move in rooms/story/spaces/road.tscn (by hand, same commit).
from PIL import Image
import numpy as np
import math
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(W, 'art', 'arenas', 'road')
SHIFT, NEW_W, FLOOR = 640, 1920, 320
AMBER = [(138, 68, 16), (191, 87, 0)]  # palette umbra/ichor darks (#8a4410, #bf5700): dim amber, not the parry gold


def load(n):
    return np.asarray(Image.open(os.path.join(D, n)).convert('RGBA')).copy()


def save(n, a):
    Image.fromarray(a, 'RGBA').save(os.path.join(D, n))


src = load('play_r29.png')
assert src.shape[1] == 1280, 'already extended'

# the new section's ground: rows 306.. of the road's x 0..470, its props masked by a clean stretch (x 160..225)
G0 = 306
strip = src[G0:, 0:470].copy()
clean = src[G0:, 160:225].copy()
for a, b in ((112, 162), (222, 292), (322, 392), (380, 470)):
    for x in range(a, b):
        strip[:322 - G0, x] = clean[:322 - G0, (x - a) % clean.shape[1]]
section = np.zeros((src.shape[0], SHIFT, 4), dtype=np.uint8)
x, flip = 0, False
while x < SHIFT:
    s = strip[:, ::-1] if flip else strip
    w = min(s.shape[1], SHIFT - x)
    section[G0:, x:x + w] = s[:, :w]
    x += w
    flip = not flip


def put(img, sprite, left, bottom):
    h, w = sprite.shape[:2]
    top = bottom - h
    m = sprite[..., 3] > 0
    region = img[top:top + h, left:left + w]
    region[m] = sprite[m]


def shadow(img, x0, x1):
    for xx in range(x0, x1):
        for yy in (FLOOR - 1, FLOOR, FLOOR + 1):
            if img[yy, xx, 3] > 0:
                img[yy, xx, :3] = (img[yy, xx, :3].astype(float) * 0.55).astype(np.uint8)


# the sick tree (the road's own, x 380..539, y 211..324), its root veins dim amber; placed at x 270..429
tree = src[211:325, 380:540].copy()
rng = np.random.default_rng(17)
h = tree.shape[0]
for yy in range(h - 26, h - 4):
    for xx in range(tree.shape[1]):
        c = tree[yy, xx]
        if c[3] > 0 and c[:3].mean() < 70 and rng.random() < 0.05:
            tree[yy, xx, :3] = AMBER[int(rng.random() < 0.15)]
shadow(section, 280, 420)
put(section, tree, 270, 325)

# the fence end + a post at the far left (the town's edge behind him)
fence = np.asarray(Image.open(os.path.join(W, 'proofs', 'r30', 'a', 'training', 'fence.png')).convert('RGBA')).copy()
ys, xs = np.where(fence[..., 3] > 0)
fence = fence[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
fence[..., :3] = (fence[..., :3].astype(float) * 0.8).astype(np.uint8)  # into the road's cooler light
shadow(section, 4, 4 + fence.shape[1])
put(section, fence, 4, FLOOR + 1)

for n in ('play.png', 'play_r29.png'):
    a = load(n)
    out = np.zeros((a.shape[0], NEW_W, 4), dtype=np.uint8)
    out[:, SHIFT:] = a
    out[:, :SHIFT] = section
    save(n, out)
for n in ('deck.png', 'deck_r29.png', 'deck_r30.png', 'gorge_r30.png'):
    a = load(n)
    out = np.zeros((a.shape[0], NEW_W, 4), dtype=np.uint8)
    out[:, SHIFT:] = a
    save(n, out)

# the river far below: a thin winding ribbon in the far plate's valley floor (x 300..640, rows ~298..312), whole-pixel glints
far = load('far.png')
for xx in range(300, 640):
    yc = 302 + int(round(3 * math.sin(xx / 47.0) + 1.5 * math.sin(xx / 13.0)))
    for k, yy in enumerate(range(yc, yc + 4)):
        far[yy, xx, :3] = (52, 58, 88) if k in (0, 3) else (60, 68, 100)
    if (xx // 9) % 7 == 0 and (xx % 9) < 5:  # sparse glints: 5 px dashes on the water's middle row
        far[yc + 1, xx, :3] = (118, 122, 160)
save('far.png', far)
print('road extended to', NEW_W)
