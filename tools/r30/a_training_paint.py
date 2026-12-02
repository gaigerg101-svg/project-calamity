# Run 30 lane A: the training ground PAINTED to fit its blockout (rule 2). Writes art/arenas/training/{far,play}.png (mid removed) and
# prints the colliders' new tops. Reuse first (rule 3):
#   far  = the opening's world still (art/stills/world/back.png): the dead god become a mountain, the valley and its river (GG likes it:
#          16_shot_mountain). From the yard you see the same god the opening named.
#   play = the road's painted ground (art/arenas/road/play_r29.png, its grass and roots; the props on it masked and filled from a clean
#          stretch), tiled with flips across 960; the props from 6 pixflux calls (docs/pixellab_log_r30.md A4-A9), each quantised to the
#          scene's own colours (the ground + the world still) and set on the ground line with a contact shadow.
# After it: python tools/r30/a_grade.py 0.92 9,7,13 far.png play.png, then the valley band shadowed (rows from a wave at ~236:
# x0.86 / x0.76 / x0.68, cooled) so the hero reads against it (ITER_A 17:49). The props' x come from rooms/story/spaces/training.tscn's markers. Usage: python tools/r30/a_training_paint.py
from PIL import Image
import numpy as np
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(W, 'proofs', 'r30', 'a', 'training')
OUT = os.path.join(W, 'art', 'arenas', 'training')
ROOM_W, FLOOR = 960, 320


def rgba(p):
    return np.asarray(Image.open(p).convert('RGBA')).copy()


# ---- far: the world still
far = rgba(os.path.join(W, 'art', 'stills', 'world', 'back.png'))

# ---- the ground strip from the road (rows 306..360 of x 0..470), props masked
road = rgba(os.path.join(W, 'art', 'arenas', 'road', 'play_r29.png'))
G0 = 306
strip = road[G0:360, 0:470].copy()
clean = road[G0:360, 160:225].copy()  # a stretch with no prop on it
for a, b in ((112, 162), (222, 292), (322, 392), (402, 470)):
    for x in range(a, b):
        cx = (x - a) % clean.shape[1]
        top = 322 - G0  # above the roots' row the props stand: take the clean stretch's grass there
        strip[:top, x] = clean[:top, cx]
ground = np.zeros((360, ROOM_W, 4), dtype=np.uint8)
x = 0
flip = False
while x < ROOM_W:
    s = strip[:, ::-1] if flip else strip
    w = min(s.shape[1], ROOM_W - x)
    ground[G0:360, x:x + w] = s[:, :w]
    x += w
    flip = not flip
play = ground.copy()

# the scene's colours (for the props)
pal_src = np.concatenate([far[..., :3].reshape(-1, 3), strip[strip[..., 3] > 0][:, :3]])
pal = np.unique((pal_src // 4) * 4, axis=0).astype(float)


def fit(sprite):
    s = sprite.copy()
    m = s[..., 3] >= 128
    s[..., 3] = np.where(m, 255, 0)
    c = s[m][:, :3].astype(float) * 0.86 + np.array([6, 4, 12])  # into the dusk (a touch darker, toward violet)
    d = ((c[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    s[m, :3] = pal[d.argmin(1)].astype(np.uint8)
    return s


def bbox(s):
    ys, xs = np.where(s[..., 3] > 0)
    return xs.min(), ys.min(), xs.max(), ys.max()


def shadow(cx, half):
    for x in range(int(cx - half), int(cx + half) + 1):
        if 0 <= x < ROOM_W:
            for y in (FLOOR - 1, FLOOR, FLOOR + 1):
                if play[y, x, 3] > 0:
                    play[y, x, :3] = (play[y, x, :3].astype(float) * 0.55).astype(np.uint8)


def put(sprite, cx, name):
    """Feet (the sprite's lowest opaque row) on the floor line, centred on cx. Returns its world bbox."""
    s = fit(sprite)
    x0, y0, x1, y1 = bbox(s)
    s = s[y0:y1 + 1, x0:x1 + 1]
    h, w = s.shape[:2]
    left = int(round(cx - w / 2))
    top = FLOOR - h
    shadow(cx, w / 2 + 2)
    region = play[top:top + h, left:left + w]
    m = s[..., 3] > 0
    region[m] = s[m]
    print('%-6s x %d-%d y %d-%d (w %d h %d)' % (name, left, left + w - 1, top, FLOOR - 1, w, h))
    return left, top, w, h


# the back fence (behind the action), sections end to end with flips
fence = rgba(os.path.join(P, 'fence.png'))
fx0, fy0, fx1, fy1 = bbox(fence)
fence = fence[fy0:fy1 + 1, fx0:fx1 + 1]
x = 96
k = 0
while x + fence.shape[1] <= 904:
    s = fit(fence[:, ::-1] if k % 2 else fence)
    h, w = s.shape[:2]
    m = s[..., 3] > 0
    play[FLOOR - h + 1:FLOOR + 1, x:x + w][m] = s[m]
    x += w - 3
    k += 1

stile = rgba(os.path.join(P, 'stile.png'))
hay2 = rgba(os.path.join(P, 'hay2.png'))
hx0, hy0, hx1, hy1 = bbox(hay2)
row = hay2[hy0:hy1 + 1, hx0:hx1 + 1]
hay = np.zeros((row.shape[0] * 2 - 2, row.shape[1] + 6, 4), dtype=np.uint8)  # the bales two high, the top row set back 6 px
hay[row.shape[0] - 2:, 0:row.shape[1]] = row
top_row = hay[0:row.shape[0], 6:6 + row.shape[1]]
m = row[..., 3] > 0
top_row[m] = row[m]
post = rgba(os.path.join(P, 'post_big.png'))  # A14 (the lead: the first post read tiny under the mountain)
pb = post[76:84]
purple = (pb[..., 2].astype(int) > pb[..., 1].astype(int) + 25) & (pb[..., 3] > 0)  # its painted purple puddle: our contact shadow instead
pb[purple] = 0
frame = rgba(os.path.join(P, 'frame_big.png'))  # A15
frame[:, 100:] = 0  # a stray speck at its right edge
frame = np.concatenate([frame[0:116], frame[112:134], frame[116:]], axis=0)  # the posts 22 px taller: the sack's bottom above his head

boxes = {}
boxes['stile'] = put(stile, 389, 'stile')
boxes['hay'] = put(hay, 510, 'hay')
boxes['post'] = put(post, 640, 'post')
boxes['frame'] = put(frame, 765, 'frame')

for n, im in (('far', far), ('play', play)):
    Image.fromarray(im, 'RGBA').save(os.path.join(OUT, n + '.png'))
if os.path.exists(os.path.join(OUT, 'mid.png')):
    os.remove(os.path.join(OUT, 'mid.png'))
    if os.path.exists(os.path.join(OUT, 'mid.png.import')):
        os.remove(os.path.join(OUT, 'mid.png.import'))
print('painted:', OUT)
