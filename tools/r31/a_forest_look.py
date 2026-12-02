# Run 31 lane A (the Forest's look, taken from F by agreement 02:25): writes the per-room look scenes F instances as "ALook" in each Deep
# Forest room (rooms/forest/look/d0_look.tscn .. d5_look.tscn: A owns their content; coords chunk-local, x 0..width, floor y 320, top -40).
# ForestRoom already lays GroundFog + falling leaves across the whole Deep; these are per-room additions, each with a painted source:
#   d0 Glowcap Hollow: water dripping from the roots overhead (no shafts: the hollow stays dark, light only round the caps);
#   d1 Flooded Stretch: two cool shafts through canopy gaps onto the water;
#   d2 Amber Clearing: dim amber motes rising off the bleeding root (x 250-390), never gold;
#   d3 Root Shaft: one narrow shaft falling the whole height of the shaft from its mouth;
#   d4 Crow Rookery: three canopy shafts between the walk's trunks, crows circling above the canopy;
#   d5 Quiet Grove: the moon's shaft at x 120, pale and cold, a few motes in it.
# Usage: python tools/r31/a_forest_look.py
import os

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(W, 'rooms', 'forest', 'look')
SHAFT = 'res://game/fx/light_shaft.gd'
MOVER = 'res://game/story/shot_mover.gd'
COOL = 'Color(0.667, 0.702, 0.58, 1)'   # hollow #aab394 (canopy light)
MOON = 'Color(0.71, 0.75, 0.86, 1)'     # a pale moon blue
LOOKS = {
    'd0': [('mover', 'Drips', dict(kind='"drips"', count=5, area='Rect2(60, -40, 520, 300)', color='Color(0.35, 0.47, 0.5, 1)', color2='Color(0.25, 0.35, 0.4, 1)', speed=0.5, seed_n=11))],
    'd1': [('shaft', 'Shaft1', dict(pos=(300, -40), dir='Vector2(0.22, 1)', half_w=5.0, spread=0.22, length_px=360.0, ray_color=COOL, alphas='Vector3(0.05, 0.08, 0.12)', seed_n=3.0)),
           ('shaft', 'Shaft2', dict(pos=(650, -40), dir='Vector2(0.22, 1)', half_w=4.0, spread=0.2, length_px=360.0, ray_color=COOL, alphas='Vector3(0.05, 0.08, 0.12)', seed_n=7.0))],
    'd2': [('mover', 'AmberMotes', dict(kind='"embers"', count=7, area='Rect2(250, 300, 140, 1)', color='Color(0.761, 0.416, 0.165, 1)', color2='Color(0.541, 0.267, 0.063, 1)', speed=0.3, seed_n=23))],
    'd3': [('shaft', 'MouthShaft', dict(pos=(342, -40), dir='Vector2(0.06, 1)', half_w=5.0, spread=0.1, length_px=360.0, ray_color=COOL, alphas='Vector3(0.05, 0.08, 0.12)', seed_n=9.0))],
    'd4': [('shaft', 'Shaft1', dict(pos=(160, -40), dir='Vector2(0.25, 1)', half_w=4.0, spread=0.2, length_px=360.0, ray_color=COOL, alphas='Vector3(0.05, 0.08, 0.12)', seed_n=2.0)),
           ('shaft', 'Shaft2', dict(pos=(520, -40), dir='Vector2(0.25, 1)', half_w=5.0, spread=0.2, length_px=360.0, ray_color=COOL, alphas='Vector3(0.05, 0.08, 0.12)', seed_n=4.0)),
           ('shaft', 'Shaft3', dict(pos=(820, -40), dir='Vector2(0.25, 1)', half_w=4.0, spread=0.2, length_px=360.0, ray_color=COOL, alphas='Vector3(0.05, 0.08, 0.12)', seed_n=6.0)),
           ('mover', 'Crows', dict(kind='"birds"', count=4, area='Rect2(40, -30, 880, 40)', color='Color(0.1, 0.08, 0.12, 1)', color2='Color(0.16, 0.13, 0.2, 1)', speed=0.35, seed_n=31))],
    'd5': [('shaft', 'MoonShaft', dict(pos=(120, -40), dir='Vector2(0.15, 1)', half_w=5.0, spread=0.14, length_px=360.0, ray_color=MOON, alphas='Vector3(0.05, 0.08, 0.12)', seed_n=12.0)),
           ('mover', 'Motes', dict(kind='"drips"', count=4, area='Rect2(110, 60, 60, 240)', color='Color(0.6, 0.64, 0.74, 1)', color2='Color(0.5, 0.54, 0.64, 1)', speed=0.08, seed_n=17))],
}


def scene(room, items):
    lines = ['[gd_scene load_steps=3 format=3]', '',
             '[ext_resource type="Script" path="%s" id="1_shaft"]' % SHAFT,
             '[ext_resource type="Script" path="%s" id="2_mover"]' % MOVER, '',
             '[node name="ALook" type="Node2D"]', '']
    for kind, name, p in items:
        lines.append('[node name="%s" type="Node2D" parent="."]' % name)
        if kind == 'shaft':
            x, y = p['pos']
            lines.append('position = Vector2(%d, %d)' % (x, y))
            lines.append('script = ExtResource("1_shaft")')
            for k in ('dir', 'half_w', 'spread', 'length_px', 'ray_color', 'alphas', 'seed_n'):
                lines.append('%s = %s' % (k, p[k]))
        else:
            lines.append('script = ExtResource("2_mover")')
            for k in ('kind', 'count', 'area', 'color', 'color2', 'speed', 'seed_n'):
                lines.append('%s = %s' % (k, p[k]))
        lines.append('')
    return '\n'.join(lines)


os.makedirs(OUT, exist_ok=True)
for room, items in LOOKS.items():
    open(os.path.join(OUT, '%s_look.tscn' % room), 'w', newline='\n').write(scene(room, items))
print('looks written:', ', '.join(LOOKS))
