# Run 31 lane A (GG screenshot 12, the lead's reading: "the bridge's ground band and the black strip under the near cliff"; brief item 5:
# "the bridge's under-view: the hard vertical rock edge, the flat strip"). On the road's Run 29 play picture and Run 30's gorge layer:
#   (1) the near ground's grass/earth band ended in a ruler-straight bottom edge over a near-black cliff (luma 3-25): the edge now wanders
#       (+-7 px), the earth darkens toward it, roots hang 3-9 px over the cliff with stones in the lip, a 2 px overhang shadow under it;
#   (2) the cliff below lifted out of black toward the dusk violet (x1.45 + violet), darkening with depth (no pure black), its 160 px tile
#       seams broken by shifting each tile's rows;
#   (3) the gorge's flat bottom strip (y 424-440, one flat colour) becomes the river mist under the bridge: two wavy bands lighter than
#       the forest above, the forest's own rows showing through between them;
#   (4) the gorge's hard vertical left edge (x 1138, straight top to bottom) gets a ragged rock edge (+-5 px per 4 rows) shadowed into
#       the near cliff.
# Usage: python tools/r31/a_road_ground.py   (rewrites art/arenas/road/play_r29.png and gorge_r30.png; git has the originals)
import os
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(W, 'art', 'arenas', 'road')
rng = np.random.default_rng(3131)
play = np.asarray(Image.open(os.path.join(D, 'play_r29.png')).convert('RGBA')).copy()
gorge = np.asarray(Image.open(os.path.join(D, 'gorge_r30.png')).convert('RGBA')).copy()
src = play.copy()
H = play.shape[0]
X1 = 1138  # the near ground ends here (the gorge's rock begins)
EDGE = 352

# (2) the cliff lifted and its tiles broken
for x in range(0, X1):
    shift = int(((x // 160) * 37) % 23)
    for y in range(EDGE, H):
        sy = EDGE + ((y - EDGE + shift) % (H - EDGE))
        c = src[sy, x, :3].astype(float)
        depth = (y - EDGE) / float(H - EDGE)
        c = c * 1.45 + np.array([12, 8, 22])
        c = c * (1.0 - 0.3 * depth)
        play[y, x, :3] = np.clip(c, 0, 255).astype(np.uint8)
        play[y, x, 3] = 255
lifted = play.copy()

# (1) the band's wandering lower edge, its shading, the roots and stones
edge = np.zeros(X1, int)
for x in range(X1):
    edge[x] = EDGE + int(round(4 * np.sin(x / 9.0) + 3 * np.sin(x / 23.0 + 1.0) + rng.integers(-1, 2)))
for x in range(X1):
    e = edge[x]
    for y in range(326, e):
        sy = y if y < EDGE else 336 + (y - EDGE) % 14
        t = (y - 326) / max(1.0, float(e - 326))
        play[y, x, :3] = np.clip(src[sy, x, :3].astype(float) * (1.0 - 0.25 * t), 0, 255).astype(np.uint8)
        play[y, x, 3] = 255
    for y in range(e, min(H, e + 2)):  # the overhang's shadow
        play[y, x, :3] = (lifted[y, x, :3].astype(float) * 0.45).astype(np.uint8)
    play[e - 1, x, :3] = (play[e - 1, x, :3].astype(float) * 0.7).astype(np.uint8)  # the earth's under-lip
x = 3
while x < X1 - 4:
    ln = int(rng.integers(3, 10))
    e = edge[x]
    for t in range(ln):
        yy = e + t
        xx = x + (1 if t > ln * 0.6 and x % 2 else 0)
        if yy < H:
            play[yy, xx, :3] = (52, 38, 44) if t < ln - 1 else (74, 58, 60)
    if rng.random() < 0.35:  # a stone in the lip
        sx = x + int(rng.integers(2, 6))
        play[e - 3:e - 1, sx:sx + 3, :3] = (86, 80, 96)
        play[e - 3, sx:sx + 3, :3] = (104, 98, 116)
    x += int(rng.integers(6, 15))

Y = np.array([0.299, 0.587, 0.114])


MIST = {(44, 50, 78), (56, 62, 92), (70, 76, 106)}


def nz(x: int, a: tuple, ph: float) -> float:
    return a[0] * np.sin(x / 31.0 + ph) + a[1] * np.sin(x / 11.0 + 2 * ph) + a[2] * np.sin(x / 4.3 + 3 * ph)


def ragged_mist(im: np.ndarray) -> None:
    """The lead, head 2: the gorge's mist was three flat bands with ruler edges, and the rock under the deck ended in a flat line under
    them. Each band's edges now wander at three scales; the lowest band hangs in fingers over the forest and the rock (the rock's top is
    broken by it); a lighter wisp layer rides the top; the column under the mist is the column's own forest/rock, moved to fit."""
    src = im.copy()
    for x in range(1138, im.shape[1]):
        col = src[:, x]
        ys = [y for y in range(300, 400) if col[y, 3] > 0 and tuple(int(v) for v in col[y, :3]) in MIST]
        if not ys:
            continue
        top, bot = ys[0], ys[-1] + 1
        t0 = top + max(0, int(round(2 + nz(x, (2, 1.5, 1), 0.3))))
        b1 = top + 16 + int(round(nz(x, (3, 2, 1), 1.1)))
        b2 = top + 26 + int(round(nz(x, (3, 1.5, 1), 2.3)))
        finger = max(0.0, 5 * np.sin(x / 19.0 + 0.7) + 3 * np.sin(x / 7.0) - 3) * 1.6
        b3 = bot + int(round(nz(x, (3, 2, 1), 3.7) + finger))
        for y in range(top, min(im.shape[0], max(bot, b3) + 1)):
            if y < t0:
                im[y, x, 3] = 0
                continue
            if y < b3:
                if y == t0:
                    c = (64, 70, 100)
                elif y < b1:
                    c = (44, 50, 78)
                elif y < b2:
                    c = (56, 62, 92)
                else:
                    c = (70, 76, 106) if y < b3 - 1 else (60, 66, 96)
                im[y, x, :3] = c
                im[y, x, 3] = 255
            else:
                sy = min(im.shape[0] - 1, bot + (y - b3))
                im[y, x] = src[sy, x]
        # below the mist the column continues shifted (so nothing is lost or doubled)
        if b3 < bot:
            for y in range(max(bot, b3), im.shape[0]):
                im[y, x] = src[min(im.shape[0] - 1, bot + (y - b3)), x]


def under_view(im: np.ndarray) -> None:
    """(4)+(3)+(2b) on one picture's gorge part (x >= 1138): the rock lifted like the near cliff, its left edge ragged and shadowed,
    the flat strip at the bottom turned to mist bands."""
    gx0 = 1138
    sub = im[EDGE:, gx0:]
    L = sub[..., :3].astype(float) @ Y
    rock = (sub[..., 3] > 0) & (L < 40) & ~((sub[..., 0] == 44) & (sub[..., 1] == 50) & (sub[..., 2] == 78))
    depth = (np.arange(EDGE, H) - EDGE)[:, None] / float(H - EDGE)
    lifted_rgb = sub[..., :3].astype(float) * 1.45 + np.array([12, 8, 22])
    lifted_rgb *= (1.0 - 0.3 * depth)[..., None]
    sub[rock, :3] = np.clip(lifted_rgb[rock], 0, 255).astype(np.uint8)
    lip = im[320:EDGE, gx0:gx0 + 64]  # the near cliff's rock lip above the band's line (it stayed black beside the lifted cliff)
    Ll = lip[..., :3].astype(float) @ Y
    rl = (lip[..., 3] > 0) & (Ll < 40)
    lip[rl, :3] = np.clip(lip[rl, :3].astype(float) * 1.45 + np.array([12, 8, 22]), 0, 255).astype(np.uint8)
    for y in range(324, H):
        j = int(round(3 * np.sin(y / 5.0) + 2 * np.sin(y / 13.0 + 2))) + 2
        for x in range(gx0, gx0 + max(0, j)):
            if im[y, x, 3] > 0:
                im[y, x, :3] = (im[y, x, :3].astype(float) * 0.55).astype(np.uint8)
        xe = gx0 + max(0, j)
        if im[y, xe, 3] > 0:
            im[y, xe, :3] = np.clip(im[y, xe, :3].astype(float) * 1.25 + 6, 0, 255).astype(np.uint8)
    # the gorge rock's far edge (x ~1412, ruler-straight rows 352-424): it now recedes as it falls (an undercut face) and wanders +-2,
    # the forest beyond carried in where the rock was cut back, a dark outline and a lit pixel on the face
    src2 = im.copy()
    for y in range(EDGE, 425):
        xr = 1412 - int((y - EDGE) * 0.35) - int(round(1.5 + 1.5 * np.sin(y / 3.0)))
        for x in range(xr + 1, 1432):
            im[y, x] = src2[y, min(im.shape[1] - 1, x + (1432 - xr) + 24)]
        im[y, xr, :3] = (20, 16, 30)
        if y % 3 == 0:
            im[y, xr - 1, :3] = np.clip(src2[y, xr - 1, :3].astype(int) + 22, 0, 255)
    fy0 = 424
    for x in range(gx0, im.shape[1]):
        w1 = fy0 + 2 + int(round(3 * np.sin(x / 17.0) + 1.0 * np.sin(x / 7.3)))
        w2 = fy0 + 10 + int(round(3 * np.sin(x / 21.0 + 1.3) + 1.5 * np.sin(x / 6.7 + 0.4)))
        if np.sin(x / 9.0) + np.sin(x / 3.7) > 1.3:
            w1 = -99  # the near line breaks where the far forest's crowns show through
        if np.sin(x / 13.0 + 2.0) + np.sin(x / 4.1) > 1.4:
            w2 = -99
        for y in range(fy0, H):
            c = im[y, x]
            if c[3] == 0 or not (c[0] == 44 and c[1] == 50 and c[2] == 78):
                continue
            base = im[fy0 - 1 - (y - fy0) % 12, x, :3].astype(float) * 0.85
            if w1 <= y < w1 + 3:
                base = np.array([70, 76, 106]) if y == w1 else np.array([56, 62, 92])
            elif w2 <= y < w2 + 4:
                base = np.array([62, 68, 98]) if y == w2 else np.array([48, 54, 84])
            im[y, x, :3] = np.clip(base, 0, 255).astype(np.uint8)


ragged_mist(play)
ragged_mist(gorge)
under_view(play)
under_view(gorge)

# (5) the seam under the bridge's anchor: the near cliff met the gorge's rock in a ruler-straight column at x 1138 (rows 352-440). Now a
# wandering crack (+-6 px) with the near texture on its left and the rock on its right, a dark crack line and a lit lip on the rock side;
# the grass band's square end rolls over into the rock (a diagonal corner, 8 px).
seam = play.copy()
for y in range(EDGE - 2, H):
    xb = 1138 + int(round(4 * np.sin(y / 6.0) + 2 * np.sin(y / 2.7)))
    for x in range(1128, 1150):
        if x < xb:
            sx = x if x < 1138 else 1137 - (x - 1138)  # the near texture mirrored past its end
            play[y, x] = seam[y, sx]
        else:
            sx = x if x >= 1138 else 1138 + (1138 - x)
            play[y, x] = seam[y, sx]
    play[y, xb, :3] = (18, 14, 26)
    if xb + 1 < play.shape[1]:
        play[y, xb + 1, :3] = np.clip(play[y, xb + 1, :3].astype(int) + 18, 0, 255)
for y in range(326, EDGE):
    cut = 1138 - max(0, (y - (EDGE - 8)))  # the band's corner rolls down and back 8 px
    for x in range(cut, 1140):
        play[y, x] = seam[y, min(play.shape[1] - 1, 1140 + (x - cut))]

# (6) the lead, head 3: the gorge still read as three stacked stripes. Depth instead: two far cliff walls step down and converge into it
# (the left one continues the near rock's face, the right one comes in from the far side), each a little darker and cooler than the
# rock in front; the mist only fills the wedge between them (ragged top, stepped bands, gone at the walls); the water shows only at the
# narrow bottom. Nothing runs edge to edge.
def gorge_depth(im: np.ndarray) -> None:
    src = im.copy()
    Hh = im.shape[0]
    x_end = im.shape[1]
    for y in range(321, Hh):
        d = y - 321
        xl = 1418 + int(round(30 + d * 1.0 + 6 * np.sin(y / 11.0) + 3 * np.sin(y / 3.7) + 2 * np.sin(y / 1.9)))
        xr = x_end - 110 - int(round(d * 1.3 + 7 * np.sin(y / 9.0 + 1) + 3 * np.sin(y / 3.3) + 2 * np.sin(y / 1.7)))
        x_start = 1413 - (int((y - EDGE) * 0.35) + int(round(1.5 + 1.5 * np.sin(y / 3.0))) if y >= EDGE else 0)
        for x in range(x_start + 1, x_end):
            if im[y, x, 3] == 0:
                continue
            if x <= xl:   # the left far wall: the near rock's own texture, pushed back (darker, cooler)
                c = src[360 + (y - 321) % 64, 1160 + (x * 7) % 240, :3].astype(float) * 0.78 + np.array([2, 4, 14])
                if x == xl:
                    c = c * 1.3 + 8  # its lit edge
            elif x >= xr:  # the right far wall, coming in from the far side
                c = src[360 + (y - 300) % 64, 1400 - (x * 5) % 240, :3].astype(float) * 0.7 + np.array([4, 6, 18])
                if x == xr:
                    c = c * 0.6
            else:
                w = max(1, xr - xl)
                u = (x - xl) / w
                c = src[y, x, :3].astype(float)
                if tuple(int(v) for v in src[y, x, :3]) in MIST or (y < 362 and c.sum() > 150):
                    c = np.array([40, 46, 76]) + np.array([10, 10, 14]) * (1 - abs(u - 0.5) * 2)  # the gorge's air, not a band
                # the mist in the wedge: lighter toward the middle, banded, its top ragged; none at the walls
                mt = 334 + int(round(3 * np.sin(x / 13.0) + 2 * np.sin(x / 5.1)))
                if y >= mt and u > 0.08 and u < 0.92:
                    core = 1 - abs(u - 0.5) * 2
                    k = round((0.25 + 0.35 * core) * max(0.0, 1 - (y - mt) / 70.0) * 4) / 4
                    c = c * (1 - k) + np.array([66, 72, 104]) * k
            im[y, x, :3] = np.clip(c, 0, 255).astype(np.uint8)


gorge_depth(play)
gorge_depth(gorge)
Image.fromarray(play, 'RGBA').save(os.path.join(D, 'play_r29.png'))
Image.fromarray(gorge, 'RGBA').save(os.path.join(D, 'gorge_r30.png'))
print('road ground + gorge redrawn')
