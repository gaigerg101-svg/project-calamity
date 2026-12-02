# Run 28 O: the opening's shots 2-7 (docs/goal28/OPENING.md) as story stills: art/stills/<id>/{back,front}.png (PixelLab create_image_pixen,
# text only: back 640x360, front 720x88 foreground silhouettes; docs/goal28/pixellab_log_o.md #18-#32) and rooms/story/spaces/still_<id>.tscn
# (Back fixed, Front at the camera's speed: an 80 px whole-pixel drift; ShotMover nodes for the ambient motion). Bright gold-hued pixels
# (hue 30-60, s >= .35, v >= .6) in a back are pulled down to dim amber (v .55): gold means parry only, Ichor glows dim.
# Usage: python tools/r28/o_shots.py
from PIL import Image
import colorsys, json, os
W = 'C:/Users/gaige/calamity-demo-3-r28o'
P = W + '/proofs/r28/o/shots/'
MOVERS = {  # kind, count, area (x, y, w, h), colour, colour2, speed
    'walk': [('birds', 5, (40, 40, 560, 120), '2e2742', '4a4166', 0.35)],
    'ichor': [('birds', 4, (60, 30, 520, 90), '1a1526', '2e2742', 0.3)],
    'forest': [('drips', 10, (60, 120, 520, 200), 'b5b4d0', '766c98', 0.5), ('leaves', 8, (0, 40, 640, 260), '3b221f', '6b4230', 0.25)],
    'academy': [('birds', 6, (120, 60, 420, 120), '1a1526', '2e2742', 0.3)],
    'town': [('smoke', 3, (0, 0, 640, 360), '766c98', '4a4166', 0.5), ('birds', 3, (300, 30, 300, 80), '1a1526', '2e2742', 0.3)],
}
FRONT_Y = {'town': 318}  # the town's fence sits lower: the home's lit window stays clear
SMOKE_AT = {'town': [(183, 242), (328, 260)]}


def dim_gold(im):
    px = im.load()
    n = 0
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if a and 30 / 360 <= h <= 60 / 360 and s >= 0.35 and v >= 0.6:
                # the lead (shots take 1): Ichor is the reference's red-amber glow, never yellow-gold; a lit window stays warm orange
                r2, g2, b2 = colorsys.hsv_to_rgb(12 / 360, min(0.85, s + 0.1), min(v, 0.78))
                px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), 255)
                n += 1
    return n


def tcol(h):
    return 'Color(%.4f, %.4f, %.4f, 1)' % tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def solid(im):
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)


TSCN = '''[gd_scene load_steps=5 format=3]

[ext_resource type="Texture2D" path="res://art/stills/{id}/back.png" id="1_back"]
[ext_resource type="Texture2D" path="res://art/stills/{id}/front.png" id="2_front"]
[ext_resource type="Script" path="res://game/story/shot_mover.gd" id="3_mover"]

[node name="Still_{id}" type="Node2D"]
metadata/still_id = "{id}"

[node name="Back" type="Parallax2D" parent="."]
scroll_scale = Vector2(0, 0)
z_index = -20

[node name="back" type="Sprite2D" parent="Back"]
texture_filter = 1
texture = ExtResource("1_back")
centered = false
{movers}
[node name="Front" type="Parallax2D" parent="."]
scroll_scale = Vector2(1, 1)
z_index = -10

[node name="front" type="Sprite2D" parent="Front"]
texture_filter = 1
texture = ExtResource("2_front")
centered = false
position = Vector2(0, {fy})

[node name="CamLeft" type="Marker2D" parent="."]
position = Vector2(320, 180)

[node name="CamRight" type="Marker2D" parent="."]
position = Vector2(400, 180)
'''
for sid, ms in MOVERS.items():
    out = W + '/art/stills/%s/' % sid
    os.makedirs(out, exist_ok=True)
    back = Image.open(P + '%s_back.png' % sid).convert('RGBA')
    n = dim_gold(back)
    if sid == 'academy':  # a cliff seam that ran dead straight for 38 px (the box detector, x 608 y 219-256): break it every few rows
        bp = back.load()
        for y in range(216, 260):
            if y % 5 in (1, 2):
                for x in range(604, 613):
                    bp[x, y] = bp[x + 1, y] if y % 2 else bp[x - 1, y]
    back.save(out + 'back.png')
    fr = Image.open(P + '%s_front.png' % sid).convert('RGBA')
    solid(fr)
    n += dim_gold(fr)  # a warm rim on a foreground silhouette is no parry gold either
    fr.save(out + 'front.png')
    nodes = ''
    k = 0
    for (kind, count, area, c1, c2, sp) in ms:
        spots = SMOKE_AT.get(sid, []) if kind == 'smoke' else [None]
        for s in spots:
            k += 1
            pos = 'position = Vector2(%d, %d)\n' % s if s else ''
            ar = (0, 0, 1, 1) if s else area
            nodes += ('\n[node name="Mover%d" type="Node2D" parent="Back"]\nscript = ExtResource("3_mover")\n%skind = "%s"\ncount = %d\n'
                      'area = Rect2(%d, %d, %d, %d)\ncolor = %s\ncolor2 = %s\nspeed = %s\nseed_n = %d\n') % (
                k, pos, kind, 1 if s else count, ar[0], ar[1], ar[2], ar[3], tcol(c1), tcol(c2), sp, 28 + k)
    open(W + '/rooms/story/spaces/still_%s.tscn' % sid, 'w', newline='\n').write(TSCN.format(id=sid, movers=nodes, fy=FRONT_Y.get(sid, 272)))
    json.dump({"room": sid, "made_by": "tools/r28/o_shots.py (Run 28 lane O; PixelLab create_image_pixen, text only)", "room_w": 720, "floor_y": 360,
               "plates": {}, "sky": True, "items": [], "dimmed_gold_px": n,
               "note": "an opening shot: no floor, no props on a walk line; the detectors read its sky band (box) and gold"},
              open(out + 'props.json', 'w', newline='\n'), indent=1)
    print(sid, 'gold dimmed', n)
