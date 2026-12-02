"""Run 31 F (the lead's note: the floor ended in a hard black step into the water): a shore at each river bank of the Deep's play
pictures: the ground's lip slopes down into the water over 18 px as a mud wedge (two earth tones, dithered), with reed tufts and a pale
wet line at the waterline (world y 323 = art row 683). Banks: d1 x 200 (left bank, water to the right) and 760 (right bank), d4 x 880."""
import random
from PIL import Image
MUD = [(30, 44, 46, 255), (22, 34, 38, 255), (14, 24, 28, 255)]
REED = (52, 82, 70, 255)
WET = (90, 128, 120, 255)
TOP, WATER = 680, 683
B = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def shore(path, x, water_right, seed):
    im = Image.open(path).convert('RGBA'); px = im.load(); rnd = random.Random(seed)
    for k in range(18):  # k px out over the water: the wedge's top falls 1 px per 3, down to the waterline + 6 under it
        xx = x + k if water_right else x - 1 - k
        top = TOP + k // 3
        for y in range(top, min(720, WATER + 8 - k // 4)):
            d = (y - top) / 8.0
            c = MUD[0] if d < 0.4 else (MUD[1] if d < 0.9 else MUD[2])
            if (B[(xx & 3) + (y & 3) * 4] + 0.5) / 16.0 < 0.15 and d > 0.3:
                c = MUD[2]
            px[xx, y] = c
        if top <= WATER:
            px[xx, WATER] = WET
        if k % 5 == 1 and k < 14:
            h = rnd.randint(4, 9)
            for y in range(top - h, top):
                px[xx, y] = REED
    for dx in range(-3, 4):  # the old ink face at the cut: earth
        xx = x - 1 + dx if water_right else x + dx
        for y in range(TOP, 720):
            if px[xx, y][3] and px[xx, y][:3] == (7, 14, 21):
                px[xx, y] = MUD[1]
    im.save(path)


shore('art/arenas/forest/d1_play.png', 200, True, 1)
shore('art/arenas/forest/d1_play.png', 760, False, 2)
shore('art/arenas/forest/d4_play.png', 880, False, 3)
print('ok')
