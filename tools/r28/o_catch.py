"""Run 28 O (the lead's last list (1), the catch at one scale): from the kept drawings, offline, native size.
- desire_hand_idle.png: the hand + forearm cropped to 120 px (the brief's 1/3 of the screen), 3 drawings side by side (hframes 3):
  A as drawn, B the fingertips relax 1 px, C the fingers curl up 1 px (a slow idle, never a 3 s still).
- desire_giant.png: Desire's old design as the GIANT behind him in the haze (the hand's owner): its drawing resampled smooth to 4x
  then flattened to 4 low-contrast haze tones at native size (no 4x pixel blocks), the halo arc and the opal eyes kept a step brighter.
"""
from PIL import Image, ImageFilter
import sys
R = sys.argv[1] if len(sys.argv) > 1 else '.'
D = R + '/assets/story/desire_old/'
CROP = 62  # the critic (Build 2): the hand <= ~80 px, ~1.5x him: the fingers, the palm and the cuff's top; the Ichor glow band covers the cut
X0 = 30

hand = Image.open(D + 'desire_hand.png').convert('RGBA').crop((X0, 0, 119, CROP))
W = hand.width


def shift_region(im, box, dy):
    out = im.copy()
    x0, y0, x1, y1 = box
    reg = im.crop(box)
    clear = Image.new('RGBA', reg.size, (0, 0, 0, 0))
    out.paste(clear, (x0, y0))
    out.paste(reg, (x0, y0 + dy), reg)
    return out

# the fingers: right of the palm (x >= 92), above the cuff (y < 26)
A = hand
B = shift_region(hand, (96 - X0, 0, W, 22), 1)
C = shift_region(hand, (100 - X0, 0, W, 18), -1)
sheet = Image.new('RGBA', (W * 3, CROP), (0, 0, 0, 0))
for i, im in enumerate((A, B, C)):
    sheet.paste(im, (i * W, 0))
px = sheet.load()
for y in range(sheet.height):
    for x in range(sheet.width):
        r, g, b, a = px[x, y]
        px[x, y] = (r, g, b, 255 if a >= 128 else 0)
sheet.save(D + 'desire_hand_idle.png')

src = Image.open(D + 'desire_old_idle.png').convert('RGBA')
K = 4
big = src.resize((src.width * K, src.height * K), Image.BICUBIC).filter(ImageFilter.SMOOTH_MORE)
big = big.crop((0, 0, big.width, 250))  # the head, the halo, the shoulders, the chest: the rest is lost in the gorge below
TONES = [(25, 20, 37), (33, 27, 48), (44, 38, 62), (60, 53, 82)]
EYE = (181, 180, 208)
out = Image.new('RGBA', big.size, (0, 0, 0, 0))
bp, op = big.load(), out.load()
sp = src.load()
for y in range(big.height):
    for x in range(big.width):
        r, g, b, a = bp[x, y]
        if a < 140:
            continue
        lum = 0.3 * r + 0.59 * g + 0.11 * b
        k = 0 if lum < 50 else (1 if lum < 100 else (2 if lum < 170 else 3))
        op[x, y] = TONES[k] + (255,)
# the haze swallows it downward: two ragged edges (a random walk per column, whole px), one tone darker below the first, gone below
# the second (flat steps, never a dither: no straight bottom edge)
import random
rng = random.Random(28)
e1, e2 = 150, 200
for x in range(big.width):
    e1 = max(130, min(170, e1 + rng.choice((-2, -1, 0, 1, 2))))
    e2 = max(180, min(240, e2 + rng.choice((-3, -2, -1, 0, 1, 2, 3))))
    for y in range(e1, big.height):
        c = op[x, y]
        if not c[3]:
            continue
        if y >= e2:
            op[x, y] = (0, 0, 0, 0)
        else:
            i = TONES.index(c[:3])
            op[x, y] = TONES[max(0, i - 1)] + (255,)
# the eyes: opal points where the drawing's eyes are (bright pixels in its face rows)
for y in range(14, 30):
    for x in range(src.width):
        r, g, b, a = sp[x, y]
        if a and b > r + 30 and b > 150:
            for dx in range(K - 1):
                for dy in range(K - 2):
                    X, Y = x * K + dx + 1, y * K + dy + 1
                    if 0 <= X < out.width and 0 <= Y < out.height:
                        op[X, Y] = EYE + (255,)
out.save(D + 'desire_giant.png')
print(sheet.size, out.size)
