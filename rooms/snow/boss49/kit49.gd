class_name Kit49
extends RefCounted
## Run 49 lane A: the den's play layer, drawn in code (Run 29: paintings for the depth bands, code for the play layer). Kit46's baker with the PAINTED wall's own stone: the lead (13:35)
## "the kit brick on pillars and floors: tint toward the painted wall's darker, bigger brick, so the play layer does not look pasted". The painted wall's common stone colours (graded mid.png)
## are luma 15-39; Kit46's were 41-78, so the pieces glowed. Blocks here are 14-18 px tall, 26-46 wide (Kit46: 10-12 x 14-26), their colours are the picture's; the WALK LINE keeps Kit46's
## bright ice cap (a cold blue top row, never white) and every vertical face gets a 1 px rim light so a wall-jump face still reads against the wall. The gate is glacier ice, not brick.
## Everything else (ice faces, caps, icicles, planks, the beam) is Kit46's own static helper: one look for the Snow's play layer.

const MORTAR: Color = Color("060712")
const STONE_LO: Color = Color("0e1225")
const STONE: Color = Color("14192b")
const STONE_MID: Color = Color("1b2238")
const STONE_HI: Color = Color("27304a")
const RIM_LIT: Color = Color("33405e")  ## the 1 px light on a vertical face
const AMBER: Color = Color("3a2814")
const BLOCKS: Array[Color] = [STONE, STONE, STONE_MID, STONE_LO]


static func bake(kind: String, r: Rect2, seed_v: int) -> Dictionary:
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	var face: int = 0
	if kind == "ledge":
		face = maxi(0, Kit46.FACE_PX - h)
	elif kind == "plank":
		face = maxi(0, Kit46.PLANK_FACE_PX - h)
	var extra: int = Kit46.ICICLE_PX if kind in ["ceiling", "rib", "ledge", "plank"] else 0
	var img: Image = Image.create(w, h + face + extra, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	match kind:
		"wall_l", "wall_r", "ceiling", "rib":
			_stone(img, w, h, rng)
			if kind == "wall_l":
				Kit46._ice_face(img, w - 1, h, -1, rng)
			elif kind == "wall_r":
				Kit46._ice_face(img, 0, h, 1, rng)
			else:
				Kit46._ice_cap(img, w, rng)
				Kit46._underside(img, w, h)
				Kit46._icicles(img, w, h, rng)
				if kind == "rib":
					_rim(img, w, h)  # a pillar's two faces are what he wall-jumps on: lit at the edge
					_frost(img, w, h, rng)
		"slab":
			_stone(img, w, h, rng)
			Kit46._ice_sheet(img, w, rng)
			Kit46._underside(img, w, h)
		"ice":
			_ice_wall(img, w, h, rng)  # glacier ice: the sealed gate
		"ledge":
			_stone(img, w, h + face, rng)
			Kit46._ice_cap(img, w, rng)
			Kit46._underside(img, w, h + face)
			_corbels(img, w, h + face)  # a shelf stands on the wall behind it: a stone bracket under each end
			Kit46._icicles(img, w, h + face, rng)
		"plank":
			Kit46._planks(img, w, h, rng)
			Kit46._beam(img, w, h, face)
			Kit46._icicles(img, w, h + face, rng)
			_cool_wood(img)
	return {"texture": ImageTexture.create_from_image(img), "pos": r.position}


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


## The two vertical edges of a piece, 1 px of light (the wall behind is darker than the piece: the face must read).
static func _rim(img: Image, w: int, h: int) -> void:
	for y: int in range(4, h):
		_px(img, 0, y, RIM_LIT)
		_px(img, w - 1, y, RIM_LIT)


## Courses of big blocks (14-18 px tall, 26-46 wide), offset each row; a lit top edge, a shadowed foot, mortar between; a crack here and there with a dim amber vein.
## Drawn with fill_rect (native): the den's pieces are ~0.7 M px, and a set_pixel loop made the room 600 ms slower to open than the shaft (measured 1078 vs 479 ms headless).
static func _stone(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	var y: int = 0
	var row: int = 0
	while y < h:
		var bh: int = rng.randi_range(14, 18)
		var x: int = -rng.randi_range(0, 20) if row % 2 == 1 else 0
		while x < w:
			var bw: int = rng.randi_range(26, 46)
			var base: Color = BLOCKS[rng.randi_range(0, 3)]
			var x0: int = maxi(x, 0)
			var x1: int = mini(x + bw, w)  # exclusive
			var y1: int = mini(y + bh, h)  # exclusive
			if x1 > x0 and y1 > y:
				img.fill_rect(Rect2i(x0, y, x1 - x0, y1 - y), base)
				img.fill_rect(Rect2i(x0, y, x1 - x0, 1), MORTAR)  # the course's top joint
				if y + 1 < y1:
					img.fill_rect(Rect2i(x0, y + 1, x1 - x0, 1), STONE_HI if base != STONE_LO else STONE_MID)  # lit top edge
				if y + bh - 3 < y1:
					var fy: int = maxi(y + bh - 3, y + 2)
					img.fill_rect(Rect2i(x0, fy, x1 - x0, y1 - fy), STONE_LO)  # shadowed foot
				if x >= 0 and y + 2 < y1:
					img.fill_rect(Rect2i(x, y + 2, 1, maxi(mini(y + bh - 3, y1) - (y + 2), 0)), STONE_MID if base != STONE_MID else STONE_HI)  # lit left edge
				if x + bw - 1 < w:
					img.fill_rect(Rect2i(x + bw - 1, y, 1, y1 - y), MORTAR)  # the joint on the right
				for pit: int in rng.randi_range(0, 2):
					_px(img, rng.randi_range(x0, maxi(x1 - 2, x0)), rng.randi_range(y + 3, maxi(y1 - 4, y + 3)), STONE_LO)
			if rng.randf() < 0.1:
				var cx: int = x + rng.randi_range(5, maxi(bw - 6, 6))
				var amber: bool = rng.randf() < 0.35
				for k: int in range(2, bh - 3):
					_px(img, cx + (1 if k % 3 == 0 else 0), y + k, AMBER if amber and k % 2 == 0 else MORTAR)
			x += bw
		y += bh
		row += 1


const ICE_DEEP: Color = Color("0f2038")
const ICE_BODY: Color = Color("183050")
const ICE_STREAK: Color = Color("27496f")
const ICE_LIGHT: Color = Color("3d6a94")
const ICE_GLINT: Color = Color("6b9bc0")


## The sealed gate: a wall of glacier ice. Deep blue body in slanted bands of three tones, a few cracks (a lit 1 px zig-zag), trapped bubbles, frost thickening toward the top and the foot,
## a 1 px rim light on both faces and an icicle fringe where it hangs from the ceiling. Dark enough to sit with the painted wall, the one cold-bright thing the fight will break.
static func _ice_wall(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	for y: int in h:
		for x: int in w:
			var c: Color = ICE_BODY
			var band: int = (x * 3 + y) % 61
			if band < 4:
				c = ICE_STREAK
			elif (x * 3 + y + 23) % 97 < 2:
				c = ICE_LIGHT
			elif (x + y * 5) % 211 < 3:
				c = ICE_DEEP
			if y % 64 > 58 and (x + y) % 2 == 0:
				c = ICE_DEEP  # a dithered shadow every storey
			_px(img, x, y, c)
	for i: int in 7:  # cracks: a 1 px zig-zag running down, lit
		var cx: int = rng.randi_range(4, maxi(w - 5, 5))
		var cy: int = rng.randi_range(0, maxi(h - 120, 1))
		for k: int in rng.randi_range(40, 110):
			cx = clampi(cx + rng.randi_range(-1, 1), 2, w - 3)
			_px(img, cx, cy + k, ICE_LIGHT if k % 5 != 0 else ICE_GLINT)
	for i2: int in int(float(h) / 14.0):  # bubbles
		_px(img, rng.randi_range(2, w - 3), rng.randi_range(0, h - 1), ICE_GLINT if i2 % 3 == 0 else ICE_LIGHT)
	for y2: int in h:
		_px(img, 0, y2, ICE_GLINT if y2 % 7 != 0 else ICE_LIGHT)  # the yard's face: lit
		_px(img, w - 1, y2, ICE_LIGHT)
		_px(img, 1, y2, ICE_STREAK)
	for x2: int in w:  # frost at the top and the foot
		for k2: int in 3:
			_px(img, x2, k2, ICE_GLINT if k2 == 2 and x2 % 3 != 0 else ICE_LIGHT)
			_px(img, x2, h - 1 - k2, ICE_LIGHT)


## Frost on a pillar's face: dithered patches of pale ice where the stone is coldest and a few thin drips down from them, so a tall column is not one plain brick sheet.
static func _frost(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	var n: int = maxi(h / 70, 3)
	for i: int in n:
		var px: int = rng.randi_range(2, maxi(w - 12, 3))
		var py: int = rng.randi_range(14, maxi(h - 40, 15))
		var pw: int = rng.randi_range(6, 11)
		var ph: int = rng.randi_range(3, 6)
		for yy: int in ph:
			for xx: int in pw:
				if (xx + yy) % 2 == 0 and not (xx == 0 and yy == 0):
					_px(img, px + xx, py + yy, ICE_STREAK if yy > 1 else ICE_LIGHT)
		var dx: int = px + rng.randi_range(1, pw - 2)
		for k: int in rng.randi_range(6, 18):
			_px(img, dx, py + ph + k, ICE_STREAK if k % 3 != 0 else ICE_BODY)


## A bracket under each end of a shelf (and one in the middle of a long one): a stepped stone triangle 8 rows deep, so the ledge reads as mounted on the wall behind it, not floating.
static func _corbels(img: Image, w: int, y0: int) -> void:
	var at: Array[int] = [3, w - 13]
	if w > 150:
		at.append(w / 2 - 5)
	for x0: int in at:
		for k: int in 8:
			var wd: int = 10 - k
			for xx: int in wd:
				var c: Color = STONE_HI if xx == 0 else (STONE_LO if k >= 6 else STONE_MID)
				_px(img, x0 + k / 2 + xx, y0 + k, c)


## Kit46's planks are a purple-brown (51,44,72) that stood out as "pink bars" against the painted wall's blue stone: the same timber, cooled and a step darker.
const WOOD_MAP: Dictionary = {"1e1a2c": Color("171a2a"), "332c48": Color("232a3e"), "4a4166": Color("354360")}


static func _cool_wood(img: Image) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0:
				var key: String = c.to_html(false)
				if WOOD_MAP.has(key):
					img.set_pixel(x, y, WOOD_MAP[key] as Color)
