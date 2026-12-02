# Run 30 lane A (GG note 14: "lighting contrast is a little too high"): a grade, not a redraw. Each opaque pixel c -> lift + c * k, the
# lift a dusk violet (the shadows open toward the sky's colour, never toward grey). Brings a space's frames into the style bible's range
# (tools/r30/checks30.py contrast: near-black share, 8x8 local contrast, edge step; x1.1 of the bible's median). Emissive layers are left
# alone (a flame stays the brightest). Keeps alpha 0/255.
# Usage: python tools/r30/a_grade.py <k> <r,g,b lift> <png> [<png> ...]   (each file is rewritten; git has the original)
import sys
import numpy as np
from PIL import Image

k = float(sys.argv[1])
lift = np.array([float(v) for v in sys.argv[2].split(',')])
for p in sys.argv[3:]:
    im = Image.open(p).convert('RGBA')
    a = np.asarray(im).astype(float)
    rgb = np.clip(lift + a[..., :3] * k, 0, 255)
    out = np.dstack([rgb, a[..., 3:4]]).round().astype('uint8')
    Image.fromarray(out, 'RGBA').save(p)
    print('graded', p, 'k', k, 'lift', lift.tolist())
