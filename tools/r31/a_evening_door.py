# Run 31 lane A (GG note 5, screenshots 09-10; the lead, head 2: "a thin orange slit at play size"). The evening's open door was a flat
# orange slab (two flat bands) beside a closed-looking leaf. Redrawn from Run 30's picture: the leaf swung wide (seen edge-on, 5 px, its
# edge lit), so the opening is 31 px; inside, a glimpse of the lit room: a back wall warming toward the hearth (stepped bands, low right),
# a shelf with a jug, a table and a chair in silhouette, plank floor, the hearth's fire low at the right (the only emissive pixels: the
# source). In front, the light falls out: the doorstep lit and a stepped wedge on the cobbles widening outward (whole bands, no halo).
# Usage: python tools/r31/a_evening_door.py   (reads Run 30's evening play from git: 2f8615d10~1, writes play + play_emit)
import os
import subprocess
import io
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(W, 'art', 'arenas', 'evening')
BASE = '2f8615d10~1'


def from_git(rel):  # the file on disk (tools/r31/a_town_all.py restores Run 30's first, then runs the steps in order)
    return np.asarray(Image.open(os.path.join(W, rel)).convert('RGBA')).copy()


play = from_git('art/arenas/evening/play.png')
emit = from_git('art/arenas/evening/play_emit.png')
LX0, LX1 = 127, 131   # the leaf, edge-on
X0, X1, Y0, Y1 = 132, 162, 233, 284  # the opening
STEP = (127, 285, 166, 289)
emit[Y0:Y1 + 1, 120:170] = 0


def warm(c, k):
    return np.clip(np.asarray(c, float) * (1 - k) + np.array([232, 146, 82]) * k, 0, 255).astype(np.uint8)


w = X1 - X0 + 1
h = Y1 - Y0 + 1
for y in range(Y0, Y1 + 1):
    t = (y - Y0) / (h - 1)
    for x in range(X0, X1 + 1):
        u = (x - X0) / (w - 1)
        k = 0.22 + 0.5 * t ** 1.3 + 0.35 * u * t
        k = round(k * 6) / 6  # stepped bands
        c = np.array([38, 22, 34]) + np.array([150, 84, 42]) * k
        if x - X0 < 2:
            c = c * 0.55  # the frame's inner shadow
        play[y, x, :3] = np.clip(c, 0, 255).astype(np.uint8)
        play[y, x, 3] = 255
# the floor planks (lit from the right)
for y in range(Y1 - 3, Y1 + 1):
    for x in range(X0, X1 + 1):
        u = (x - X0) / (w - 1)
        play[y, x, :3] = (np.array([84, 46, 38]) + np.array([70, 40, 18]) * u * (0.6 if (x + 2 * y) % 5 == 0 else 1.0)).astype(np.uint8)
# a shelf with a jug and a cup (left)
sy = Y0 + 16
play[sy, X0 + 2:X0 + 14, :3] = (58, 32, 34)
play[sy - 5:sy, X0 + 5:X0 + 8, :3] = (50, 28, 32)
play[sy - 6, X0 + 6, :3] = (50, 28, 32)
play[sy - 3:sy, X0 + 10:X0 + 12, :3] = (54, 30, 34)
# a table and a chair in silhouette (middle), against the warm wall
ty = Y1 - 12
play[ty, X0 + 8:X0 + 20, :3] = (46, 26, 30)
play[ty + 1, X0 + 8:X0 + 20, :3] = (36, 20, 26)
for lx in (X0 + 9, X0 + 18):
    play[ty + 2:Y1 - 3, lx, :3] = (36, 20, 26)
play[ty - 7:Y1 - 3, X0 + 23, :3] = (40, 22, 28)  # the chair's back
play[ty + 3, X0 + 21:X0 + 24, :3] = (40, 22, 28)
play[ty + 4:Y1 - 3, X0 + 21, :3] = (40, 22, 28)
# the hearth's fire low at the right: the source (emissive)
fire = {(X1 - 3, Y1 - 4): 1, (X1 - 2, Y1 - 4): 1, (X1 - 1, Y1 - 4): 1, (X1 - 2, Y1 - 5): 2, (X1 - 3, Y1 - 5): 1, (X1 - 2, Y1 - 6): 2,
        (X1 - 1, Y1 - 5): 1, (X1 - 4, Y1 - 4): 0}
for (fx, fy), lvl in fire.items():
    col = [(200, 104, 60), (236, 150, 74), (252, 204, 120)][lvl]
    play[fy, fx, :3] = col
    emit[fy, fx] = (*col, 255)
# the leaf, edge-on: dark wood, its outer edge lit by the room
for y in range(Y0, Y1 + 1):
    play[y, LX0:LX1 + 1, :3] = (44, 26, 34)
    play[y, LX1, :3] = (120, 66, 52)
    play[y, LX0, :3] = (26, 16, 28)
# the doorstep lit, and the light on the cobbles: a stepped wedge widening outward
x0, y0, x1, y1 = STEP
for y in range(y0, y1 + 1):
    for x in range(x0, x1):
        if X0 - 2 <= x <= X1 + 2:
            play[y, x, :3] = warm(play[y, x, :3], 0.45 if y == y0 else 0.3)
for y in range(y1 + 1, y1 + 12):
    d = y - y1
    lo, hi = X0 - 2 - d, X1 + 2 + 2 * d
    k = [0.32, 0.32, 0.24, 0.24, 0.24, 0.16, 0.16, 0.16, 0.08, 0.08, 0.08][d - 1]
    for x in range(lo, hi):
        if play[y, x, 3] > 0:
            edge = 0.5 if (x == lo or x == hi - 1) else 1.0
            play[y, x, :3] = warm(play[y, x, :3], k * edge)
Image.fromarray(play, 'RGBA').save(os.path.join(D, 'play.png'))
Image.fromarray(emit, 'RGBA').save(os.path.join(D, 'play_emit.png'))
print('evening door redrawn: opening', X1 - X0 + 1, 'px')
