import re
R = 'C:/Users/gaige/calamity-demo-3-r14a/'
T = chr(9)


def patch(path, pairs):
    s = open(R + path, encoding='utf-8').read()
    for a, b in pairs:
        assert a in s, (path, a[:70])
        s = s.replace(a, b)
    open(R + path, 'w', encoding='utf-8').write(s)


# ---- the room
patch('rooms/finale/finale.gd', [
    ('''			var in_shell: bool = x >= 7 and x <= 33 and y >= 2
			var inside: bool = x >= 9 and x <= 31 and y >= 4 and y <= 18''', '''			var in_shell: bool = x >= 0 and x <= 40 and y >= 2  # Run 14 S2 (GG: "the room is WAY too small"): 592 px of play space, was 368
			var inside: bool = x >= 2 and x <= 38 and y >= 4 and y <= 18'''),
    ('''			if y >= 19 and x > 33:''', '''			if y >= 19 and x > 40:'''),
    ('''	wall.position = Vector2(144, 64)''', '''	wall.position = Vector2(32, 64)'''),
    ('''	dressing.position = Vector2(144, 64)''', '''	dressing.position = Vector2(32, 64)'''),
    ('''	var ground: Sprite2D = dressing._sprite("walk_ground", Vector2(544, 304))''', '''	var ground: Sprite2D = dressing._sprite("walk_ground", Vector2(656, 304))'''),
    ('''		for x: int in range(32, 34):''', '''		for x: int in range(39, 41):'''),
    ('''	desire.position = Vector2(440.0, FLOOR_Y)
	desire.bounds = Vector2(176.0, 480.0)''', '''	desire.position = Vector2(500.0, FLOOR_Y)
	desire.bounds = Vector2(72.0, 584.0)'''),
    ('''	hero.position = Vector2(216.0, FLOOR_Y)''', '''	hero.position = Vector2(120.0, FLOOR_Y)'''),
    ('''_rock(Rect2(536.0, 420.0, 240.0, 360.0))''', '''_rock(Rect2(648.0, 420.0, 240.0, 360.0))'''),
])
print('ok')
