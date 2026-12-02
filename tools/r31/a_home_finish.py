# Run 31 lane A: home31's hand fixes after the one create_image_pro take (proofs/r31/a/home/a1_raw.png, docs/pixellab_log_r31.md A1):
# (1) the flat black band under the floor carried on as the foundation's own stones, darkening with depth; (2) the near-blacks opened
# toward the dusk violet until the frame's near-black share sits in the style bible's range (checks30 contrast: <= 0.172; the bible 0.156),
# the darkest outlines kept; (3) written opaque (a painting), plus the emissive layer (the fire's and the candle's cores only).
# Usage: python tools/r31/a_home_finish.py
import os
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
a = np.asarray(Image.open(os.path.join(W, 'proofs', 'r31', 'a', 'home', 'a1_raw.png')).convert('RGB')).astype(float)
Y = np.array([0.299, 0.587, 0.114])
src = a[348:362].copy()
for y in range(362, 384):
    a[y] = src[(y - 362) % 14] * max(0.55, 0.9 - (y - 362) * 0.016)
# the second, smaller portrait right of the post (x 449-460, y 273-288) competed with the mother's (player's eye, head 1): plastered over
# with the warm wall beside it (the same rows, 14 px right)
def _bx(row):
    for x in range(436, 480):
        if a[row, x, 0] - a[row, x, 2] > 18:
            return x
    return 480
b0, b1 = _bx(270), _bx(291)
for y in range(271, 291):
    bx = int(round(b0 + (b1 - b0) * (y - 270) / 21.0))
    for x in range(447, 463):
        a[y, x] = a[266 - (y - 271) % 5, x] if x < bx else a[y, min(x + 16, 499)]
# the B1 critic (home): the loft read as a near-black band; the floor props had no contact shadows; the window's light did not reach the
# bed. (a) the loft's darkest back wall lifted in two steps, warmer over the hearth (the chimney's warmth) and cooler at the left;
# (b) a 2-3 px darker strip on the planks under the cot, the chest, the stools and the table, reaching right (the hearth is right, but
# the key here is the moon at the left window: shadows fall right); (c) the moonlight on the cot's blanket: its lit pixels a step bluer.
Ll = a @ Y
for y in range(88, 172):
    for x in range(60, 640):
        if Ll[y, x] < 30:
            u = x / 688.0
            warmth = np.array([20, 10, 8]) * u + np.array([6, 8, 18]) * (1 - u)
            a[y, x] = a[y, x] + warmth * (1.0 if Ll[y, x] < 18 else 0.6)
for (x0, x1) in ((196, 290), (302, 340), (428, 450), (454, 492), (490, 510)):
    for y, k in ((340, 0.55), (341, 0.65), (342, 0.8)):
        for x in range(x0, x1 + 4):
            a[y, x] = a[y, x] * k
for y in range(312, 332):
    for x in range(198, 290):
        c = a[y, x]
        if c @ Y > 70:
            a[y, x] = c * 0.8 + np.array([92, 108, 150]) * 0.2
L = a @ Y
# the big flat blacks (the loft's back, the gaps under the furniture) lift flat toward the dusk violet (each pixel
# of an area that is dark on all four sides: outlines, which border lit pixels, stay black)
dk = L < 14
inner = dk.copy()
inner[1:-1, 1:-1] &= dk[:-2, 1:-1] & dk[2:, 1:-1] & dk[1:-1, :-2] & dk[1:-1, 2:]
inner[[0, -1], :] = False
inner[:, [0, -1]] = False
yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
m = inner
a[m] = np.array([26, 18, 38])
a[dk & ~m] += np.array([7, 5, 10])  # the outlines: a step toward violet (the game's grade darkens the deepest values ~8)
cut = 0
L2 = a @ Y
print('near-black share in view: %.3f (cut %.1f)' % ((L2[10:370, 24:664] < 14).mean(), cut))
out = np.clip(a, 0, 255).astype(np.uint8)
d = os.path.join(W, 'art', 'arenas', 'home31')
Image.fromarray(out, 'RGB').save(os.path.join(d, 'play.png'))
e = np.zeros((out.shape[0], out.shape[1], 4), dtype=np.uint8)
for (x0, y0, x1, y1, rmin, gmin) in ((515, 300, 568, 336, 225, 150), (466, 296, 480, 312, 200, 150)):
    sub = out[y0:y1, x0:x1].astype(int)
    mm = (sub[..., 0] > rmin) & (sub[..., 1] > gmin)
    e[y0:y1, x0:x1][mm, :3] = out[y0:y1, x0:x1][mm]
    e[y0:y1, x0:x1][mm, 3] = 255
Image.fromarray(e, 'RGBA').save(os.path.join(d, 'play_emit.png'))
print('written', d)
