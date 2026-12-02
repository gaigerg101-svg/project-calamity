"""Run 31 F (GG's test 2, no cut-off edges): a picture's straight cut sides dissolve: a dithered fade (4x4 Bayer, whole pixels, alpha 0/255)
over `n` px from a side, plus a jagged bark profile on vertical sides (a 1 px dark ink on the new edge)."""
import random
from PIL import Image
B = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
INK = (10, 18, 22, 255)


def fade(im, side, n):
    px = im.load(); W, H = im.size
    for y in range(H):
        for x in range(W):
            d = {'top': y, 'left': x, 'right': W - 1 - x}[side]
            if d >= n or not px[x, y][3]:
                continue
            t = (B[(x & 3) + (y & 3) * 4] + 0.5) / 16.0
            if t > d / n:
                px[x, y] = (0, 0, 0, 0)


def jag(im, side, depth, seed):
    rnd = random.Random(seed); px = im.load(); W, H = im.size
    cut = 0
    for y in range(H):
        cut = max(0, min(depth, cut + rnd.choice([-1, 0, 0, 1])))
        for k in range(cut):
            x = k if side == 'left' else W - 1 - k
            px[x, y] = (0, 0, 0, 0)
        x = cut if side == 'left' else W - 1 - cut
        if 0 <= x < W and px[x, y][3]:
            px[x, y] = INK


s = Image.open('art/arenas/forest/deep/root_shaft.png').convert('RGBA')
fade(s, 'top', 22); jag(s, 'left', 6, 3); fade(s, 'left', 10)
s.save('art/arenas/forest/deep/root_shaft.png')
a = Image.open('art/arenas/forest/deep/river_arch.png').convert('RGBA')
fade(a, 'top', 28); fade(a, 'right', 14)
a.save('art/arenas/forest/deep/river_arch.png')
print('ok')
