# Run 31 lane A, item 4 (S's ask, the opening's "touched" beat, note 6a): the still "touched" from one create_image_pro take
# (docs/pixellab_log_r31.md A12, style = the town still: one painter with the other shots), cropped from its 24/12 px white margin to
# 640x360, then by hand: ONE eye lit Ichor amber (#e08a14 core, #8a4410 rim: never the parry gold), her fingertips cooled to a pale
# grey-blue (the cost: cold hands), the doorway's warm light pulled down a step so the lamp and the eye are the warmest things.
# Usage: python tools/r31/a_still_touched.py
import os
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
raw = np.asarray(Image.open(os.path.join(W, 'proofs', 'r31', 'a', 'still', 'raw.png')).convert('RGB')).astype(float)
a = raw[12:372, 24:664].copy()
OX, OY = 24, 12
# into the shots' range (checks30 contrast: local contrast and edge step were x1.3 the bible's): a grade toward the dusk violet
a = a * 0.76 + np.array([16, 13, 26])
# the eye (raw 316,209): a hard 2 px iris + a 1 px rim under it
for (x, y, c) in ((316, 209, (224, 138, 20)), (317, 209, (224, 138, 20)), (316, 210, (138, 68, 16))):
    a[y - OY, x - OX] = c
# her fingertips (raw x 279-288, y 233-252): skin pixels -> pale grey-blue
for y in range(233, 253):
    for x in range(278, 289):
        r, g, b = a[y - OY, x - OX]
        if r > b + 6 and r > 110:
            L = 0.3 * r + 0.55 * g + 0.15 * b
            a[y - OY, x - OX] = (L * 0.82, L * 0.9, L * 1.12)
# the doorway (raw x 560-640, y 120-340): warm pixels one step cooler and darker
reg = a[120 - OY:340 - OY, 560 - OX:640 - OX]
warm = (reg[..., 0] > reg[..., 2] + 20) & (reg.sum(-1) > 260)
reg[warm] = reg[warm] * np.array([0.82, 0.84, 0.95])
out = np.clip(a, 0, 255).astype(np.uint8)
d = os.path.join(W, 'art', 'stills', 'touched')
os.makedirs(d, exist_ok=True)
Image.fromarray(out, 'RGB').save(os.path.join(d, 'back.png'))
print('still touched written', out.shape)
