"""Run 31 F item 2: the init for the climbing tree + the gate trunk (s3 / j0), world x 40..420, y 0..320 (380 x 320).
The current pieces (Run 30's pixflux tree with its shelves at the collider heights; Run 29's hanging trunk) recomposed: the trunk carried
down to the floor on a root flare (copied from the climbing tree's own base, mirrored), a shallow hollow at its foot lit amber. Magenta
background (keyed out after). Writes art/wip/r31f/tree_init.png."""
from PIL import Image, ImageDraw
SRC = 'art/arenas/forest/s3_play_r30.png'
X0, Y0, W, H = 40, 360, 380, 320
im = Image.open(SRC).convert('RGBA').crop((X0, Y0, X0 + W, Y0 + H))
# the floor band (world y >= 318) is not part of this picture: the chunk's ground stays
for y in range(318, H):
    for x in range(W):
        im.putpixel((x, y), (0, 0, 0, 0))
# the trunk's lower part: rows 230..280 of the trunk (local x 262..356) stretched down to 318
trunk = im.crop((262, 200, 357, 280))
ext = trunk.resize((95, 118), Image.NEAREST)
im.alpha_composite(ext, (262, 200))
# a root flare: the climbing tree's base (local x 140..250, rows 270..318), mirrored, under the trunk
base = im.crop((150, 262, 260, 318)).transpose(Image.FLIP_LEFT_RIGHT)
im.alpha_composite(base, (258, 262))
# the hollow: a dark arch at the foot with an amber rim and two glow points (the light source)
d = ImageDraw.Draw(im)
d.ellipse((288, 262, 330, 330), fill=(12, 10, 14, 255))
d.arc((286, 260, 332, 332), 180, 360, fill=(200, 122, 42, 255), width=2)
for p in [(300, 296), (316, 290), (309, 304)]:
    d.rectangle((p[0], p[1], p[0] + 2, p[1] + 2), fill=(255, 176, 72, 255))
bg = Image.new('RGBA', (W, H), (255, 0, 255, 255))
bg.alpha_composite(im)
bg.convert('RGB').save('art/wip/r31f/tree_init.png')
print('init', bg.size)
