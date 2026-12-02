class_name Kit46
extends RefCounted
## Run 46 lane R: the shaft's play layer, drawn in code (Run 29 decision: paintings for the depth bands, code and kit for the play layer and the parts that move).
## Each collision rect is baked ONCE into its own image, exactly on the collider (nothing floats, nothing overhangs the walk line except icicles under a
## solid): carved stone courses for the walls, ceiling and rib stubs (an ice rim on the face toward the shaft, icicles under), a thick glacier-ice slab,
## stone shelves with an ice cap for the ledges, dark weathered planks with iron straps for the bridge. The palette is the painted wall's own (graded),
## one step lighter so the footing reads in front of it; the walk line is the brightest row of each piece (cold blue, never white). Alpha 0/255.

const MORTAR: Color = Color("0b0e1d")
const STONE_LO: Color = Color("151b2c")
const STONE: Color = Color("202a3c")
const STONE_MID: Color = Color("2d3c53")
const STONE_HI: Color = Color("40556a")
const ICE_LO: Color = Color("1d3651")
const ICE: Color = Color("28425b")
const ICE_MID: Color = Color("364d64")
const ICE_HI: Color = Color("4f6f90")
const RIM: Color = Color("6a94b8")
const WOOD_LO: Color = Color("1e1a2c")
const WOOD: Color = Color("332c48")
const WOOD_HI: Color = Color("4a4166")
const IRON: Color = Color("2a2d3c")
const IRON_HI: Color = Color("5a5e74")
const AMBER: Color = Color("503620")
const ICICLE_PX: int = 14  ## room under a solid for its icicles
const FACE_PX: int = 14  ## a ledge's drawn depth (its collider is 8)
const PLANK_FACE_PX: int = 13  ## the bridge: 8 px of planks + a 5 px crossbeam
const BLOCKS: Array[Color] = [STONE, STONE, STONE_MID, STONE_LO]


## The kit kind of a named piece of arena46.json.
static func kind_of(id: String) -> String:
	if id == "wall_l" or id == "wall_r":
		return id
	if id.begins_with("ceiling") or id == "sky_cap":
		return "ceiling"
	if id.begins_with("rib"):
		return "rib"
	if id == "floor":
		return "slab"
	if id.begins_with("bridge"):
		return "plank"
	return "ledge"


## The texture for one piece and where its top-left goes (icicles add rows under it).
static func bake(kind: String, r: Rect2, seed_v: int) -> Dictionary:
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	# a thin walkable piece is drawn deeper than its collider (the lead, 01:50: "2-3 px light-blue bars"): a FACE hangs under the walk line
	# (stone or beam, its lit top, its shadowed underside) and icicles under that; the walk line itself stays the collider's top row
	var face: int = 0
	if kind == "ledge":
		face = maxi(0, FACE_PX - h)
	elif kind == "plank":
		face = maxi(0, PLANK_FACE_PX - h)
	var extra: int = ICICLE_PX if kind in ["ceiling", "rib", "ledge", "plank"] else 0
	var img: Image = Image.create(w, h + face + extra, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	match kind:
		"wall_l", "wall_r", "ceiling", "rib":
			_stone(img, w, h, rng)
			if kind == "wall_l":
				_ice_face(img, w - 1, h, -1, rng)
			elif kind == "wall_r":
				_ice_face(img, 0, h, 1, rng)
			else:
				_ice_cap(img, w, rng)
				_underside(img, w, h)
				_icicles(img, w, h, rng)
		"slab":
			_stone(img, w, h, rng)  # a floor of laid stone under a sheet of ice (the lead: the slab read as a flat light-blue bar)
			_ice_sheet(img, w, rng)
			_underside(img, w, h)
		"ledge":
			_stone(img, w, h + face, rng)
			_ice_cap(img, w, rng)
			_underside(img, w, h + face)
			_icicles(img, w, h + face, rng)
		"plank":
			_planks(img, w, h, rng)
			_beam(img, w, h, face)
			_icicles(img, w, h + face, rng)
	return {"texture": ImageTexture.create_from_image(img), "pos": r.position}


## The bottom two rows of a hanging piece: the shadow under it.
static func _underside(img: Image, w: int, h: int) -> void:
	for x: int in w:
		_px(img, x, h - 2, STONE_LO)
		_px(img, x, h - 1, MORTAR)


## The bridge's crossbeam under its planks: dark timber with an iron strap at each chain, a shadow line.
static func _beam(img: Image, w: int, h: int, face: int) -> void:
	for y: int in range(h, h + face):
		for x: int in w:
			var c: Color = WOOD_LO if y > h + 1 else WOOD
			if y == h + face - 1:
				c = MORTAR
			elif x % 64 >= 30 and x % 64 <= 33:
				c = IRON_HI if y == h else IRON
			_px(img, x, y, c)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


## Carved courses: rows of blocks 10-12 px tall, 14-26 wide, offset each row; a lit top-left, a shadowed bottom, mortar between; here and there a crack, a dim amber vein.
static func _stone(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	var y: int = 0
	var row: int = 0
	while y < h:
		var bh: int = rng.randi_range(10, 12)
		var x: int = -rng.randi_range(0, 14) if row % 2 == 1 else 0
		while x < w:
			var bw: int = rng.randi_range(14, 26)
			var base: Color = BLOCKS[rng.randi_range(0, 3)]
			for yy: int in range(y, mini(y + bh, h)):
				for xx: int in range(maxi(x, 0), mini(x + bw, w)):
					var c: Color = base
					if yy == y or xx == x + bw - 1:
						c = MORTAR
					elif yy == y + 1:
						c = STONE_HI if base != STONE_LO else STONE_MID
					elif xx == x:
						c = STONE_MID
					elif yy == y + bh - 2:
						c = STONE_LO
					elif (xx * 7 + yy * 13) % 29 == 0:
						c = STONE_LO  # a pit in the stone
					_px(img, xx, yy, c)
			if rng.randf() < 0.08:  # a crack across the block, sometimes with amber in it
				var cx: int = x + rng.randi_range(3, maxi(bw - 4, 4))
				var amber: bool = rng.randf() < 0.35
				for k: int in range(2, bh - 2):
					_px(img, cx + (1 if k % 3 == 0 else 0), y + k, AMBER if amber and k % 2 == 0 else MORTAR)
			x += bw
		y += bh
		row += 1


## The face toward the shaft: a sheet of ice 3-6 px thick down the wall, lit at its edge.
static func _ice_face(img: Image, edge_x: int, h: int, dir: int, rng: RandomNumberGenerator) -> void:
	var t: int = 4
	for y: int in h:
		if y % 9 == 0:
			t = clampi(t + rng.randi_range(-1, 1), 3, 6)
		for k: int in t:
			var c: Color = ICE if k > 1 else ICE_MID
			if k == 0:
				c = ICE_HI if (y / 5) % 3 != 0 else ICE_MID
			_px(img, edge_x + dir * k, y, c)


## The walk line: an ice cap 3 px thick, its top row the brightest of the piece.
static func _ice_cap(img: Image, w: int, rng: RandomNumberGenerator) -> void:
	var t: int = 3
	for x: int in w:
		if x % 5 == 0:
			t = clampi(t + rng.randi_range(-1, 1), 2, 4)
		for y: int in t:
			_px(img, x, y, ICE_MID if y < t - 1 else ICE)
		_px(img, x, 0, RIM if (x * 7 + x / 4) % 8 != 0 else ICE_HI)  # the lit walk line, broken by its own texture
		_px(img, x, 1, ICE_HI if x % 3 != 1 else ICE_MID)


## The slab's ice: a sheet 4-7 px thick over the stone, its thickness wandering, the walk line lit (broken, never one flat bar), cracks of
## darker ice running down into the stone here and there.
static func _ice_sheet(img: Image, w: int, rng: RandomNumberGenerator) -> void:
	var t: int = 5
	for x: int in w:
		if x % 6 == 0:
			t = clampi(t + rng.randi_range(-1, 1), 4, 7)
		for y: int in t:
			var c: Color = ICE if y > 1 else ICE_MID
			if y == t - 1:
				c = ICE_LO
			_px(img, x, y, c)
		_px(img, x, 0, RIM if (x * 7 + x / 5) % 9 != 0 else ICE_HI)
		if (x * 13) % 41 == 0:
			for k: int in rng.randi_range(3, 7):
				_px(img, x + (k % 2), t + k, ICE_LO)


static func _icicles(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	var x: int = rng.randi_range(2, 8)
	while x < w - 2:
		var ln: int = rng.randi_range(3, ICICLE_PX)
		for k: int in ln:
			var c: Color = ICE_HI if k < 2 else (ICE_MID if k < ln - 2 else ICE)
			_px(img, x, h + k, c)
			if k < ln / 2:
				_px(img, x + 1, h + k, ICE)
		x += rng.randi_range(5, 16)


## Thick glacier ice: dark depth with pale streaks running at a slant, trapped bubbles, a lit walk line on top.
static func _slab(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	for y: int in h:
		for x: int in w:
			var c: Color = ICE_LO if y > h / 2 else ICE
			if (x + y * 2) % 23 < 2:
				c = ICE_MID  # a streak in the ice
			_px(img, x, y, c)
	for i: int in int(float(w) / 9.0):
		_px(img, rng.randi_range(0, w - 1), rng.randi_range(4, h - 2), ICE_HI)  # a bubble
	for x2: int in w:
		_px(img, x2, 0, RIM)
		_px(img, x2, 1, ICE_HI)
		_px(img, x2, h - 1, STONE_LO)


## The bridge: dark weathered planks 16 px long, an iron strap every 64, the walk line lit.
static func _planks(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	for x: int in w:
		var plank: int = x / 16
		var gap: bool = x % 16 == 15
		for y: int in h:
			var c: Color = WOOD if (plank + y) % 3 != 0 else WOOD_LO
			if gap:
				c = WOOD_LO
			elif y == h - 1:
				c = WOOD_LO
			_px(img, x, y, c)
		_px(img, x, 0, ICE_MID if not gap else WOOD_HI)
		_px(img, x, 1, WOOD_HI if not gap else WOOD)
		if x % 64 >= 30 and x % 64 <= 32:
			for y2: int in h:
				_px(img, x, y2, IRON_HI if x % 64 == 30 else IRON)
	for i: int in int(float(w) / 24.0):
		_px(img, rng.randi_range(0, w - 1), rng.randi_range(2, h - 2), WOOD_LO)  # knots
