# r31w: the style image for the Wasteland's bands: the road far painting (style bible frame 5) recoloured by luma to the `gate` dust ramp.
import json, sys
from PIL import Image
W = sys.argv[1]
pal = json.load(open(W + '/art/palette.json'))['biomes']['gate']
ramp = [tuple(int(h[i:i+2], 16) for i in (1, 3, 5)) for h in pal]
def recolour(im):
    im = im.convert('RGBA'); px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            l = (0.299*r + 0.587*g + 0.114*b) / 255.0
            i = min(len(ramp)-1, int(l * 1.25 * len(ramp)))
            px[x, y] = ramp[i] + (255,)
    return im
far = Image.open(W + '/art/arenas/road/far.png').crop((0, 0, 640, 300))
recolour(far).save(W + '/art/wip/r31w/style_road_gate.png')
