# Run 31 lane A: the home's blockout (one cottage, one roofline, a door at both ends), drawn in flat value shapes at the hero's scale.
# World coords (room 720 x 384, floor y 320); the PixelLab canvas is 688 x 384 = world x 16..704. Writes
# proofs/r31/a/home/blockout_world.png (720) and blockout_gen.png (688, the reference for create_image_pro).
# Usage: python tools/r31/a_home_blockout.py
from PIL import Image, ImageDraw
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(W, 'proofs', 'r31', 'a', 'home')
os.makedirs(OUT, exist_ok=True)

SKY = '#31244f'
SKY2 = '#3d2d5c'
THATCH = '#6a4e3a'
THATCH_D = '#3e2a26'
ATTIC = '#211224'
BEAM = '#2a1820'
PLASTER = '#806f7c'
PLASTER_D = '#5f5160'
TIMBER = '#3b2427'
DOOR = '#4f3229'
WINDOW = '#5a78b0'
STONE = '#4a4e5c'
FIRE = '#e08a3c'
FLOOR = '#543738'
FOUND = '#1b1b26'
WOOD = '#6e4a36'
CLOTH = '#7a6a80'

im = Image.new('RGB', (720, 384), SKY)
d = ImageDraw.Draw(im)
for y in range(0, 200, 2):  # a dusk gradient
    if y > 110:
        d.line([(0, y), (720, y)], fill=SKY2)
# the roof: ONE long thatch, one ridge, a gable at each end, eaves over both doors
d.polygon([(2, 160), (110, 52), (610, 52), (718, 160)], fill=THATCH)
d.line([(110, 52), (610, 52)], fill=THATCH_D, width=4)
d.polygon([(2, 160), (718, 160), (718, 172), (2, 172)], fill=THATCH_D)  # the eave's shadow line
# the chimney over the hearth (one stack, through the thatch)
d.rectangle([562, 22, 592, 64], fill=STONE)
# the attic loft (open cutaway under the thatch): dark, with sacks and barrels
d.polygon([(40, 172), (680, 172), (680, 200), (40, 200)], fill=ATTIC)
d.polygon([(130, 88), (590, 88), (660, 172), (60, 172)], fill=ATTIC)
for x in (90, 150, 210, 450, 500, 610):
    d.ellipse([x, 178, x + 26, 200], fill=WOOD)
d.rectangle([20, 200, 700, 210], fill=BEAM)  # the loft floor beam
# the walls: one continuous room, plaster panels between timber posts (no partition wall)
d.rectangle([20, 210, 700, 320], fill=PLASTER)
for x in (20, 96, 180, 300, 404, 520, 620, 692):
    d.rectangle([x, 210, x + 8, 320], fill=TIMBER)
d.line([(104, 318), (178, 214)], fill=TIMBER, width=5)  # braces
d.line([(412, 214), (518, 318)], fill=TIMBER, width=5)
# the yard door (left end, the back door) and the street door (right end, the front door), each 32 x 66, on the floor
d.rectangle([26, 252, 60, 320], fill=DOOR)
d.rectangle([26, 252, 60, 256], fill=TIMBER)
d.rectangle([636, 252, 670, 320], fill=DOOR)
d.rectangle([636, 252, 670, 256], fill=TIMBER)
# the window over the cot: the dead god's ridge under the moon outside
d.rectangle([226, 232, 270, 274], fill=TIMBER)
d.rectangle([230, 236, 266, 270], fill=WINDOW)
# the cot under the window
d.rectangle([196, 302, 296, 320], fill=CLOTH)
d.rectangle([196, 314, 296, 320], fill=WOOD)
# the sword on the wall
d.line([(138, 288), (162, 262)], fill='#b8b8c8', width=2)
# the chest (24 tall, hop-able)
d.rectangle([316, 296, 348, 320], fill=WOOD)
d.rectangle([316, 296, 348, 300], fill=TIMBER)
# the portrait
d.rectangle([472, 250, 488, 269], fill=TIMBER)
d.rectangle([474, 252, 486, 267], fill='#a07060')
# the table with the lamp, the stool
d.rectangle([486, 300, 512, 320], fill=WOOD)
d.rectangle([496, 290, 502, 300], fill=FIRE)
d.rectangle([520, 306, 536, 320], fill=WOOD)
# the hearth: a stone chimney breast to the loft, the fire at the floor
d.rectangle([546, 210, 600, 320], fill=STONE)
d.rectangle([556, 290, 590, 320], fill=ATTIC)
d.rectangle([562, 300, 584, 320], fill=FIRE)
# floor planks and the foundation
d.rectangle([0, 320, 720, 330], fill=FLOOR)
d.rectangle([0, 330, 720, 384], fill=FOUND)
d.rectangle([0, 210, 20, 320], fill=SKY2)
d.rectangle([700, 210, 720, 320], fill=SKY2)
im.save(os.path.join(OUT, 'blockout_world.png'))
im.crop((16, 0, 704, 384)).save(os.path.join(OUT, 'blockout_gen.png'))
print('ok')
