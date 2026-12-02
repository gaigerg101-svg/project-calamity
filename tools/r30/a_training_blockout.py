# Run 30 lane A: the training ground's BLOCKOUT (grey shapes, rule 2: block out, then paint). Writes art/arenas/training/{far,mid,play}.png.
# The yard at the town's edge (beat 4): ~1.5 screens (room 960), floor 320. Left: the last town wall and the gate. A back fence along the
# yard, the river behind it, the dead god as a long ridge of land on the horizon. Lessons left to right: move (open ground), jump (a low
# stone stile, solid, 22 px), a hay step (one-way, 32 px), the practice post (combo), the beam with a hanging sack (air kick).
# The positions here are the tscn's markers (rooms/story/spaces/training.tscn). Usage: python tools/r30/a_training_blockout.py
from PIL import Image, ImageDraw
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(W, 'art', 'arenas', 'training')
os.makedirs(OUT, exist_ok=True)
ROOM_W, FLOOR = 960, 320

# value steps only (a blockout): sky 3 bands, far land, mid, play
SKY = [(46, 39, 66), (54, 46, 76), (62, 53, 86)]
FAR = (40, 36, 54)
FAR_LIT = (52, 47, 68)
RIVER = (58, 64, 92)
RIVER_HI = (78, 86, 116)
BANK = (34, 31, 44)
GROUND = (44, 40, 52)
GROUND_TOP = (60, 56, 66)
WOOD = (86, 78, 82)
WOOD_D = (62, 56, 62)
STONE = (96, 94, 104)
STONE_D = (70, 68, 80)
HAY = (112, 102, 82)
SACK = (124, 112, 96)
WALL = (74, 68, 84)


def far():
    w = 800  # parallax plate (StorySpace: plate 800 on a 960 room)
    im = Image.new('RGBA', (w, 360), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w, 100], fill=SKY[0])
    d.rectangle([0, 100, w, 190], fill=SKY[1])
    d.rectangle([0, 190, w, 360], fill=SKY[2])
    # the dead god: a recumbent body become land, head left (a cliff brow), chest a ridge, a hand a spur of rock
    ridge = [(0, 300), (60, 290), (130, 262), (170, 214), (205, 186), (240, 180), (262, 196), (290, 206), (330, 200), (380, 176),
             (450, 160), (520, 166), (590, 190), (640, 214), (690, 226), (740, 250), (800, 268), (800, 360), (0, 360)]
    d.polygon(ridge, fill=FAR)
    d.polygon([(205, 186), (240, 180), (262, 196), (240, 204), (214, 202)], fill=FAR_LIT)  # the brow catching the last light
    d.polygon([(450, 160), (520, 166), (560, 180), (480, 178)], fill=FAR_LIT)  # the chest ridge's lit edge
    d.polygon([(600, 260), (640, 236), (660, 238), (690, 262), (680, 300), (610, 300)], fill=(46, 42, 60))  # the hand: a rock spur
    return im


def mid():
    w = 880
    im = Image.new('RGBA', (w, 360), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 268, w, 280], fill=BANK)  # the far bank
    for x in range(0, w, 70):  # far-bank trees (blocks)
        d.rectangle([x + 20, 236, x + 34, 268], fill=BANK)
        d.ellipse([x + 8, 214, x + 48, 248], fill=BANK)
    d.rectangle([0, 280, w, 306], fill=RIVER)  # the river
    for x in range(10, w, 46):
        d.rectangle([x, 288 + (x // 46) % 3 * 5, x + 14, 289 + (x // 46) % 3 * 5], fill=RIVER_HI)
    d.rectangle([0, 306, w, 360], fill=BANK)  # the near bank under the yard
    return im


def play():
    im = Image.new('RGBA', (ROOM_W, 360), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, FLOOR, ROOM_W, 360], fill=GROUND)
    d.rectangle([0, FLOOR, ROOM_W, FLOOR + 2], fill=GROUND_TOP)
    # the town's last wall and its gate post (the way in)
    d.rectangle([0, 170, 44, FLOOR - 1], fill=WALL)
    d.polygon([(0, 150), (60, 170), (0, 170)], fill=WOOD_D)
    d.rectangle([58, 262, 64, FLOOR - 1], fill=WOOD)
    # the back fence along the yard (behind the action, no collider)
    for x in range(96, 900, 32):
        d.rectangle([x, 290, x + 3, FLOOR - 1], fill=WOOD_D)
    d.rectangle([96, 296, 899, 297], fill=WOOD_D)
    d.rectangle([96, 306, 899, 307], fill=WOOD_D)
    # jump lesson: the stone stile (solid 372..404, 22 px)
    d.rectangle([372, FLOOR - 22, 404, FLOOR - 1], fill=STONE)
    d.rectangle([372, FLOOR - 22, 404, FLOOR - 20], fill=STONE_D)
    # the hay step (one-way 470..550, top 288)
    d.rectangle([470, 288, 550, FLOOR - 1], fill=HAY)
    d.rectangle([470, 288, 550, 289], fill=(136, 124, 98))
    # combo lesson: the practice post at 640 (56 px, a crossbar)
    d.rectangle([637, FLOOR - 56, 643, FLOOR - 1], fill=WOOD)
    d.rectangle([626, FLOOR - 44, 654, FLOOR - 40], fill=WOOD)
    d.rectangle([632, FLOOR - 62, 648, FLOOR - 50], fill=SACK)  # the straw head
    # air-kick lesson: the beam (posts 730/800, beam y 220) and the hanging sack (centre 765, bottom 274)
    d.rectangle([728, 220, 733, FLOOR - 1], fill=WOOD)
    d.rectangle([798, 220, 803, FLOOR - 1], fill=WOOD)
    d.rectangle([724, 216, 807, 221], fill=WOOD)
    d.rectangle([764, 222, 765, 249], fill=WOOD_D)  # the rope
    d.rectangle([757, 250, 772, 274], fill=SACK)
    # the river path's end: a mooring post and the bank going down (right wall at 960)
    d.rectangle([920, 280, 926, FLOOR - 1], fill=WOOD)
    return im


for name, fn in (('far', far), ('mid', mid), ('play', play)):
    fn().save(os.path.join(OUT, name + '.png'))
print('training blockout written:', OUT)
