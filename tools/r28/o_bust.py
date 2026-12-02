"""Run 28 O (the Build 2 critic: the giant was a blurry upscale): Desire's old design as a CRISP native-size bust (PixelLab pro_from_style,
art/wip/r28o/desire_bust_b.png, style = the 114 px spike redraw) placed in the haze behind him. Offline, whole pixels:
- the halo ring made an OPEN arc (a sector at its top-right removed: it can never read as a disc or an orb);
- every colour pulled toward the gorge's dark (one flat lean: low contrast, the pixels stay sharp), the eyes kept a step brighter (opal);
- the lower body swallowed by the haze: two ragged edges (a random walk per column): one tone darker below the first, gone below the second.
Out: assets/story/desire_old/desire_giant.png."""
from PIL import Image
import math, random, sys
R = sys.argv[1] if len(sys.argv) > 1 else '.'
im = Image.open(R + '/art/wip/r28o/desire_bust_b.png').convert('RGBA')
p = im.load(); W, H = im.size
CX, CY = 92, 64  # the halo's centre (the head)
for y in range(0, 70):
    for x in range(W):
        r, g, b, a = p[x, y]
        if not a:
            continue
        lum = 0.3 * r + 0.59 * g + 0.11 * b
        d = math.hypot(x - CX, y - CY)
        ang = math.degrees(math.atan2(-(y - CY), x - CX))  # 0 = right, 90 = up
        if lum > 150 and d > 34 and 18 < ang < 62:  # the ring's top-right sector: open
            p[x, y] = (0, 0, 0, 0)
GORGE = (19, 15, 28)
K = 0.5  # the lean toward the dark
rng = random.Random(28)
e1, e2 = 150, 182
for x in range(W):
    e1 = max(138, min(162, e1 + rng.choice((-2, -1, 0, 1, 2))))
    e2 = max(170, min(198, e2 + rng.choice((-3, -2, -1, 0, 1, 2, 3))))
    for y in range(H):
        r, g, b, a = p[x, y]
        if not a:
            continue
        if y >= e2:
            p[x, y] = (0, 0, 0, 0)
            continue
        lum = 0.3 * r + 0.59 * g + 0.11 * b
        eye = 70 <= y <= 80 and b > r + 10 and lum > 120
        k = 0.18 if eye else (K if y < e1 else 0.68)
        p[x, y] = (round(r + (GORGE[0] - r) * k), round(g + (GORGE[1] - g) * k), round(b + (GORGE[2] - b) * k), 255)
im.save(R + '/assets/story/desire_old/desire_giant.png')
print('ok', im.size)
