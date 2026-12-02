"""Run 31 F item 2: places the cleaned climbing tree + gate trunk (art/wip/r31f/tree_clean.png, 340 x 318) into s3's play picture at
local x 60, art y 360 (world y 0), over Run 30's two trees (erased in x 40..420, art y 300..677; the ground band from art y 678 kept).
Writes art/arenas/forest/s3_play_r31.png and proofs/r31/f/tree_colliders.png (the shelves' tops measured; the colliders drawn)."""
import json
from PIL import Image, ImageDraw
base = Image.open('art/arenas/forest/s3_play_r30.png').convert('RGBA')
tree = Image.open('art/wip/r31f/tree_clean.png').convert('RGBA')
OX, OY = 60, 360
px = base.load()
for y in range(300, 678):
    for x in range(40, 420):
        px[x, y] = (0, 0, 0, 0)
# the gate trunk's own light (the lead's eye, 01:00: dark as the far trees, only its hollow read): its bark lifted toward the cool moss
# tone, a 1-2 px moonlight rim on its left (lit) edge, and the hollow's amber spilling on the roots round it (whole pixels, alpha 255)
tp = tree.load()
GX0 = 220  # the gate trunk's columns in the picture (its body and roots)
HOLLOW = (243, 290)  # the hollow's centre in the picture
def lift(c, k, tint):
    r, g, b, a = c
    return (min(255, int(r + (tint[0] - r) * k)), min(255, int(g + (tint[1] - g) * k)), min(255, int(b + (tint[2] - b) * k)), 255)
for y in range(tree.height):  # the lead (03:50): no luma lift (it read as a pale slab): a darker core, a moonlit rim on its lit (left) side,
    xs = [x for x in range(GX0, tree.width) if tp[x, y][3]]  # a dark ink outline on its right, and the hollow's amber on the roots round it
    if not xs:
        continue
    x0, x1 = xs[0], xs[-1]
    for x in xs:
        c = tp[x, y]
        if c[0] > 150 and c[1] < 140:  # the amber itself stays
            continue
        d = ((x - HOLLOW[0]) ** 2 + ((y - HOLLOW[1]) * 1.4) ** 2) ** 0.5
        if d < 46:
            tp[x, y] = lift(c, 0.30 * (1 - d / 46), (200, 122, 42))
        else:
            core = 1.0 - min(1.0, (x - x0) / max(1.0, (x1 - x0) * 0.35))  # 0 at the lit edge .. 1 deeper in
            k = 0.82 + 0.18 * (1.0 - core) if x - x0 < 6 else 0.82
            tp[x, y] = (int(c[0] * k), int(c[1] * k), int(c[2] * k), 255)
    if y < 286:
        tp[x0, y] = (150, 192, 180, 255)
        if x0 + 1 <= x1:
            tp[x0 + 1, y] = lift(tp[x0 + 1, y], 0.45, (120, 164, 152))
    tp[x1, y] = (8, 12, 14, 255)
# Run 31 F (the B1 critic, 3/5: "a bright cyan, hard-edged pasted block"): the whole picture toned to the room: saturation down 30 %,
# value down 12 %, pulled toward the Forest's slate (#24343a), and a further 25 % darker toward the base (the floor's shade); the top 12 rows
# (the stump crown) dissolve into the canopy in a 4x4 Bayer dither.
import colorsys
B = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
SL = (36, 52, 58)
for y in range(tree.height):
    for x in range(tree.width):
        r, g, b, a = tp[x, y]
        if not a:
            continue
        if r > 150 and g < 140:  # the hollow's amber keeps its light
            continue
        h, l, sat = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        if x >= GX0:  # the gate trunk keeps its own light (bgwall: toned down it read as background again); only its cyan goes
            rr, gg, bb = colorsys.hls_to_rgb(h, l, sat * 0.8)
            tp[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), 255)
            continue
        sat *= 0.7
        l *= 0.88 * (1.0 - 0.25 * max(0.0, (y - 160) / 158.0))
        rr, gg, bb = colorsys.hls_to_rgb(h, l, sat)
        rr, gg, bb = rr * 255 * 0.85 + SL[0] * 0.15, gg * 255 * 0.85 + SL[1] * 0.15, bb * 255 * 0.85 + SL[2] * 0.15
        tp[x, y] = (int(rr), int(gg), int(bb), 255)
top = {}
for x in range(tree.width):
    for y in range(tree.height):
        if tp[x, y][3]:
            top[x] = y
            break
for x, y0 in top.items():
    if x >= 230:  # the gate trunk's crown stays (the crossing lands on it)
        continue
    for y in range(y0, min(y0 + 12, 24)):  # only the crown above the walk line (y 29 = picture row 29): the slab and limb stay
        if tp[x, y][3] and (B[(x & 3) + (y & 3) * 4] + 0.5) / 16.0 > (y - y0) / 12.0:
            tp[x, y] = (0, 0, 0, 0)
# the gate trunk's right side ran into the picture's border (a straight cut): a jagged bark edge, inked
import random
rnd = random.Random(7)
cut = 2
for y in range(tree.height):
    cut = max(1, min(7, cut + rnd.choice([-1, 0, 0, 1])))
    if not tp[tree.width - 1, y][3]:
        continue
    for k in range(cut):
        tp[tree.width - 1 - k, y] = (0, 0, 0, 0)
    if tp[tree.width - 1 - cut, y][3]:
        tp[tree.width - 1 - cut, y] = (12, 20, 24, 255)
base.alpha_composite(tree, (OX, OY))
# Run 31 F (the B1 walk stuck on the treetop): the crossing is one continuous walk: a piece of the same limb bridges the slab's end to the
# limb (local x 180..228, its moss top on the walk line y 29) so the colliders join (110..222, 222..316) and every one stands on a drawing
br = Image.open('art/arenas/forest/deep/branch.png').convert('RGBA').crop((20, 0, 70, 37))
base.alpha_composite(br, (180, 360 + 29 - 2))
# contact shadows: an ordered-dither dark band on the ground's top rows under both trunks' feet (the floor's own colours darkened)
bp = base.load()
for (cx, hw) in [(OX + 105, 80), (OX + 270, 74)]:
    for x in range(cx - hw, cx + hw):
        for dy in range(0, 6):
            y = 360 + 318 + dy
            r, g, b, a = bp[x, y]
            if not a:
                continue
            d = abs(x - cx) / hw + dy / 8.0
            if d < 1.0 and (B[(x & 3) + (dy & 3) * 4] + 0.5) / 16.0 < (1.0 - d):
                bp[x, y] = (int(r * 0.55), int(g * 0.55), int(b * 0.6), 255)
base.save('art/arenas/forest/s3_play_r31.png')
# measure: for each opaque run in each column, the top pixels that have air above (surfaces), world y = art y - 360
t = tree.load()
surf = {}
for x in range(tree.width):
    for y in range(1, tree.height):
        if t[x, y][3] and not t[x, y - 1][3]:
            surf.setdefault(y, []).append(x + OX)
rows = sorted((y, min(xs), max(xs), len(xs)) for y, xs in surf.items() if len(xs) >= 12)
print('surfaces (world y, x0, x1, count):', rows)
view = Image.new('RGBA', (460, 340), (40, 60, 70, 255))
view.alpha_composite(base.crop((20, 360, 480, 700)))
d = ImageDraw.Draw(view)
plats = [(172, 89, 88), (116, 116, 37), (160, 154, 55), (89, 207, 56), (161, 263, 57), (110, 40, 100), (222, 40, 94), (564, 44, 52)]
for x, y, w in plats:
    d.rectangle((x - 20, y, x - 20 + w, y + 1), outline=(255, 60, 60, 255))
d.rectangle((316 - 20, 40, 380 - 20, 320), outline=(255, 200, 0, 255))
view.resize((920, 680), Image.NEAREST).save('proofs/r31/f/tree_colliders.png')
