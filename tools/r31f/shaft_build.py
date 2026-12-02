"""Run 31 F: art/arenas/forest/deep/root_shaft.png rebuilt from the kept take (art/wip/r31f/shaft_0.png): alpha 0/255, the white frame
lines out, the cut sides (top, left, right) as jagged root silhouettes inked dark (a dithered fade read as a dotted band: no), the right
root wall lifted toward the moss tone with a moonlit inner rim (the bgwall check)."""
import random
from PIL import Image
INK = (10, 18, 22, 255)
s = Image.open('art/wip/r31f/shaft_0.png').convert('RGBA'); px = s.load(); W, H = s.size
for y in range(H):
    for x in range(W):
        r, g, b, a = px[x, y]
        px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
        if (y < 14 or y > H - 14) and a >= 128 and r > 200 and g > 200 and b > 200:
            px[x, y] = (0, 0, 0, 0)


def jag_v(side, depth, seed):
    rnd = random.Random(seed); cut = depth // 2
    for y in range(H):
        cut = max(1, min(depth, cut + rnd.choice([-2, -1, 0, 0, 1, 2])))
        xs = [x for x in range(W) if px[x, y][3]]
        if not xs:
            continue
        edge = xs[0] if side == 'left' else xs[-1]
        if (side == 'left' and edge > 2) or (side == 'right' and edge < W - 3):
            continue  # not touching the border here: a drawn edge, keep it
        for k in range(cut):
            xx = edge + k if side == 'left' else edge - k
            px[xx, y] = (0, 0, 0, 0)
        xx = edge + cut if side == 'left' else edge - cut
        if 0 <= xx < W and px[xx, y][3]:
            px[xx, y] = INK


def jag_top(depth, seed):
    rnd = random.Random(seed); cut = depth // 2
    for x in range(W):
        cut = max(2, min(depth, cut + rnd.choice([-3, -1, 0, 1, 3])))
        ys = [y for y in range(H) if px[x, y][3]]
        if not ys or ys[0] > 16:
            continue
        for k in range(cut):
            px[x, ys[0] + k] = (0, 0, 0, 0)
        if px[x, ys[0] + cut][3]:
            px[x, ys[0] + cut] = INK


jag_top(12, 5); jag_v('left', 7, 3); jag_v('right', 7, 11)


def lift(c, k, t):
    r, g, b, a = c
    return (min(255, int(r + (t[0] - r) * k)), min(255, int(g + (t[1] - g) * k)), min(255, int(b + (t[2] - b) * k)), 255)


for y in range(H):  # the lead (04:15): no lift (it read as a pale slab): the wall a touch darker, a moonlit rim on its inner edge
    xs = [x for x in range(168, W) if px[x, y][3]]
    if not xs:
        continue
    for x in xs:
        if px[x, y] != INK:
            r, g, b, a = px[x, y]
            px[x, y] = (int(r * 0.85), int(g * 0.85), int(b * 0.88), 255)
    edge = next((x for x in range(120, W) if px[x, y][3] and not px[x - 1, y][3]), -1)  # the wall's real inner edge (after the shaft's air)
    if edge >= 0:
        px[edge, y] = (150, 192, 180, 255)
        if edge + 1 < W and px[edge + 1, y][3]:
            px[edge + 1, y] = lift(px[edge + 1, y], 0.4, (120, 164, 152))
s.save('art/arenas/forest/deep/root_shaft.png')
print('ok', s.getbbox())
