# Run 30 lane A (GG note 17: "the bridge scene looks awful"): the old rope bridge redrawn by hand as part of the road's painting.
# Writes art/arenas/road/deck_r30.png (1280 x 360, the DeckArt sprite: road.gd splits it at BreakX for the fall).
# What changed against Run 28/29's deck: posts only at the two anchors (a rope bridge, not a fence), the hand ropes sag in one catenary
# (2 px, two-tone), hangers every 10 px, single planks with gaps and varied shades, the rotten span round the break darker, split and with
# two boards gone (the break reads in one frame), a rock face under the near anchor (the ground no longer ends in a flat cut), and the gorge
# under the deck: three stepped mist bands with ragged tops and dark treetops (depth instead of a flat blue band). Palette: the road's own.
# Usage: python tools/r30/a_bridge.py
from PIL import Image
import numpy as np
import math
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(W, 'art', 'arenas', 'road', 'deck_r30.png')
X0, X1, FLOOR, BREAK = 520, 1280, 320, 900
rng = np.random.default_rng(30)
H = 440  # the road is painted 80 px deeper under the bridge (S's camera eases down to CamRight.y 260 before BridgeL)
im = np.zeros((H, 1280, 4), dtype=np.uint8)

ROPE = [(132, 112, 104), (92, 76, 76)]
WOOD = [(104, 76, 62), (90, 64, 54), (118, 88, 70), (80, 58, 50)]
WOOD_DARK = (48, 34, 38)
ROT = [(62, 44, 66), (52, 38, 58), (74, 52, 70)]
POST = [(70, 50, 46), (96, 70, 58), (40, 30, 36)]
ROCK = [(46, 46, 66), (58, 58, 80), (36, 36, 54), (72, 78, 72)]
MOSS = (64, 86, 60)
MIST = [(44, 50, 78), (56, 62, 92), (70, 76, 106)]
TREE = (30, 36, 52)


def px(x, y, c):
    if 0 <= x < 1280 and 0 <= y < H:
        im[y, x, :3] = c
        im[y, x, 3] = 255


# the gorge under the deck: 3 stepped mist bands, ragged tops, dark treetops between them
for x in range(X0 - 22, X1):
    t1 = 329 + int(4 * math.sin(x / 41.0) + 2 * math.sin(x / 11.3))
    t2 = 342 + int(5 * math.sin(x / 53.0 + 1.0) + 2 * math.sin(x / 13.1))
    t3 = 351 + int(2 * math.sin(x / 17.0 + 2.0))
    t4 = 372 + int(6 * math.sin(x / 61.0 + 0.5) + 2 * math.sin(x / 15.0))
    t5 = 400 + int(5 * math.sin(x / 47.0 + 2.5) + 2 * math.sin(x / 19.0))
    for y in range(t1, H):
        if y < t2:
            c = MIST[0]
        elif y < t3:
            c = MIST[1]
        elif y < t4:
            c = MIST[2]
        elif y < t5:
            c = MIST[1]  # the gorge darkens again below the bright mist: depth
        else:
            c = MIST[0]
        px(x, y, c)
# the gorge's walls far below: the far plate's own misty treeline and cliffs (rows 250..330), darkened and cooled, tiled with flips under
# the deck from y 352 down (texture instead of flat bands); the mist bands above stay as ragged strips over its top
far = np.asarray(Image.open(os.path.join(W, 'art', 'arenas', 'road', 'far.png')).convert('RGBA'))[250:330].astype(float)
for k, x0 in enumerate(range(X0 - 22, X1, 640)):
    tile = far[:, ::-1] if k % 2 else far
    for y in range(80):
        for dx in range(min(640, X1 - x0)):
            c = tile[y, dx, :3] * 0.62 * np.array([0.92, 0.95, 1.08])
            yy = 344 + y
            if yy < H and im[yy, x0 + dx, 3] > 0 and yy > (351 + int(6 * math.sin((x0 + dx) / 37.0 + 1.0) + 2 * math.sin((x0 + dx) / 9.0))):
                px(x0 + dx, yy, tuple(int(v) for v in c))

# (the rock face under the near anchor is drawn by tools/r30/a_road_tall.py with the cliff under the path: one rock)

# everything above is the gorge and the rock face: it goes to the PLAY picture (tools/r30/a_road_tall.py composites gorge_r30.png into
# play.png / play_r29.png), not the deck, because road.gd splits the deck at the break (a gorge in the deck left a cut-out column)
gorge = im.copy()
im[:] = 0

# the deck: single planks 5 px wide with a 1 px gap, rows FLOOR..FLOOR+3; two stringers under; the rotten span round the break
for x in range(X0, X1):
    rot = abs(x - BREAK) < 30
    plank = (x - X0) // 6
    gap = (x - X0) % 6 == 5
    missing = rot and plank % 2 == 1
    drop = 1 if rot else 0
    if not gap and not missing:
        c = (ROT if rot else WOOD)[int(plank * 7919) % (3 if rot else 4)]
        for y in range(FLOOR + drop, FLOOR + 4 + drop):
            px(x, y, c)
        px(x, FLOOR + drop, tuple(min(255, v + 18) for v in c) if not rot else ROT[2])  # the lit top edge
        if rot and plank % 3 == 0:
            px(x, FLOOR + 1, WOOD_DARK)  # a split
    for y in (FLOOR + 4, FLOOR + 5):
        if not (rot and plank % 5 == 2):  # a stringer frayed through at the break
            px(x, y, WOOD_DARK)

# anchor posts (both ends), 4 px, 34 px tall, a lashing near the top
for ax in (X0 + 2, X1 - 6):
    for y in range(FLOOR - 32, FLOOR + 8):
        for dx in range(4):
            px(ax + dx, y, POST[2] if dx == 3 else (POST[1] if dx == 0 else POST[0]))
    for dx in range(-1, 5):
        px(ax + dx, FLOOR - 26, ROPE[1])
        px(ax + dx, FLOOR - 25, ROPE[0])


# the hand rope: one catenary between the anchors, sagging 16 px; 2 px (light over dark); hangers every 10 px down to the deck
def rope_y(x):
    a = (x - X0) / (X1 - X0)
    return FLOOR - 26 + int(round(16 * 4 * a * (1 - a)))


for x in range(X0 + 4, X1 - 4):
    y = rope_y(x)
    rot = abs(x - BREAK) < 30
    px(x, y, ROPE[0] if not rot else ROT[2])
    px(x, y + 1, ROPE[1])
    if (x - X0) % 10 == 0 and not (rot and (x // 10) % 2 == 0):
        for yy in range(y + 2, FLOOR):
            px(x, yy, ROPE[1])

Image.fromarray(im, 'RGBA').save(OUT)
Image.fromarray(gorge, 'RGBA').save(os.path.join(W, 'art', 'arenas', 'road', 'gorge_r30.png'))
print('bridge written:', OUT)
