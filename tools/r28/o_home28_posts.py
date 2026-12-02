"""Run 28 O (the lead's last list (6)): home28's fg.png had a ragged black band at each side (the joins critic's earlier note: the
house's hard side walls) that now read as the picture's edge. Each band and the two fg posts become drawn timber posts: a dark wood body
with vertical grain in two flat tones, a 1 px lit rim on the room side, joints at the loft beam and the floor (whole px, alpha 0/255)."""
from PIL import Image
import random, sys
R = sys.argv[1] if len(sys.argv) > 1 else '.'
P = R + '/art/arenas/home28/fg.png'
m = Image.open(P).convert('RGBA')
W, H = m.size
out = Image.new('RGBA', m.size, (0, 0, 0, 0))
o = out.load()
BODY = (26, 20, 34, 255); DARK = (17, 13, 24, 255); GRAIN = (36, 28, 44, 255); RIM = (64, 48, 60, 255); JOINT = (12, 9, 17, 255)
rng = random.Random(28)


def post(x0, x1, y0, rim_side):
    for x in range(x0, x1):
        for y in range(y0, H):
            o[x, y] = BODY
    for _ in range((x1 - x0) * 3):  # grain: short vertical strokes
        gx = rng.randrange(x0 + 1, x1 - 1)
        gy = rng.randrange(y0, H)
        for y in range(gy, min(H, gy + rng.randrange(8, 40))):
            o[gx, y] = GRAIN if rng.random() < 0.6 else DARK
    rx = x1 - 1 if rim_side > 0 else x0
    for y in range(y0, H):
        o[rx, y] = RIM
    for jy in (196, 197, 318, 319):  # the loft beam's and the floor's joints
        if jy >= y0:
            for x in range(x0, x1):
                o[x, jy] = JOINT
    if y0 > 0:
        for x in range(x0, x1):
            o[x, y0] = RIM

post(0, 18, 0, 1)            # the left frame post (was a ragged band): its lit rim faces the room
post(W - 16, W, 0, -1)       # the right frame post
post(150, 164, 208, 1)       # the two near posts (were flat dark)
post(692, 706, 208, -1)  # (the Build 2 critic: at the walk's camera the post at 600 stood over Corvin: moved right of him)
out.save(P)
print('ok', out.size)
