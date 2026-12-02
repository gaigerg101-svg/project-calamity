"""Run 31 F: the Deep Forest's play pictures from the Forest's own ground (reuse first): s6's graded ground strip (art y >= 664, world
y >= 304) cut to each chunk. d1's river: the ground removed over the gap (local x 200..760) with the banks drawn as slopes (the earth's
cut face stepping down 1 px per 2 px over 14 px, its top lip kept, a dark ink edge): no straight cut-off edges (GG's test 2).
Writes art/arenas/forest/d0_play.png (640 x 720) and d1_play.png (960 x 720)."""
from PIL import Image
src = Image.open('art/arenas/forest/s6_play_r30.png').convert('RGBA')
INK = (7, 14, 21, 255)
EARTH = (18, 36, 47, 255)

def strip(x0, w):
    out = Image.new('RGBA', (w, 720), (0, 0, 0, 0))
    x = 0
    while x < w:  # tile s6's 960 px strip
        part = src.crop(((x0 + x) % 960, 0, min(960, (x0 + x) % 960 + w - x), 720))
        out.alpha_composite(part, (x, 0))
        x += part.width
    return out

d0 = strip(0, 640)
d0.save('art/arenas/forest/d0_play.png')

d1 = strip(320, 960)
px = d1.load()
G0, G1 = 200, 760
FLOOR_ART = 680  # world y 320
for x in range(G0, G1):
    for y in range(640, 720):
        px[x, y] = (0, 0, 0, 0)
# banks: a rounded lip (radius 4) and an inked earth face down into the water on both sides
FACE = [(0, 4), (1, 2), (2, 1), (3, 1)]  # (px in from the edge, rows cut from the top at that column)
for k, cut in FACE:
    for x in (G0 - 1 - k, G1 + k):
        for y in range(640, FLOOR_ART + cut - 12):
            pass
        top = None
        for y in range(640, 720):
            if px[x, y][3]:
                top = y
                break
        if top is None:
            continue
        for y in range(top, top + cut):
            px[x, y] = (0, 0, 0, 0)
        px[x, top + cut] = INK
for x in (G0 - 1, G1):
    for y in range(FLOOR_ART, 720):
        if px[x, y][3]:
            px[x, y] = INK
    for y in range(FLOOR_ART, 720):
        xx = x - 1 if x == G0 - 1 else x + 1
        if px[xx, y][3]:
            px[xx, y] = EARTH
d1.save('art/arenas/forest/d1_play.png')
print('ok')

d2 = strip(160, 640)
d2.save('art/arenas/forest/d2_play.png')
print('d2 ok')
# Run 31 F (the lead, 04:15): the s6 strip's drawn light shafts came along in the crops (a hard pale slab in the Amber Clearing):
# everything above the ground band (art row 650) is cleared in d0..d5 (A's LightShafts are the Deep's rays). Run after the crops.
