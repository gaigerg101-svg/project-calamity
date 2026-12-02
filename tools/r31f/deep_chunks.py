"""Run 31 F: writes the Deep Forest's d3 (the root shaft), d4 (the crow rookery) and d5 (the quiet grove) chunk scenes: colliders measured
on their drawn pictures (ITER_F), the canopy branches tiled from the climbing tree's own limb (art/arenas/forest/deep/branch.png) so each
branch collider is under a drawn branch."""
BR_W, BR_TOP = 102, 2  # the branch sprite's width and its moss top row
LAYER = 29.0
ALOOK = ['[node name="ALook" parent="." instance=ExtResource("99_alook")]', '']  # A's look node (A owns rooms/forest/look/)  # the canopy walk line (world y)


def head(name, n_ext, exts):
    lines = [f'[gd_scene load_steps={n_ext + 3} format=3]', '']
    for i, (kind, path) in enumerate(exts):
        lines.append(f'[ext_resource type="{kind}" path="{path}" id="{i + 1}"]')
    lines.append(f'[ext_resource type="PackedScene" path="res://rooms/forest/look/{name.lower()}_look.tscn" id="99_alook"]')
    lines += ['', '[sub_resource type="CanvasItemMaterial" id="CanvasItemMaterial_add"]', 'blend_mode = 1', '']
    return lines


def sprite(name, tex_id, x, y, z=-8, flip=False, add=False, mod=None):
    out = [f'[node name="{name}" type="Sprite2D" parent="."]', f'z_index = {z}']
    if mod:
        out.append(f'self_modulate = Color({mod})')
    if add:
        out.append('material = SubResource("CanvasItemMaterial_add")')
    out += [f'texture = ExtResource("{tex_id}")', 'centered = false']
    if flip:
        out.append('flip_h = true')
    out += [f'position = Vector2({x}, {y})', 'texture_filter = 1', '']
    return out


def rects(rs):
    return 'Array[Rect2]([' + ', '.join(f'Rect2({a}, {b}, {c}, {d})' for a, b, c, d in rs) + '])'


def branches(segs, prefix, tex_id):
    out, k = [], 0
    for x0, x1 in segs:
        x = x0 - 4
        while x < x1 - 8:
            out += sprite(f'{prefix}{k}', tex_id, x, LAYER - BR_TOP, -8, flip=(k % 2 == 1))
            x += BR_W - 8
            k += 1
    return out


# ---- d3: the root shaft (picture at x 200, y -7; its ground on the floor)
ext = [('Script', 'res://game/world/forest/forest_chunk.gd'), ('Texture2D', 'res://art/arenas/forest/d3_play.png'),
       ('Texture2D', 'res://art/arenas/forest/deep/root_shaft.png'), ('Texture2D', 'res://art/arenas/forest/deep/branch.png'),
       ('Script', 'res://game/world/forest/trickle.gd')]
L = head('D3', len(ext), ext)
plats = [(240, 261, 64, 8), (200, 208, 28, 8), (340, 184, 44, 8), (236, 150, 64, 8), (340, 124, 44, 8), (200, 113, 34, 8),
         (252, 82, 108, 8), (220, 29, 220, 8), (440, 29, 200, 8)]
L += ['[node name="D3" type="Node2D"]', 'script = ExtResource("1")', 'width = 640.0', 'greybox = false', 'top = -40.0',
      f'platforms = {rects(plats)}', f'walls = {rects([(384, 37, 56, 283)])}',]
L += sprite('Play', 2, 0, -360, -10)
L += sprite('Shaft', 3, 200, -7, -8)
L += branches([(440, 640)], 'Branch', 4)
L += ['[node name="Trickle" type="Node2D" parent="."]', 'script = ExtResource("5")', 'position = Vector2(318, 0)', 'y_top = 30.0',
      'y_bottom = 320.0', '']
open('rooms/forest/chunks/d3.tscn', 'w').write('\n'.join(L + ALOOK))

# ---- d4: the crow rookery (the canopy walk at y 29 over a drop; the floor only at its far end, where he comes down)
ext = [('Script', 'res://game/world/forest/forest_chunk.gd'), ('Texture2D', 'res://art/arenas/forest/d4_play.png'),
       ('Texture2D', 'res://art/arenas/forest/deep/branch.png'), ('Texture2D', 'res://art/arenas/forest/deep/nest.png'),
       ('Script', 'res://game/world/forest/water_band.gd'), ('Script', 'res://game/world/forest/gap_cap.gd'),
       ('Texture2D', 'res://art/arenas/forest/deep/canopy_trunk.png')]
L = head('D4', len(ext), ext)
segs = [(0, 300), (420, 700), (760, 900)]
L += ['[node name="D4" type="Node2D"]', 'script = ExtResource("1")', 'width = 960.0', 'greybox = false', 'top = -40.0',
      'gaps = Array[Vector2]([Vector2(0, 880)])', f'platforms = {rects([(a, int(LAYER), b - a, 8) for a, b in segs])}',]
L += sprite('Play', 2, 0, -360, -10)
for k, tx in enumerate([110, 520, 800]):  # the trees whose limbs the walk is on: trunks under each run, dissolving into the dark below
    L += sprite(f'Trunk{k}', 7, tx, int(LAYER) + 2, -9, flip=(k % 2 == 1))
L += branches(segs, 'Branch', 3)
L += sprite('Nest0', 4, 120, int(LAYER) - 38, -7)
L += sprite('Nest1', 4, 600, int(LAYER) - 38, -7, flip=True)
L += ['[node name="River" type="Node2D" parent="."]', 'script = ExtResource("5")', 'x_from = 0.0', 'x_to = 880.0', 'surface_y = 323.0',
      'depth = 48.0', '',
      '[node name="DashCap" type="Node2D" parent="."]', 'script = ExtResource("6")', 'position = Vector2(300, 29)', '']  # the drop under the canopy walk is the river (a fall = the bank), never drawn ground
open('rooms/forest/chunks/d4.tscn', 'w').write('\n'.join(L + ALOOK))

# ---- d5: the quiet grove (no enemies: the breather; the river fords in under the Greatwood's roots; the exit)
ext = [('Script', 'res://game/world/forest/forest_chunk.gd'), ('Texture2D', 'res://art/arenas/forest/d5_play.png'),
       ('Texture2D', 'res://art/arenas/forest/deep/river_arch.png'), ('Texture2D', 'res://art/arenas/forest/s0_shaft0.png'),
       ('Script', 'res://game/world/forest/water_band.gd')]
L = head('D5', len(ext), ext)
L += ['[node name="D5" type="Node2D"]', 'script = ExtResource("1")', 'width = 640.0', 'greybox = false', 'top = -40.0', '']
L += sprite('Play', 2, 0, -360, -10)
# (the reused s0 moon shaft cut: a flat slanted panel, the lead's note; A's LightShaft can go in d5_look)
L += ['[node name="Ford" type="Node2D" parent="."]', 'script = ExtResource("5")', 'x_from = 300.0', 'x_to = 640.0', 'surface_y = 319.0',
      'depth = 12.0', 'far_bank = false', 'guard_respawn = false', '']
L += sprite('RiverArch', 3, 384, 166, -8)
L += ['[node name="LoreSpot_warning" type="Marker2D" parent="."]', 'position = Vector2(428, 320)', '',
      '[node name="RiverIntoRoots" type="Marker2D" parent="."]', 'position = Vector2(560, 320)', '']
open('rooms/forest/chunks/d5.tscn', 'w').write('\n'.join(L + ALOOK))
print('ok')
