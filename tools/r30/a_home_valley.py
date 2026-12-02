# Run 30 lane A (GG live 20:50: "the roof valley in the middle is a muddy thatch blob"): the valley between the two gables rebuilt from
# the right roof's own hip: its clean thatch (x 405-470, y 100-145, with the flat ridge board on top) tiled across the valley right of
# the left roof's slope, and under its eave the attic interior continued (x 420-500, y 146-192 of the right attic). Usage: run once.
from PIL import Image
import numpy as np
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(W, 'art', 'arenas', 'home28', 'play.png')
a = np.asarray(Image.open(P).convert('RGBA')).copy()
thatch = a[100:146, 405:470].copy()
attic = a[146:192, 420:500].copy()
for y in range(90, 192):
    edge = int(272 + (y - 80) * 0.72) + 3  # right of the left roof's gable slope
    for x in range(max(edge, 300), 405):
        if y < 100:
            a[y, x] = 0  # sky above the ridge
        elif y < 146:
            s = thatch[y - 100, (x - 300) % thatch.shape[1]]
            a[y, x] = s if s[3] > 0 else a[y, x] * 0
        else:
            a[y, x] = attic[y - 146, (x - 300) % attic.shape[1]]
Image.fromarray(a).save(P)
print('valley rebuilt')
