# Run 30 lane A (the lead 18:50: "evening 2/5"): the evening's street (art/arenas/evening, the town's geometry at night) gets the town's
# fixes and its own light. Rewrites play.png / play_emit.png in place (git has the old ones):
#  1. block 2's gable house = the town's new house (pixflux A3), quantised to the EVENING's own colours (no new generation);
#  2. block 1's left roof slate -> weathered brown (as the town), darker for the night;
#  3. block 1's gable house: a fieldstone ground floor (as the town);
#  4. the door behind the step (x 125-165) ajar: the leaf pushed in, the room's warm light in the gap by the handle (play_emit: it glows, it has a
#     source: the hearth inside, Corvin's voice comes from there).
# Usage: python tools/r30/a_evening.py
from PIL import Image
import numpy as np
import colorsys
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(W, 'art', 'arenas', 'evening')
play = np.asarray(Image.open(os.path.join(D, 'play.png')).convert('RGBA')).copy()
emit = np.asarray(Image.open(os.path.join(D, 'play_emit.png')).convert('RGBA')).copy()

# 1. the new house, quantised to the evening's colours of the house it replaces
src = play[76:300, 330:458].copy()
v = np.asarray(Image.open(os.path.join(W, 'proofs', 'r30', 'a', 'town', 'gable2_t1.png')).convert('RGBA')).astype(float).copy()
v[:45, 112:, 3] = 0
v[..., 3] = np.where(v[..., 3] >= 128, 255, 0)
ms, mv = src[..., 3] > 0, v[..., 3] > 0
S, V = src[ms][:, :3].astype(float), v[mv][:, :3]
T = (V - V.mean(0)) / V.std(0) * S.std(0) + S.mean(0)
pal = np.unique(S.astype(int), axis=0).astype(float)
Q = pal[((T[:, None, :] - pal[None, :, :]) ** 2).sum(-1).argmin(1)]
v2 = v.copy()
v2[mv, :3] = Q
for y in range(160, 186):  # the shop sign: a plain board
    for x in range(103, 123):
        if v2[y, x, 3] > 0 and v[y, x, :3].mean() > 110:
            v2[y, x, :3] = S[S.sum(1).argsort()[len(S) // 4]]
reg = play[76:300, 330:458]
reg[ms] = 0
reg[v2[..., 3] > 0] = v2[v2[..., 3] > 0].astype(np.uint8)
emit[76:300, 330:458] = 0

# 2. block 1's left roof
for y in range(84, 152):
    for x in range(0, 112):
        r, g, b, a = play[y, x]
        if a == 0:
            continue
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        if 0.62 < h < 0.85 and l < 0.6:
            rr, gg, bb = colorsys.hls_to_rgb(0.99, l * 0.78, s * 0.45)
            play[y, x, :3] = [int(rr * 255), int(gg * 255), int(bb * 255)]


# 3. block 1's gable house: fieldstone ground floor (its plaster tones -> a stone ramp by luminance, running-bond mortar), door/window kept
def excluded(x, y):
    return (123 <= x <= 167 and 224 <= y <= 292) or (176 <= x <= 207 and 225 <= y <= 268)


y0, y1, x0, x1 = 222, 281, 113, 229
cells = [(x, y) for y in range(y0, y1) for x in range(x0, x1) if play[y, x, 3] > 0 and not excluded(x, y)]
cols = np.array([play[y, x, :3] for x, y in cells]).astype(int)
uniq, cnt = np.unique(cols, axis=0, return_counts=True)
plaster = {tuple(c) for c in uniq[cnt.argsort()[::-1][:5]] if c.mean() > 25}
for x, y in cells:
    c = tuple(int(v) for v in play[y, x, :3])
    if c not in plaster:
        continue
    lum = sum(c) / 3.0
    stone = np.array([0.62, 0.74, 1.05]) * lum * 0.95
    r = (y - y0) // 6
    off = 5 if r % 2 else 0
    mort = ((y - y0) % 6 == 5) or ((x - x0 + off) % 10 == 9)
    play[y, x, :3] = np.clip(stone * (0.7 if mort else 1.0), 0, 255).astype(np.uint8)

# 4. the door behind the step ajar (hinge left, handle right): the leaf (x 128-146) pushed in and darker, the gap (x 147-162) warm
WARM = [(120, 58, 44), (176, 92, 56), (214, 132, 74)]
for y in range(233, 285):
    for x in range(147, 163):
        k = 0 if x < 150 else (1 if x < 154 else 2)  # brightest toward the frame: the room's light
        play[y, x, :3] = WARM[k]
        play[y, x, 3] = 255
        emit[y, x, :3] = WARM[k]
        emit[y, x, 3] = 255
    for x in range(128, 147):
        if play[y, x, 3] > 0:
            play[y, x, :3] = (play[y, x, :3].astype(float) * 0.62).astype(np.uint8)
Image.fromarray(play).save(os.path.join(D, 'play.png'))
Image.fromarray(emit).save(os.path.join(D, 'play_emit.png'))
print('evening street done')
