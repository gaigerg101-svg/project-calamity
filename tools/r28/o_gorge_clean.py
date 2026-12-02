"""Run 28 O (the lead's last list (3)): lane W's gorge walls (art/arenas/gorge/mid.png) carry checker-dither bands where its pieces
were blended (~every 176 px). A copy for the awakening with each band turned into a solid shade step: every checker pixel (and its
neighbours) takes the colour of the nearest clean pixel above or below in its column, so the two tones meet on one hard edge."""
from PIL import Image
import sys
R = sys.argv[1] if len(sys.argv) > 1 else '.'
m = Image.open(R + '/art/arenas/gorge/mid.png').convert('RGBA')
p = m.load(); W, H = m.size
mask = set()
for y in range(1, H - 1):
    for x in range(1, W - 1):
        c = p[x, y]
        if c[3] == 0:
            continue
        if p[x - 1, y] != c and p[x + 1, y] != c and p[x, y - 1] != c and p[x, y + 1] != c and (p[x - 1, y - 1] == c or p[x + 1, y + 1] == c):
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if p[x + dx, y + dy][3]:
                        mask.add((x + dx, y + dy))
out = m.copy(); o = out.load()
lum = lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
for (x, y) in mask:  # the band's two dither tones become one: the darker of its 3x3 (a solid shade, a hard step to the clean rock)
    cs = [p[x + dx, y + dy] for dx in (-1, 0, 1) for dy in (-1, 0, 1) if 0 <= x + dx < W and 0 <= y + dy < H and p[x + dx, y + dy][3]]
    o[x, y] = min(cs, key=lum)
# dotted rows (a run of >= 4 alternating pixels along a row: the seams' dashed lines) take the darker tone, solid
o2 = out.load()
for y in range(H):
    x = 2
    while x < W:
        s0 = x
        while x < W and o2[x, y][3] and o2[x, y] != o2[x - 1, y] and o2[x, y] == o2[x - 2, y]:
            x += 1
        if x - s0 >= 4:
            a_, b_ = o2[s0 - 1, y], o2[s0 - 2, y]
            d = min((a_, b_), key=lum)
            for xx in range(s0 - 2, x):
                o2[xx, y] = d
        x += 1
out.save(R + '/assets/cutscenes/opening/gorge_mid_clean.png')
print(len(mask), 'px stepped')
