# Run 31 lane A: the yard course's layout (agreed with lane S 17 Nov 23:15) as ONE table, written out as
# rooms/story/spaces/training31.tscn (markers, solids, pits) and a grey blockout art/arenas/training31/play.png.
# Usage: python tools/r31/a_yard_layout.py [--no-art]
import os, sys
from PIL import Image, ImageDraw

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ROOM_W, FLOOR = 1600, 320
# solids: name -> (x0, top, x1)  (each stands on the floor y 320)
SOLIDS = {
    'Crates': (300, 296, 348),      # (a) the low step, 24 px
    'HayWall': (620, 256, 716),     # (c) the high ledge, 64 px: a held jump only
    'Landing': (812, 288, 908),     # (d) the plank landing past the dummy's pit, 32 px
    'Cart': (1120, 284, 1180),      # (f) the cart the air kick starts from, 40 px
}
GAPS = [(430, 498), (716, 812)]     # (b) the ditch, (d) the dummy's pit
MARKERS = {
    'FloorY': (800, 320), 'Door': (60, 320), 'HeroSpot': (84, 320), 'SerenSpot': (200, 320),
    'StepA': (324, 296), 'StepB': (430, 320), 'StepC': (668, 256), 'StepD': (860, 288),
    'PostSpot': (980, 320), 'StepF': (1150, 284), 'SackSpot': (1250, 236), 'SparSpot': (1420, 320),
    'RiverSpot': (1560, 320), 'RetryB': (400, 320), 'RetryD': (690, 256),
    'StileSpot': (324, 296), 'StepSpot': (668, 256),  # Run 30 names (aliases of StepA / StepC) until S retires them
    'LoreSpot_yard1': (250, 320), 'LoreSpot_yard2': (1012, 320),
    'CamLeft': (320, 180), 'CamRight': (1280, 180),
}
DUMMY_PIVOT = (764, 200)
DUMMY_ROPE = 70


def tscn() -> str:
    subs, nodes = [], []
    for i, (n, (x0, top, x1)) in enumerate(SOLIDS.items()):
        subs.append(f'[sub_resource type="RectangleShape2D" id="R_{n}"]\nsize = Vector2({x1 - x0}, {FLOOR - top})\n')
        nodes.append(f'[node name="{n}" type="CollisionShape2D" parent="Solids"]\nposition = Vector2({(x0 + x1) / 2}, {(top + FLOOR) / 2})\nshape = SubResource("R_{n}")\n')
    gaps = ', '.join(f'Vector2({a}, {b})' for a, b in GAPS)
    out = ['[gd_scene load_steps=%d format=3]\n' % (5 + len(subs)),
           '[ext_resource type="Script" path="res://rooms/story/spaces/story_space.gd" id="1_space"]',
           '[ext_resource type="Script" path="res://game/fx/ground_fog.gd" id="2_fog"]',
           '[ext_resource type="Script" path="res://game/fx/cloud_shadows.gd" id="9_cloud"]',
           '[ext_resource type="Texture2D" path="res://art/arenas/training31/dummy.png" id="3_dummy"]\n']
    out += subs
    out.append(f'[node name="Training31" type="Node2D"]\nscript = ExtResource("1_space")\nspace_id = "training31"\nroom_w = {ROOM_W}\nfloor_gaps = Array[Vector2]([{gaps}])\n')
    for n, (x, y) in MARKERS.items():
        out.append(f'[node name="{n}" type="Marker2D" parent="."]\nposition = Vector2({x}, {y})\n')
    out.append(f'[node name="DummyPivot" type="Marker2D" parent="."]\nposition = Vector2({DUMMY_PIVOT[0]}, {DUMMY_PIVOT[1]})\n')
    out.append(f'[node name="Dummy" type="Sprite2D" parent="DummyPivot"]\ntexture_filter = 1\ntexture = ExtResource("3_dummy")\ncentered = false\noffset = Vector2(-20, 0)\nposition = Vector2(0, 50)\n')
    out.append('[node name="Solids" type="StaticBody2D" parent="."]\ncollision_layer = 1\ncollision_mask = 0\n')
    out += nodes
    out.append(f'[node name="GroundFog" type="Node2D" parent="."]\nscript = ExtResource("2_fog")\nx_from = -40.0\nx_to = {ROOM_W + 40}.0\n')
    out.append(f'[node name="CloudShadows" type="Node2D" parent="."]\nscript = ExtResource("9_cloud")\nx_to = {ROOM_W + 40}.0\ny_from = 304.0\n')
    return '\n'.join(out)


def blockout() -> None:
    im = Image.new('RGBA', (ROOM_W, 360), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, FLOOR - 12, ROOM_W, FLOOR - 1], fill=(40, 53, 71, 255))   # the river band behind the fence
    d.rectangle([0, FLOOR - 30, ROOM_W, FLOOR - 27], fill=(43, 36, 56, 255))  # the fence rail
    d.rectangle([0, FLOOR, ROOM_W, 359], fill=(31, 26, 43, 255))
    for a, b in GAPS:
        d.rectangle([a, FLOOR, b - 1, 359], fill=(12, 10, 18, 255))
    for n, (x0, top, x1) in SOLIDS.items():
        d.rectangle([x0, top, x1 - 1, FLOOR - 1], fill=(90, 82, 102, 255))
    px, py = DUMMY_PIVOT
    d.rectangle([700, py - 4, 828, py], fill=(70, 60, 50, 255))  # the beam over the pit
    d.rectangle([968, 262, 992, FLOOR - 1], fill=(106, 95, 69, 255))  # the post
    d.rectangle([1236, 180, 1240, 220], fill=(70, 60, 50, 255))  # the sack's rope
    d.rectangle([1240, 220, 1262, 252], fill=(130, 110, 80, 255))
    os.makedirs(os.path.join(W, 'art', 'arenas', 'training31'), exist_ok=True)
    im.save(os.path.join(W, 'art', 'arenas', 'training31', 'play.png'))
    dummy = Image.new('RGBA', (16, 28), (0, 0, 0, 0))
    ImageDraw.Draw(dummy).rectangle([2, 0, 13, 27], fill=(150, 125, 80, 255))
    dummy.save(os.path.join(W, 'art', 'arenas', 'training31', 'dummy.png'))


if __name__ == '__main__':
    open(os.path.join(W, 'rooms', 'story', 'spaces', 'training31.tscn'), 'w', newline='\n').write(tscn())
    if '--no-art' not in sys.argv:
        blockout()
    print('ok')
