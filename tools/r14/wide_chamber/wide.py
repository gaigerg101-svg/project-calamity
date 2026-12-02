import re
R = 'C:/Users/gaige/calamity-demo-3-r14a/'
T = chr(9)


def patch(path, pairs):
    s = open(R + path, encoding='utf-8').read()
    for a, b in pairs:
        assert a in s, (path, a[:70])
        s = s.replace(a, b)
    open(R + path, 'w', encoding='utf-8').write(s)


# ---- art: wall 592 wide, window in the middle, a second window, columns, organ left, statue right of centre
patch('tools/r14/make_finale_art.py', [
    ('''def chamber_wall() -> None:
    w, h = 368, 240''', '''def chamber_wall() -> None:
    w, h = 592, 240  # Run 14 S2 (GG: "the room is WAY too small"): the hall is 592 px wide now'''),
    ('''    wx, wy = 184 - 36, 8
    d.rectangle([wx - 6, wy + 30, wx + 77, wy + 164], fill=GATE[0])
    d.pieslice([wx - 6, wy - 6, wx + 77, wy + 84], 180, 360, fill=GATE[0])
    im.alpha_composite(win, (wx, wy))''', '''    for wc in (296, 126, 466):  # the great window in the middle, one more each side
        wx, wy = wc - 36, 8
        d.rectangle([wx - 6, wy + 30, wx + 77, wy + 164], fill=GATE[0])
        d.pieslice([wx - 6, wy - 6, wx + 77, wy + 84], 180, 360, fill=GATE[0])
        im.alpha_composite(win, (wx, wy))'''),
    ('''    for cx in (120, 248):
        im.alpha_composite(col, (cx - 20, 0))''', '''    for cx in (40, 210, 382, 552):
        im.alpha_composite(col, (cx - 20, 0))'''),
    ('''    im.alpha_composite(Image.fromarray(oa, "RGBA"), (2, 96))''', '''    im.alpha_composite(Image.fromarray(oa, "RGBA"), (64, 96))'''),
    ('''    im.alpha_composite(statue.transpose(Image.FLIP_LEFT_RIGHT), (272, 128))
    d.polygon([(250, 240), (258, 232), (272, 236), (278, 240)], fill=GATE[2])  # its fallen wing, on the floor
    d.line([(258, 232), (272, 236)], fill=GATE[3])''', '''    im.alpha_composite(statue.transpose(Image.FLIP_LEFT_RIGHT), (404, 128))
    d.polygon([(382, 240), (390, 232), (404, 236), (410, 240)], fill=GATE[2])  # its fallen wing, on the floor
    d.line([(390, 232), (404, 236)], fill=GATE[3])'''),
    ('''def chamber_floor() -> None:
    w, h = 368, 32''', '''def chamber_floor() -> None:
    w, h = 592, 32'''),
    ('''        x0, x1, y0, y1 = 144 + ox, 512 + ox, 64 + oy, 304 + oy''', '''        x0, x1, y0, y1 = 32 + ox, 624 + ox, 64 + oy, 304 + oy'''),
    ('''        for ax0, ax1 in ((0, x0 - 33), (x1 + 33, W - 1)):''', '''        for ax0, ax1 in ():  # the wide hall fills the screen: no side aisles'''),
    ('''        for fx0, fx1 in ((0, 30), (W - 31, W - 1)):
            d.rectangle([fx0, 0, fx1, H], fill=INK)''', '''        for fx0, fx1 in ((0, 7), (W - 8, W - 1)):
            d.rectangle([fx0, 0, fx1, H], fill=INK)'''),
    ('''        d.rectangle([20, y1 - 6, 46, H], fill=INK)
        d.rectangle([W - 47, y1 - 6, W - 21, H], fill=INK)
        d.rectangle([24, 96, 42, 104], fill=INK)
        d.rectangle([W - 43, 96, W - 25, 104], fill=INK)''', ''''''),
    ('''            d.line([(31 + i, 0), (31 + i, hh)], fill=INK)
            d.line([(W - 32 - i, 0), (W - 32 - i, hh)], fill=INK)''', '''            d.line([(8 + i, 0), (8 + i, min(hh, y0 - 32))], fill=INK)
            d.line([(W - 9 - i, 0), (W - 9 - i, min(hh, y0 - 32))], fill=INK)'''),
])

# ---- dressing: everything on the right wall moves 224 px right
p = R + 'rooms/finale/chamber_dressing.gd'
s = open(p, encoding='utf-8').read()
D = 224
s = s.replace('const AREA: Vector2i = Vector2i(368, 240)', 'const AREA: Vector2i = Vector2i(592, 240)  # Run 14 S2: the wide hall')
s = s.replace('const WINDOW_X: int = 184', 'const WINDOW_X: int = 296')
s = s.replace('const BANNERS: Array[Vector2i] = [Vector2i(30, 14), Vector2i(318, 14)]', 'const BANNERS: Array[Vector2i] = [Vector2i(6, 14), Vector2i(236, 14), Vector2i(316, 14), Vector2i(546, 14)]')
i = s.index('const CRACKS: Array[Array] = [')
j = s.index(']\n\nvar cracks', i)
blk = re.sub(r'Vector2i\((\d+), (\d+)\)', lambda m: 'Vector2i(%d, %s)' % (int(m.group(1)) + D, m.group(2)), s[i:j])
s = s[:i] + blk + s[j:]
s = re.sub(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)', lambda m: 'Rect2i(%d, %s, %s, %s)' % (int(m.group(1)) + D, m.group(2), m.group(3), m.group(4)), s)
for a, b in (('rng.randf_range(336.0, 392.0)', 'rng.randf_range(560.0, 616.0)'), ('Vector2(322, 140)', 'Vector2(546, 140)'), ('Vector2(248, 221)', 'Vector2(472, 221)'),
             ('var rx: int = 262 +', 'var rx: int = 486 +'), ('var x0: int = 326 - int(reach', 'var x0: int = 550 - int(reach'), ('range(maxi(x0 + 2, 1), 326, 4)', 'range(maxi(x0 + 2, 1), 550, 4)'),
             ('var fx0: int = maxi(326 - int(reach), 1)', 'var fx0: int = maxi(550 - int(reach), 1)'), ('var reach: float = 300.0 * beam_k', 'var reach: float = 420.0 * beam_k'),
             ('floor_sprite = _sprite("chamber_floor", Vector2(144, 304))', 'floor_sprite = _sprite("chamber_floor", Vector2(32, 304))'),
             ('_lean = clampi(int(round(shaft_x)) - WINDOW_X, -170, 170)', '_lean = clampi(int(round(shaft_x)) - WINDOW_X, -280, 280)')):
    assert a in s, a
    s = s.replace(a, b)
open(p, 'w', encoding='utf-8').write(s)

# ---- the room
patch('rooms/finale/finale.gd', [
    ('''			var in_shell: bool = x >= 7 and x <= 33 and y >= 2
			var inside: bool = x >= 9 and x <= 31 and y >= 4 and y <= 18''', '''			var in_shell: bool = x >= 0 and x <= 40 and y >= 2  # Run 14 S2 (GG: "the room is WAY too small"): 592 px of play space, was 368
			var inside: bool = x >= 2 and x <= 38 and y >= 4 and y <= 18'''),
    ('''			if y >= 19 and x > 33:''', '''			if y >= 19 and x > 40:'''),
    ('''	wall.position = Vector2(144, 64)''', '''	wall.position = Vector2(32, 64)'''),
    ('''	dressing.position = Vector2(144, 64)''', '''	dressing.position = Vector2(32, 64)'''),
    ('''	var ground: Sprite2D = dressing._sprite("walk_ground", Vector2(544, 304))''', '''	var ground: Sprite2D = dressing._sprite("walk_ground", Vector2(656, 304))'''),
    ('''			for x: int in range(32, 34):''', '''			for x: int in range(39, 41):'''),
    ('''	desire.position = Vector2(440.0, FLOOR_Y)
	desire.bounds = Vector2(176.0, 480.0)''', '''	desire.position = Vector2(500.0, FLOOR_Y)
	desire.bounds = Vector2(72.0, 584.0)'''),
    ('''	hero.position = Vector2(216.0, FLOOR_Y)''', '''	hero.position = Vector2(120.0, FLOOR_Y)'''),
    ('''_rock(Rect2(536.0, 420.0, 240.0, 360.0))''', '''_rock(Rect2(648.0, 420.0, 240.0, 360.0))'''),
])
print('ok')
