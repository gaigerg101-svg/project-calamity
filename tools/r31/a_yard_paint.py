# Run 31 lane A: the yard course PAINTED to its blockout (tools/r31/a_yard_layout.py, the contract with lane S). Writes
# art/arenas/training31/{far,play,dummy}.png. Reuse first:
#   far    = Run 30's yard far (the world still: the dead god as a mountain, the river behind the fence), unchanged;
#   ground = Run 30's graded yard ground + back fence (art/arenas/training/play.png x 96-360, a stretch with no prop), tiled with flips to 1600;
#   pits   = cut into that ground: dark earth walls lit on the left lip, a cold stream at the bottom (the ditch is a real ditch);
#   props  = Run 31 create_image_pro picks (docs/pixellab_log_r31.md A2-A7) + Run 30's post and sack frame, each quantised to the scene's
#            colours, feet on their ground (the floor or a solid's top), a contact shadow under each. Nothing stands in front of the fence
#            that the hero can't touch: every prop here is a step, a target or the dummy's arm.
# Usage: python tools/r31/a_yard_paint.py
import os
import sys
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(W, 'tools', 'r31'))
from a_yard_layout import SOLIDS, GAPS, MARKERS, DUMMY_PIVOT, DUMMY_ROPE, ROOM_W, FLOOR  # noqa: E402

P31 = os.path.join(W, 'proofs', 'r31', 'a', 'yard', 'props')
P30 = os.path.join(W, 'proofs', 'r30', 'a', 'training')
OUT = os.path.join(W, 'art', 'arenas', 'training31')


def rgba(p):
    return np.asarray(Image.open(p).convert('RGBA')).copy()


old = rgba(os.path.join(W, 'art', 'arenas', 'training', 'play.png'))
far = rgba(os.path.join(W, 'art', 'arenas', 'training', 'far.png'))
strip = old[:, 96:360].copy()
play = np.zeros((360, ROOM_W, 4), dtype=np.uint8)
x, flip = 0, False
while x < ROOM_W:
    s = strip[:, ::-1] if flip else strip
    w = min(s.shape[1], ROOM_W - x)
    play[:, x:x + w] = s[:, :w]
    x += w
    flip = not flip

# the scene's colours (for the props): the far plate + the ground
pal_src = np.concatenate([far[far[..., 3] > 0][:, :3], strip[strip[..., 3] > 0][:, :3]])
pal = np.unique((pal_src // 4) * 4, axis=0).astype(float)


def tint(sprite, k=0.86):
    """The new props were drawn in the scene's style already: only into the dusk (darker, toward violet), no re-quantise (the hay stays
    straw-gold, not the palette's nearest pink)."""
    s = sprite.copy()
    m = s[..., 3] >= 128
    s[..., 3] = np.where(m, 255, 0)
    s[m, :3] = np.clip(s[m][:, :3].astype(float) * k + np.array([4, 2, 12]), 0, 255).astype(np.uint8)
    return s


def desat(s, t):
    """Toward its own grey by t (the straw's gold stays under the hero's brightness: the palette rule)."""
    s = s.copy()
    m = s[..., 3] > 0
    c = s[m][:, :3].astype(float)
    g = (c @ np.array([0.3, 0.55, 0.15]))[:, None]
    s[m, :3] = np.clip(c * (1 - t) + g * t + np.array([3, 0, 8]) * t, 0, 255).astype(np.uint8)
    return s


def relight_hay(s):
    """The lead, head 1: the hay wall read as one flat slab. Seams between bales deepened (any pixel darker than its bale's mean -> x0.55),
    each bale its own tone (a +-8 % wobble by bale), the top row lit, the right third turned from the light (x0.8 -> x0.6 at the edge)."""
    s = crop(s.copy())
    h, w = s.shape[:2]
    m = s[..., 3] > 0
    c = s[..., :3].astype(float)
    L = c @ np.array([0.3, 0.55, 0.15])
    k = np.ones((h, w))
    bh, bw = h / 4.0, w / 3.0
    for by in range(4):
        for bx in range(3):
            y0, y1, x0, x1 = int(by * bh), int((by + 1) * bh), int(bx * bw), int((bx + 1) * bw)
            cell = m[y0:y1, x0:x1]
            if cell.sum() == 0:
                continue
            mean = L[y0:y1, x0:x1][cell].mean()
            kk = k[y0:y1, x0:x1]
            kk *= 1.0 + 0.08 * ((by * 3 + bx * 5) % 3 - 1)
            kk[L[y0:y1, x0:x1] < mean * 0.8] *= 0.55
    k[:max(2, int(bh * 0.25)), :] *= 1.12
    xs = np.arange(w)
    side = np.clip((xs - w * 0.5) / (w * 0.5), 0, 1)
    k *= (1.0 - 0.45 * side ** 0.7)[None, :]
    s[..., :3] = np.clip(c * k[..., None], 0, 255).astype(np.uint8)
    s[~m] = 0
    return s


def dusk(s, t=0.5):
    """The B1 critic: the props read warm-yellow and pasted against the violet dusk. Into the scene's light: each pixel toward its own
    luminance in the dusk's violet (t), a little darker, and the left (lit) third keeps a touch of the sky's pink; the rest cools."""
    s = s.copy()
    m = s[..., 3] > 0
    c = s[..., :3].astype(float)
    L = (c @ np.array([0.3, 0.55, 0.15]))[..., None]
    violet = L * np.array([0.92, 0.84, 1.18])
    out = c * (1 - t) + violet * t
    w = s.shape[1]
    xs = np.arange(w)[None, :, None]
    lit = np.clip(1.0 - xs / (w * 0.4), 0, 1)
    out = out * 0.88 + lit * np.array([10, 2, 6])
    s[..., :3] = np.where(m[..., None], np.clip(out, 0, 255), c).astype(np.uint8)
    return s


def fit(sprite, k=0.9):
    s = sprite.copy()
    m = s[..., 3] >= 128
    s[..., 3] = np.where(m, 255, 0)
    c = s[m][:, :3].astype(float) * k + np.array([5, 3, 10])  # into the dusk: a touch darker, toward violet
    d = ((c[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    s[m, :3] = pal[d.argmin(1)].astype(np.uint8)
    return s


def crop(s):
    ys, xs = np.where(s[..., 3] > 0)
    return s[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def shade(x0, x1, y, rows=2, k=0.55):
    """A contact shadow: the ground's own pixels darkened under a prop's feet (never a floating oval)."""
    for yy in range(y, y + rows):
        seg = play[yy, max(0, x0):min(ROOM_W, x1)]
        m = seg[..., 3] > 0
        seg[m, :3] = (seg[m, :3].astype(float) * (k + 0.15 * (yy - y))).astype(np.uint8)


def put(sprite, left, bottom, shadow=True):
    s = sprite
    h, w = s.shape[:2]
    top = bottom - h
    if shadow:
        shade(left - 1, left + w + 5, bottom, 3)  # the light is from the left: the shadow reaches a few px further right
    reg = play[top:bottom, left:left + w]
    m = s[..., 3] > 0
    reg[m] = s[m]
    return left, top, w, h


def fit_to(sprite, w, h):
    """Crop to the drawn pixels and pad/trim to exactly w x h (bottom-aligned, centred): no scaling (rule 2)."""
    s = crop(sprite)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    sh, sw = s.shape[:2]
    sx = max(0, (sw - w) // 2)
    dx = max(0, (w - sw) // 2)
    cw = min(w, sw)
    ch = min(h, sh)
    out[h - ch:h, dx:dx + cw] = s[sh - ch:sh, sx:sx + cw]
    return out


# ---- the ground band (the B1 critic: "a flat 40 px strip with faint root squiggles"): darker with depth (it falls away to the river's
# bank), a worn path along the walk line (a lighter, browner strip where feet go, broken), stones set in it with lit tops, and grass tufts
# standing 2-4 px over the line, so the floor reads as ground with a near edge, not a stripe
grng = np.random.default_rng(1331)
for y in range(FLOOR + 4, 360):
    k = 1.0 - (y - FLOOR - 4) / 36.0 * 0.38
    row = play[y, :, :3].astype(float) * k + np.array([2, 1, 6]) * (1 - k)
    play[y, :, :3] = np.clip(row, 0, 255).astype(np.uint8)
for x in range(ROOM_W):  # the worn path: rows 321-323, broken where the grass wins
    if (np.sin(x / 23.0) + 0.6 * np.sin(x / 7.3)) > -0.4:
        for y in (FLOOR + 1, FLOOR + 2, FLOOR + 3):
            c = play[y, x, :3].astype(float)
            play[y, x, :3] = np.clip(c * 0.7 + np.array([74, 58, 60]) * 0.3, 0, 255).astype(np.uint8)
x = 6
while x < ROOM_W - 6:  # stones
    y = FLOOR + int(grng.integers(5, 26))
    w = int(grng.integers(2, 5))
    dk = 1.0 - (y - FLOOR) / 40.0 * 0.4
    play[y:y + 2, x:x + w, :3] = (np.array([70, 64, 82]) * dk).astype(np.uint8)
    play[y, x:x + w, :3] = (np.array([96, 88, 108]) * dk).astype(np.uint8)
    play[y + 2, x:x + w, :3] = (np.array([22, 18, 30]) * dk).astype(np.uint8)
    x += int(grng.integers(18, 46))
x = 3
while x < ROOM_W - 3:  # grass tufts over the line
    h = int(grng.integers(2, 5))
    for t in range(h):
        for dx in (0, 2) if t < h - 1 else (1,):
            if play[FLOOR - 1 - t, x + dx, 3] == 0 or t == 0:
                play[FLOOR - 1 - t, x + dx] = (54, 70, 52, 255) if t < h - 1 else (72, 92, 64, 255)
    x += int(grng.integers(5, 17))

# ---- the pits (the lead, head 1: "hard-cut black rectangles"): each wall an irregular earth face (its x wanders row by row and leans in
# with depth, never a straight vertical cut), stones and root ends in it, the near wall in shadow and the far wall lit (light from the
# left), the inside fading darker toward a cold stream; on both lips the grass hangs a few px over the edge with a dark root line under it.
ground0 = play.copy()
rng = np.random.default_rng(31)
STONE = (np.array([78, 66, 84]), np.array([52, 44, 62]))
ROOT = np.array([46, 32, 40])
for a, b in GAPS:
    wl = [0] * 40
    wr = [0] * 40
    for d in range(40):  # the walls' wander: left face leans right, right face leans left with depth (a V-ish ditch), +-1 px noise
        wl[d] = int(min(18, 3 + d // 2) + rng.integers(-1, 2))
        wr[d] = int(min(18, 3 + d // 2) + rng.integers(-1, 2))
    for yy in range(FLOOR, 360):
        depth = yy - FLOOR
        l_face, r_face = a + max(0, wl[depth]), b - 1 - max(0, wr[depth])
        for xx in range(a, b):
            src = ground0[FLOOR + 8 + (depth * 5 + xx) % 28, xx, :3].astype(float)
            if xx <= l_face:      # the near wall (faces right, away from the light): earth in shadow
                c = src * 0.72 + np.array([8, 4, 14])
            elif xx >= r_face:    # the far wall (faces the light): a lit earth face
                c = src * 1.05 + np.array([16, 10, 10])
            else:                 # the open inside: darker with depth
                c = src * max(0.3, 0.6 - depth * 0.01) + np.array([6, 3, 14])
            if 27 <= depth <= 33 and l_face < xx < r_face:  # the stream between the walls
                c = np.array([44, 56, 82]) if (xx * 3 + yy * 5) % 11 else np.array([76, 96, 122])
                if depth == 27:
                    c = np.array([86, 104, 130])
            elif depth > 33 and l_face < xx < r_face:
                c = np.array([18, 14, 28])
            play[yy, xx, :3] = np.clip(c, 0, 255).astype(np.uint8)
            play[yy, xx, 3] = 255
        # each face's edge: a dark 1 px line where it meets the open inside
        for ex in (l_face + 1, r_face - 1):
            if a <= ex < b and depth < 27:
                play[yy, ex, :3] = (24, 18, 32)
    # stones and root ends set in the walls
    for k in range(5):
        d = int(rng.integers(4, 24))
        for side in (0, 1):
            x = a + max(0, wl[d]) - 1 if side == 0 else b - max(0, wr[d])
            col = STONE[side]
            play[FLOOR + d:FLOOR + d + 2, x - 1:x + 2, :3] = col
            play[FLOOR + d - 1, x, :3] = col + 14
    for side in (0, 1):
        for k in range(3):
            d = int(rng.integers(2, 16))
            x0 = a + max(0, wl[d]) if side == 0 else b - 1 - max(0, wr[d])
            ln = int(rng.integers(3, 6))
            for t in range(ln):
                xx = x0 + (t if side == 0 else -t)
                play[FLOOR + d + t // 2, xx, :3] = ROOT
    # the grass lips: the ground's top rows hang 2-4 px over each edge, ragged, a dark root line under
    for side, edge in ((0, a), (1, b - 1)):
        for k in range(int(rng.integers(2, 5)) + 2):
            ov = k
            xx = edge + ov if side == 0 else edge - ov
            h = max(1, 4 - k)
            for yy in range(FLOOR - 2, FLOOR + h):
                srcx = edge - 3 - ov if side == 0 else edge + 3 + ov
                play[yy, xx, :3] = ground0[yy, srcx, :3]
            play[FLOOR + h, xx, :3] = (22, 16, 28)

pick = {
    'crates': dusk(tint(rgba(os.path.join(P31, 'crates_0.png')))),
    'hay': dusk(relight_hay(desat(tint(rgba(os.path.join(P31, 'hay_1.png')), 0.64), 0.4)), 0.4),
    'lumber': dusk(tint(rgba(os.path.join(P31, 'lumber_7.png')))),
    'cart': dusk(tint(rgba(os.path.join(P31, 'cart_2.png')))),
    'arm': tint(rgba(os.path.join(P31, 'arm_2.png'))),
    'dummy': tint(rgba(os.path.join(P31, 'dummy2_3.png'))),
}
# the arm's own rope is cut (the dummy's rope is the dummy's: it swings with it)
pick['arm'][36:, :32] = 0

# the home's gable end at the yard's left (Run 31 A10): the back door the hero comes out of (its door centre on the Door marker, ~x 58),
# the house running off the left edge; feet (the stone step's bottom row, y 149) on the floor line
home_end = tint(rgba(os.path.join(P31, 'cottage_1.png')), 0.9)
he_left, he_top = -10, FLOOR - 149
hh, hw = home_end.shape[:2]
for yy in range(hh):
    for xx in range(hw):
        X, Yy = he_left + xx, he_top + yy
        if 0 <= X < ROOM_W and 0 <= Yy < 360 and home_end[yy, xx, 3] > 0:
            play[Yy, X] = home_end[yy, xx]
shade(0, he_left + 112, FLOOR, 2)

# the course's right end: a half-open gate in the fence to the river path (A11), its right post at the room's wall (x 1600): the room
# closes on a drawn thing, not on fence running off the edge
gate = crop(dusk(tint(rgba(os.path.join(P31, 'gate_3.png')))))
put(gate, ROOM_W - 2 - gate.shape[1], FLOOR + 1)

# the dummy's arm, behind the landing: the beam's rope point (25, 36) on the pivot
ax, ay = DUMMY_PIVOT[0] - 25, DUMMY_PIVOT[1] - 36
arm = pick['arm']
m = arm[..., 3] > 0
reg = play[ay:ay + arm.shape[0], ax:ax + arm.shape[1]]
reg[m] = arm[m]

# the steps: each exactly its solid's box, feet on the floor
for n, key in (('Crates', 'crates'), ('HayWall', 'hay'), ('Landing', 'lumber'), ('Cart', 'cart')):
    x0, top, x1 = SOLIDS[n]
    w, h = x1 - x0, FLOOR - top
    s = crop(pick[key])
    if key == 'cart':  # the cart's bed is the step: its top at the solid's top, the wheels on the ground
        sh, sw = s.shape[:2]
        left = (x0 + x1) // 2 - sw // 2
        put(s, left, FLOOR)
        print('%-8s x %d-%d y %d-%d (drawn %dx%d, solid %dx%d)' % (n, left, left + sw, FLOOR - sh, FLOOR, sw, sh, w, h))
        continue
    s = fit_to(pick[key], w, h + 2)
    put(s, x0, FLOOR + 2 if n != 'HayWall' else FLOOR + 1)
    print('%-8s x %d-%d top %d' % (n, x0, x1, top))

# the post (Run 30's, its painted puddle removed) and the sack frame (Run 30's, the posts 22 px taller), at their markers
post = rgba(os.path.join(P30, 'post_big.png'))
pb = post[76:84]
purple = (pb[..., 2].astype(int) > pb[..., 1].astype(int) + 25) & (pb[..., 3] > 0)
pb[purple] = 0
post = crop(dusk(fit(post), 0.35))
put(post, MARKERS['PostSpot'][0] - post.shape[1] // 2, FLOOR)
frame = rgba(os.path.join(P30, 'frame_big.png'))
frame[:, 100:] = 0
frame = np.concatenate([frame[0:116], frame[112:134], frame[116:]], axis=0)
frame = crop(dusk(fit(frame), 0.35))
put(frame, MARKERS['SackSpot'][0] + 3 - frame.shape[1] // 2, FLOOR)

# the dummy, BODY ONLY (S, 02:15: it swings by translation, so S draws the rope, 1 px #5c4840, from the pivot to the body's top-centre
# each tick); its own drawn rope (the thin top rows) cut. The node sits at (0, DUMMY_TOP) under DummyPivot, centered=false, offset (-w/2, 0).
d = crop(pick['dummy'])
rows = (d[..., 3] > 0).sum(1)
top = 0
while top < d.shape[0] and rows[top] <= 3:
    top += 1
d = crop(d[top:])
Image.fromarray(d, 'RGBA').save(os.path.join(OUT, 'dummy.png'))
print('dummy body', d.shape[1], 'x', d.shape[0], 'offset', -(d.shape[1] // 2))

Image.fromarray(play, 'RGBA').save(os.path.join(OUT, 'play.png'))
Image.fromarray(far, 'RGBA').convert('RGB').save(os.path.join(OUT, 'far.png'))  # an opaque painting
print('painted', OUT)
