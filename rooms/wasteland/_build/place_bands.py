# Run 31 W: the PixelLab band pictures (art/wip/r31w/*_raw.png) trimmed to their drawn columns and rows and copied into
# art/arenas/wasteland/ (sky_far, mid_a/b, near_a/b). Alpha snapped to 0/255 (zero-mixel rule 3). No scaling.
import sys, os
from PIL import Image
W = sys.argv[1]
D = W + '/art/wip/r31w/'
O = W + '/art/arenas/wasteland/'
os.makedirs(O, exist_ok=True)
FOG = (0x75, 0x64, 0x6f)  # gate 6: the plain's dusk haze
HAZE = {'sky_far': 0.12, 'mid_a': 0.35, 'mid_b': 0.35, 'near_a': 0.22, 'near_c': 0.22}
def snap(im):
    im = im.convert('RGBA'); px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255 if a >= 128 else 0)
    return im
for raw, out, trim in [('wl_far_raw', 'sky_far', False), ('wl_mid_a_raw', 'mid_a', True), ('wl_mid_b_raw', 'mid_b', True),
                       ('wl_near_a_raw', 'near_a', True), ('wl_near_b_raw', 'near_b', True), ('wl_near_c_raw', 'near_c', False)]:
    p = D + raw + '.png'
    if not os.path.exists(p):
        continue
    im = snap(Image.open(p))
    if trim:
        bb = im.getbbox()
        im = im.crop((bb[0], 0, bb[2], bb[3]))  # keep the top (y placement), drop empty side columns and the empty bottom
    haze = HAZE.get(out, 0.0)
    if haze < 0.0:  # a near band pushed into shadow (the hero, mid-valued, reads against a darker bank: the value-separation check)
        px = im.load()
        for yy in range(im.height):
            for xx in range(im.width):
                r, g, b, a = px[xx, yy]
                if a:
                    px[xx, yy] = (int(r * (1 + haze)), int(g * (1 + haze)), int(b * (1 + haze)), 255)
    if haze > 0.0:  # the depth ladder (WORLD_PLAN §1): a farther band is flatter and nearer the dusk air (baked; no overlay, no alpha)
        px = im.load()
        for yy in range(im.height):
            for xx in range(im.width):
                r, g, b, a = px[xx, yy]
                if a:
                    px[xx, yy] = (int(r + (FOG[0] - r) * haze), int(g + (FOG[1] - g) * haze), int(b + (FOG[2] - b) * haze), 255)
    im.save(O + out + '.png')
    print(out, im.size)
