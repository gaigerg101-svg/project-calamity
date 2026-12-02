class_name ChamberDressing
extends Node2D
## Run 13 lane A, rebuilt in Run 14: the Chamber as a gothic academy hall in layers (FINALE.md 15.2: cold violet-grey stone, ONE warm ivory shaft, never gold).
##   back     the painted wall (assets/finale/chamber_wall.png: ashlar, two columns, the stained-glass window, the organ she stands at, a broken statue)
##   this     banners (they blow inward when the wall breaks), the door slab, the moving shaft of light with dust in it, the cracks: one more stage each
##            time her shield breaks, so the room shows the fight's progress; after the wall breaks, a hard cold beam from the hole that widens in 3 bands
##   floor    cracked polished marble under lane D's mirror (her reflection)
##   frame    everything outside the play space, in front: carved piers, dark aisles, and the foreground columns and arch at the screen edges (the darkest
##            shapes; they only cover solid wall, never the play space)
## Ordered dither only, whole pixels, no torches. Beats move the shaft with set_shaft_x(); `_lean` is what lane D's window light follows.

const SHAFT: Color = Color("f8f2e0")  # ivory
const SHAFT_LO: Color = Color("b5b4d0")
const COLD: Color = Color("b5b4d0")
const COLD_LO: Color = Color("767f9e")
const CRACK: Color = Color("0b0912")
const CRACK_HI: Color = Color("383345")
const RUBBLE: Color = Color("292636")
const AREA: Vector2i = Vector2i(1120, 480)  ## Run 16 C (GG: "the arenas should be huge"): was 608 x 272 (Run 15), 368 x 240 (Run 14)
## Run 16 C: everything that belongs to the east wall and its foot (cracks, loose stones, the hole, the rubble, the burst) was placed for the 608 x 272
## hall; it is drawn moved by EAST (whole pixels), so it sits on the new wall, 512 px further right, with the floor 208 px lower in the room's own px.
const OLD_AREA: Vector2i = Vector2i(608, 272)
const EAST: Vector2i = AREA - OLD_AREA
const WINDOW_X: int = 304
const SHAFT_TOP: int = 60
const DOOR_F: int = 12
const BANNERS: Array[Vector2i] = [Vector2i(30, 46), Vector2i(558, 46)]
## Jagged paths on the back wall, one more per shield break (x, y inside the room). They gather where the wall will burst.
const CRACKS: Array[Array] = [
	[Vector2i(592, 272), Vector2i(586, 246), Vector2i(596, 222), Vector2i(584, 198), Vector2i(592, 172)],
	[Vector2i(584, 198), Vector2i(564, 188), Vector2i(548, 196), Vector2i(528, 182), Vector2i(512, 188)],
	[Vector2i(592, 172), Vector2i(580, 144), Vector2i(594, 118), Vector2i(582, 92), Vector2i(596, 62)],
	[Vector2i(580, 144), Vector2i(558, 132), Vector2i(540, 140), Vector2i(524, 120), Vector2i(510, 116)],
	[Vector2i(586, 246), Vector2i(562, 238), Vector2i(544, 248), Vector2i(526, 236), Vector2i(510, 254)],
]

var cracks: int = 0:
	set(v):
		if v != cracks:
			cracks = v
			queue_redraw()
## Run 17 C (the lead, bake-off note 3): with the painted Hall (F2 ARENA ART, ArenaStack.art_on) the old dressing gives way to the painting:
## no banners, no columns/organ/statue picture, no stippled shaft and its dust (the painting has its own moon shafts). The cracks stay.
var art: bool = false:
	set(v):
		if v != art:
			art = v
			if _shaft_layer != null:
				_shaft_layer.visible = not v
			queue_redraw()
var breached: bool = false  ## the wall is open: banners blown inward, the ivory shaft gives way to the hole's cold beam
var beam_k: float = 0.0  ## 0..1, how far the hole's cold wedge of light has grown (40 ticks by itself, or a beat drives it: breach_beam)
var beam_auto: bool = true
var chunks: Array[Vector4] = []  ## stone thrown outward by the burst: x, y, vx, vy (room px)
var _chunk_layer: ChunkLayer = null
var _hole: Texture2D = null
var _rubble: Texture2D = null
var door_k: float = 1.0  ## 1 = the door slab is down (sealed), 0 = up
var shaft_x: float = NAN  ## where the shaft meets the floor (room px); NAN = it sways by itself
var frame_sprite: Sprite2D = null
var floor_sprite: Sprite2D = null
var _t: int = 0
var _lean: int = 0
var _door_to: float = 1.0
var _breach_t: int = 0
var _motes: Array[Vector3] = []  ## u (-1..1 across the shaft), k (0..1 down it), speed
var _banner: Array[Texture2D] = []
var _slab: Texture2D = null
var _props: Texture2D = null


func _ready() -> void:
	z_index = -9  # over the back wall (z -10), behind everything that moves: Desire is z -1, his aura and wings z -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner = [FinaleBackdrop.load_png("banner_0"), FinaleBackdrop.load_png("banner_1")]
	_slab = FinaleBackdrop.load_png("door_slab")
	_props = FinaleBackdrop.load_png("chamber_props")
	_hole = FinaleBackdrop.load_png("breach_hole")
	_rubble = FinaleBackdrop.load_png("breach_rubble")
	_shaft_layer = ShaftLayer.new()
	_shaft_layer.name = "Shaft"
	_shaft_layer.owner_d = self
	_shaft_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_shaft_layer)
	_chunk_layer = ChunkLayer.new()
	_chunk_layer.owner_d = self
	_chunk_layer.z_as_relative = false
	_chunk_layer.z_index = 12  # the stone flies out past the pier, in front of everything
	add_child(_chunk_layer)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 14
	for i: int in 60:
		_motes.append(Vector3(rng.randf_range(-1.0, 1.0), rng.randf(), rng.randf_range(0.0006, 0.0022)))
	queue_redraw()


## The room adds the pieces that are not behind the actors: the marble floor (right above the tiles) and the frame (in front of everything, solid wall only).
func build_into(room: Node2D, after: Node) -> void:
	floor_sprite = _sprite("chamber_floor", Vector2(16, 304))
	floor_sprite.name = "ChamberFloor"
	room.add_child(floor_sprite)
	room.move_child(floor_sprite, after.get_index() + 1)
	frame_sprite = _sprite("chamber_frame", Vector2(-16, -12))
	frame_sprite.name = "ChamberFrame"
	frame_sprite.z_index = 10
	room.add_child(frame_sprite)


func _sprite(id: String, at: Vector2) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture = FinaleBackdrop.load_png(id)
	s.position = at
	return s


## A beat moves the light: `x` is where the shaft meets the floor, in world px (NAN gives it back to its slow sway).
func set_shaft_x(world_x: float) -> void:
	shaft_x = world_x - global_position.x if not is_nan(world_x) else NAN
	_update_lean()
	queue_redraw()


func shaft_floor_x() -> float:
	return float(WINDOW_X + _lean)


## The door slab drops behind him (T1), or lifts.
func drop_door() -> void:
	door_k = 0.0
	_door_to = 1.0


func lift_door() -> void:
	_door_to = 0.0


## The wall bursts: the frame shows the hole, banners blow inward, the cold beam starts to widen.
func breach() -> void:
	if breached:
		return
	breached = true
	_breach_t = 0
	cracks = CRACKS.size()
	if frame_sprite != null:
		frame_sprite.texture = FinaleBackdrop.load_png("chamber_frame_broken")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 22:  # the stone bursts OUTWARD, away from us and to the right
		chunks.append(Vector4(rng.randf_range(576.0, 632.0) + float(EAST.x), rng.randf_range(188.0, 268.0) + float(EAST.y), rng.randf_range(2.0, 7.5), rng.randf_range(-5.0, 1.0)))
	queue_redraw()


## For a beat: how far the cold wedge of light from the hole has grown, 0..1 (without a call it grows by itself over 40 ticks).
func breach_beam(k: float) -> void:
	beam_auto = false
	beam_k = clampf(k, 0.0, 1.0)
	queue_redraw()


func _update_lean() -> void:
	if is_nan(shaft_x):
		_lean = int(round(sin(float(_t) / 240.0) * 60.0))
	else:
		_lean = clampi(int(round(shaft_x)) - WINDOW_X, -290, 290)


func _physics_process(_delta: float) -> void:
	_t += 1
	if door_k != _door_to:
		door_k = move_toward(door_k, _door_to, 1.0 / float(DOOR_F))
	if breached:
		_breach_t += 1
		if beam_auto:
			beam_k = clampf(float(_breach_t) / 40.0, 0.0, 1.0)
		for i: int in chunks.size():
			var c: Vector4 = chunks[i]
			c.w += 0.35
			c.x += c.z
			c.y += c.w
			chunks[i] = c
		if _breach_t > 70:
			chunks.clear()
		_chunk_layer.queue_redraw()
	for i: int in _motes.size():
		var m: Vector3 = _motes[i]
		m.y += m.z
		m.x += sin(float(_t) / 50.0 + float(i)) * 0.002
		if m.y > 1.0:
			m.y = 0.0
		_motes[i] = m
	if _t % 2 == 0:
		_update_lean()
		queue_redraw()
		var key: String = "%d|%s|%s|%s" % [_lean, shaft_col.to_html(), shaft_lo.to_html(), str(breached)]
		if key != _shaft_key:
			_shaft_key = key
			_shaft_layer.queue_redraw()


func _shaft_half(k: float) -> float:
	return lerpf(12.0, 38.0, k)


func _draw() -> void:
	# the doorway in the left wall and its slab
	draw_rect(Rect2(0, AREA.y - 80, 20, 80), CRACK)
	var dh: int = int(round(door_k * 80.0))
	if dh > 0:  # Run 15 A (critic B2: the grey slab read as a placeholder): the door is the walls' own dark stone, its lit edge facing the room
		var top: int = AREA.y - dh
		draw_rect(Rect2(0, top, 24, dh), StoneShell.FILL)
		for y: int in range(AREA.y - 1, top, -16):
			draw_rect(Rect2(0, y, 24, 1), StoneShell.JOINT)
		draw_rect(Rect2(10, top, 1, dh), StoneShell.JOINT)
		draw_rect(Rect2(23, top, 1, dh), StoneShell.EDGE)
		draw_rect(Rect2(0, top, 24, 1), StoneShell.EDGE_LO)
	# banners
	for b: Vector2i in BANNERS:
		if art:
			break
		var tx: Texture2D = _banner[1 if breached else 0]
		if tx != null:
			draw_texture(tx, Vector2(b))
	if not breached and not art:
		_draw_shaft()
	draw_set_transform(Vector2(EAST))  # the east wall's pieces, in the old hall's px (a whole-pixel move, nothing scaled)
	_draw_cracks()
	if breached:  # Run 16 C s4: the painted hole on this wall (breach_hole.png) is no longer drawn: there is ONE breach (rooms/finale/wall_breach.gd)
		if _rubble != null:
			draw_texture(_rubble, Vector2(488, 253))
	draw_set_transform(Vector2.ZERO)
	if _props != null and not art:
		draw_texture(_props, Vector2.ZERO)  # columns, organ and statue stand in front of the wall and its cracks
	if breached:
		_draw_beam()


## Run 16 C (critic B1: "the lower third is a bare grid of white dots under a hard horizontal cut"; GG: fewer, cleaner dither dots). The one
## light from the window as pixel art: a sheared band whose density is ONE ordered dither (4 x 4 Bayer on the room's own pixels, so the pattern
## never crawls when the shaft sways) in three zones across it (core, flank, feather) and three even steps down it. No per-row thinning, no
## cut: the same pattern from the window to the floor, a quarter of the pixels at its densest (it was half), then the pool and the dust.
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const SHAFT_DENSITY: Array[Array] = [[4, 3, 2], [2, 2, 1], [1, 1, 1]]  ## sixteenths lit: [core, flank, feather] x [top, middle, bottom third]
var shaft_col: Color = SHAFT  ## the colour script's key light (FinaleLight sets it); ivory without it
var shaft_lo: Color = SHAFT_LO
var mote_col: Color = SHAFT


var _shaft_layer: ShaftLayer = null
var _shaft_key: String = ""
var shaft_pixels: int = 0  ## lit pixels of the shaft's band on its last draw (tests: fewer dots)


## The band and the pool, drawn on their own layer only when the lean or the colour changes (the dust is redrawn every other tick, the band is not).
func draw_shaft_band(ci: CanvasItem) -> void:
	shaft_pixels = 0
	if breached:
		return
	var span: int = AREA.y - SHAFT_TOP
	for y: int in range(SHAFT_TOP, AREA.y, 1):
		var k: float = float(y - SHAFT_TOP) / float(span)
		var cx: int = WINDOW_X + int(float(_lean) * k)
		var half: int = int(_shaft_half(k))
		var third: int = clampi(int(k * 3.0), 0, 2)
		var row: int = (y & 3) * 4
		for x: int in range(maxi(cx - half, 1), mini(cx + half, AREA.x - 1)):
			var off: int = absi(x - cx)
			var zone: int = 0 if off < half * 5 / 10 else (1 if off < half * 8 / 10 else 2)
			if BAYER[row + (x & 3)] < int(SHAFT_DENSITY[zone][third]):
				shaft_pixels += 1
				if ci != null:
					ci.draw_rect(Rect2(x, y, 1, 1), shaft_col if zone == 0 else shaft_lo)
	if ci == null:
		return
	var fx: int = WINDOW_X + _lean
	for x: int in range(fx - 44, fx + 44):  # the pool on the marble: two rows, the same dither
		if x > 0 and x < AREA.x:
			if BAYER[(x & 3)] < 6 and absi(x - fx) < 40:
				ci.draw_rect(Rect2(x, AREA.y, 1, 1), shaft_col)
			if BAYER[8 + (x & 3)] < 3 and absi(x - fx) < 30:
				ci.draw_rect(Rect2(x, AREA.y + 2, 1, 1), shaft_lo)


class ShaftLayer:
	extends Node2D
	var owner_d: ChamberDressing = null

	func _draw() -> void:
		if owner_d != null:
			owner_d.draw_shaft_band(self)


func _draw_shaft() -> void:
	var span: int = AREA.y - SHAFT_TOP
	for m: Vector3 in _motes:
		var y: int = SHAFT_TOP + int(m.y * float(span))
		var x: int = WINDOW_X + int(float(_lean) * m.y) + int(m.x * _shaft_half(m.y) * 0.8)
		if x > 0 and x < AREA.x:
			draw_rect(Rect2(x, y, 1, 1), mote_col)


func _draw_cracks() -> void:
	var n: int = mini(cracks, CRACKS.size())
	if n <= 0:
		return
	if n >= CRACKS.size():  # the last stage: stones are missing where she will go through, the storm behind them
		if breached:
			return  # the hole itself is drawn now
		for b: Rect2i in [Rect2i(578, 224, 30, 15), Rect2i(586, 240, 22, 15), Rect2i(570, 256, 38, 14), Rect2i(592, 208, 16, 15)]:
			# loose stones, pushed out of line: a dark joint round each, the storm's light in the seam on two sides
			draw_rect(Rect2(b.position.x + 1, b.position.y + 1, b.size.x, b.size.y), CRACK)
			draw_rect(Rect2(b.position.x + 2, b.position.y - 1, b.size.x - 2, b.size.y - 1), CRACK_HI)
			draw_rect(Rect2(b.position.x + 2, b.end.y - 1, b.size.x - 2, 1), COLD_LO)
			draw_rect(Rect2(b.position.x + 1, b.position.y, 1, b.size.y - 1), COLD)
	for i: int in n:
		var path: Array = CRACKS[i]
		_crack_path(path, n, true)
		for s: int in range(1, path.size() - 1):  # each stage also throws side branches
			var a: Vector2i = path[s]
			var side: int = 1 if (s + i) % 2 == 0 else -1
			var b2: Vector2i = a + Vector2i(side * (8 + (s * 7 + i * 3) % 7), -5 - (s * 5) % 6)
			_crack_path([a, b2, b2 + Vector2i(side * 5, 6)], n, false)
		for r: int in 2 + i:  # chips at the wall's foot
			var rx: int = 502 + (r * 37 + i * 23) % 100
			draw_rect(Rect2(rx, OLD_AREA.y - 2 - (r % 2), 3 + r % 3, 2 + r % 2), RUBBLE)
			draw_rect(Rect2(rx, OLD_AREA.y - 2 - (r % 2), 3 + r % 3, 1), CRACK_HI)


## A break in the wall: 1-2 px of dark, and from the third shield break a thin core of storm light that widens and brightens with each one.
func _crack_path(path: Array, stage: int, main: bool) -> void:
	var dark_w: int = (2 if stage < 4 else 3) if main else 1
	for s: int in path.size() - 1:
		var a: Vector2i = path[s]
		var b: Vector2i = path[s + 1]
		var n: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
		for t: int in n + 1:
			var p: Vector2i = Vector2i(Vector2(a) + Vector2(b - a) * float(t) / float(maxi(1, n)))
			p.x += posmod(t * 7 + s * 3, 3) - 1
			draw_rect(Rect2(Vector2(p), Vector2(dark_w, 1)), CRACK)
			# Run 15 (lead: "white DOTTED zigzag lines read as debug"): a solid dark fissure with one continuous dim lit edge on its left side, every
			# pixel (never every other one), and the edge stays the darker cold value until the last stage
			if main and stage >= 3:
				draw_rect(Rect2(Vector2(p) + Vector2(-1, 0), Vector2.ONE), COLD_LO if stage < 5 else COLD)


## Storm daylight through the hole: a hard-edged cold wedge in the dusty air and across the floor, growing with beam_k (T2 panel 5).
func _draw_beam() -> void:
	if beam_k <= 0.0 or not FinaleBackdrop.painted():
		return  # Run 15 (critic B1: "a dotted triangle on the floor for ~60 ticks"): the plain room has no drawn wedge; the storm's light is the open hole
	var reach: float = 480.0 * beam_k
	for y: int in range(182, AREA.y, 1):
		var x0: int = 566 - int(reach * float(y - 182) / 90.0)
		draw_rect(Rect2(maxi(x0, 1), y, 2, 1), COLD)  # the hard upper edge
		for x: int in range(maxi(x0 + 2, 1), 566, 4):
			if posmod(x / 4 + y, 2) == 0 and y % 2 == 0:
				draw_rect(Rect2(x + posmod(y / 2, 2) * 2, y, 1, 1), COLD_LO)
	var fx0: int = maxi(566 - int(reach), 1)
	for x: int in range(fx0, AREA.x, 2):  # on the marble: brighter, half-tone
		draw_rect(Rect2(x + posmod(x / 2, 2), AREA.y, 1, 1), COLD)
		draw_rect(Rect2(x, AREA.y + 2, 1, 1), COLD_LO)
		draw_rect(Rect2(x + 1, AREA.y + 4, 1, 1), COLD_LO)


static var _back: Texture2D = null


## Run 15 A (critic B2: "the back wall ends in a hard seam at x 384, the right 40% is empty black"): lane B's plain ashlar, the hall's full
## AREA (608 x 272), so the wall runs from wall to wall. Two values, whole pixels, made once.
static func plain_back_wall() -> Texture2D:
	if _back != null:
		return _back
	var img: Image = Image.create(AREA.x, AREA.y, false, Image.FORMAT_RGBA8)
	img.fill(FinaleBackdrop.PLAIN_WALL)
	for y: int in range(0, AREA.y, 12):
		for x: int in AREA.x:
			img.set_pixel(x, y, FinaleBackdrop.PLAIN_JOINT)
		var off: int = 0 if (y / 12) % 2 == 0 else 12
		for x: int in range(off, AREA.x, 24):
			for yy: int in range(y, mini(y + 12, AREA.y)):
				img.set_pixel(x, yy, FinaleBackdrop.PLAIN_JOINT)
	_back = ImageTexture.create_from_image(img)
	return _back


## Run 15 A (lane B's note: "the Chamber reads as a lab"): the shell drawn as plain dark stone over the solid cells (the tiles stay for collision and
## are hidden). Dark ashlar fill, faint joints, a 1 px dim edge only on faces that meet open air. Redraw after cells change (the wall breaking).
class StoneShell:
	extends Node2D
	const FILL: Color = Color("1a1526")
	const JOINT: Color = Color("130f1d")
	const EDGE: Color = Color("4a4166")
	const EDGE_LO: Color = Color("2e2742")
	const T: int = 16
	const OUTSIDE_X: int = 1152  ## Run 17 C: east of the Hall's east wall (FinaleRoom.BREACH.end.x)
	const UNDER_Y: int = 368  ## ... and under the Hall's floor picture (y 304..368): only ever seen from the Lip and the Cloister
	var under_y: int = UNDER_Y  ## session 6: BreachView lifts it to the floor line (304) while the view is outside the Hall
	## Run 19 C (GG's 02_hall: "an empty dark strip along the bottom of the screen"): the shell drew its flat fill OVER the Hall's floor
	## picture (hall_floor.png, x 16..1136, y 304..368), so only the mirror's rows showed and the rest was a flat band. HallSet sets this rect
	## while ARENA ART is on: the shell leaves those cells to the picture.
	var skip: Rect2 = Rect2()
	var layer: TileMapLayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lip_arcade = true

	func _solid(c: Vector2i) -> bool:
		return layer.get_cell_source_id(c) != -1

	func _draw() -> void:
		if layer == null:
			return
		var deck: Texture2D = LedgeSection.piece("deck") if LedgeSection.painted() else null
		var wall_tex: Texture2D = LedgeSection.piece("wall") if deck != null else null
		for c: Vector2i in layer.get_used_cells():
			var p: Vector2 = Vector2(c * T)
			if skip.has_area() and skip.encloses(Rect2(p, Vector2(T, T))):
				continue
			if deck != null and (c.x * T >= OUTSIDE_X or c.y * T >= under_y):  # session 5: the Hall's foundations under the Lip, seen from outside, too
				# Run 17 C: outside the Hall (the Lip, the rubble steps, the stone under them) the stone is the Cloister's pale ashlar, lit on top
				# Run 20 lead (the brief: "the Cloister's left third: replace the brick blockout with stone, arches and lanterns that match the
				# rest"): under the Lip and the rubble steps the walkway's own arcade (the deck tile: slab, frieze, arches) steps down with them,
				# so the left third is the same ruin as the deck; deeper than the tile, the shaded ashlar as before. F2 WORLD > LIP ARCADE.
				var dpx: int = _depth_under_top(c) * T
				if lip_arcade and dpx < deck.get_height() - T:
					_draw_deck_cell(deck, p, c.x * T, dpx)
					continue
				if _solid(c + Vector2i.UP) and wall_tex != null:
					# Run 17 C (the lead, walk_pre13: the steps read as a flat grey brick block): inside, the tower's coursed ashlar with offset
					# joints (the same stone as its outer face); only a top cell shows the walkway's lit edge
					# Run 18 C: sampled modulo the tiles' own sizes (the new tower tile is 128 x 64, the deck tile 58 x 72)
					# Run 19 C (GG's 04: "the grey stairs"): the mass under the Lip and the steps falls into shadow with its depth under the
					# surface, in hard steps (1, 0.72, 0.5, 0.32 of its light), like the arcade's piers: it is a ruin seen from the night, not
					# a lit block
					var depth: int = _depth_under_top(c)
					var k: float = 1.0 if depth < 2 else (0.8 if depth < 3 else (0.64 if depth < 5 else 0.52))  # (the B1 critic: "a black void bottom left": never below half)
					draw_texture_rect_region(wall_tex, Rect2(p, Vector2(T, T)), Rect2(float((c.x * T) % maxi(T, wall_tex.get_width() - T + 1)), float((c.y * T) % maxi(T, wall_tex.get_height() - T + 1)), float(T), float(T)), Color(k, k, k * 1.04, 1.0))
				else:
					draw_texture_rect_region(deck, Rect2(p, Vector2(T, T)), Rect2(float((c.x * T) % 32), 0.0, float(T), float(T)))
				continue
			draw_rect(Rect2(p, Vector2(T, T)), FILL)
			draw_rect(Rect2(p + Vector2(0, T - 1), Vector2(T, 1)), JOINT)  # a course joint every 16 px
			var vx: int = (c.x * T + (8 if c.y % 2 == 0 else 24)) % 32  # vertical joints every 32 px, offset each course
			if vx < T:
				draw_rect(Rect2(p + Vector2(vx, 0), Vector2(1, T - 1)), JOINT)
			if not _solid(c + Vector2i.UP):
				draw_rect(Rect2(p, Vector2(T, 1)), EDGE)  # a floor's top
			if not _solid(c + Vector2i.DOWN):
				draw_rect(Rect2(p + Vector2(0, T - 1), Vector2(T, 1)), EDGE_LO)  # a ceiling's underside
			if not _solid(c + Vector2i.LEFT):  # a wall's face: a lit edge and a softer one behind it, so the hall's walls read
				draw_rect(Rect2(p, Vector2(1, T)), EDGE)
				draw_rect(Rect2(p + Vector2(1, 0), Vector2(1, T)), EDGE_LO)
			if not _solid(c + Vector2i.RIGHT):
				draw_rect(Rect2(p + Vector2(T - 1, 0), Vector2(1, T)), EDGE)
				draw_rect(Rect2(p + Vector2(T - 2, 0), Vector2(1, T)), EDGE_LO)
		if deck != null:
			_draw_step_rubble()
			if lip_arcade:
				var ln: Texture2D = LedgeSection.piece("lantern")
				if ln != null:
					for lp: Vector2i in LIP_LANTERNS:  # Ichor lanterns on posts, like the deck's
						draw_texture(ln, Vector2(float(lp.x) - 5.0, float(lp.y) - 34.0))
		if ragged.has_area():
			_draw_ragged()

	## Run 18 C (the critic, Build 1: "the Lip is a flat grey blockout staircase"): broken stones and a fallen moulding lie on the rubble
	## steps outside the Hall (the wall's stones thrown out by the burst), each a small irregular shape lit on top, so the steps read as
	## rubble, not a grid of blocks. Nothing here is solid.
	const STEP_STONES: Array[Vector4i] = [Vector4i(1186, 304, 9, 4), Vector4i(1204, 304, 5, 3), Vector4i(1229, 304, 12, 5), Vector4i(1256, 336, 7, 4),
		Vector4i(1270, 336, 14, 6), Vector4i(1288, 336, 5, 3), Vector4i(1303, 368, 10, 5), Vector4i(1321, 368, 6, 3), Vector4i(1336, 368, 8, 4)]

	## Run 20 lead: lanterns on the Lip and the lower step (x, the surface's y)
	const LIP_LANTERNS: Array[Vector2i] = [Vector2i(1214, 304), Vector2i(1322, 368)]
	var lip_arcade: bool = true  ## set from F2 WORLD > LIP ARCADE when the shell is made (see register in _ready)

	## One 16 x 16 cell of the deck tile at `dpx` rows under its column's top, its x taken from the world x (the tile repeats every
	## tile-width, so the arches line up with the deck's own); a cell that crosses the tile's right edge is drawn in two parts.
	func _draw_deck_cell(deck: Texture2D, p: Vector2, wx: int, dpx: int) -> void:
		var tw: int = deck.get_width()
		var sx: int = posmod(wx, tw)
		var w1: int = mini(T, tw - sx)
		draw_texture_rect_region(deck, Rect2(p, Vector2(w1, T)), Rect2(float(sx), float(dpx), float(w1), float(T)))
		if w1 < T:
			draw_texture_rect_region(deck, Rect2(p + Vector2(w1, 0), Vector2(T - w1, T)), Rect2(0.0, float(dpx), float(T - w1), float(T)))

	## Cells of solid stone above this one in its column (0 = the top cell).
	func _depth_under_top(c: Vector2i) -> int:
		var d: int = 0
		while d < 8 and _solid(c + Vector2i(0, -(d + 1))):
			d += 1
		return d

	## Run 19 C (GG's 04: "the Lip, the grey stairs"): PixelLab rubble piles (tools/r19/cloister_r19.py) heaped in each step's corner against
	## its riser, so the stair's hard corners read as a slope of thrown masonry: [piece, the riser's x, the lower surface's y].
	const CORNER_RUBBLE: Array[Array] = [["rubble_a", 1250, 336], ["rubble_c", 1298, 368], ["rubble_b", 1346, 400], ["rubble_d", 1166, 304]]

	func _draw_step_rubble() -> void:
		for r: Array in CORNER_RUBBLE:
			var tex: Texture2D = LedgeSection.piece(String(r[0]))
			if tex != null:
				draw_texture(tex, Vector2(float(int(r[1]) - tex.get_width() / 2), float(int(r[2]) - tex.get_height() + 3)))
		for v: Vector4i in STEP_STONES:
			var w: int = v.z
			var h: int = v.w
			for yy: int in h:
				var inset: int = 1 if (yy == 0 or yy == h - 1) else 0
				draw_rect(Rect2(float(v.x - w / 2 + inset), float(v.y - h + yy), float(w - inset * 2), 1.0), Color("5f5465") if yy == 0 else (Color("383345") if yy < h - 1 else Color("1d1b29")))
			draw_rect(Rect2(float(v.x - w / 2 + 2), float(v.y - h + 2), 1.0, 1.0), Color("1d1b29"))  # a chip

	## Run 16 C s3 (critic B2: "the Hall's east end is a clean straight wall edge, not a hole"): the broken wall's edge, drawn once in the world,
	## so it is the same outline from inside the Hall and from the Lip. Broken courses hang from the wall above the opening (uneven lengths),
	## stubs of the wall stand at its foot, and the stones it threw lie on the floor on both sides. Nothing here is solid.
	var ragged: Rect2 = Rect2()  ## the opening (world px); no area: the wall stands
	const TEETH: Array[Vector3i] = [Vector3i(-3, 6, 21), Vector3i(3, 4, 9), Vector3i(7, 5, 30), Vector3i(12, 7, 14)]  ## x from the opening's left, width, length down
	const STUBS: Array[Vector3i] = [Vector3i(-2, 5, 6), Vector3i(11, 6, 4)]  ## x, width, height up from the floor
	const RUBBLE: Array[Vector3i] = [  ## x from the opening's left, width, height: the thrown stones, most of them outside (the wall burst outward)
		Vector3i(-44, 5, 2), Vector3i(-27, 7, 3), Vector3i(-13, 9, 4), Vector3i(-5, 4, 2),
		Vector3i(19, 10, 5), Vector3i(31, 6, 3), Vector3i(42, 8, 4), Vector3i(57, 5, 2), Vector3i(71, 7, 3), Vector3i(88, 4, 2),
	]

	func _draw_ragged() -> void:
		var x0: float = ragged.position.x
		for t: Vector3i in TEETH:
			var r: Rect2 = Rect2(x0 + float(t.x), ragged.position.y, float(t.y), float(t.z))
			draw_rect(r, FILL)
			draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), EDGE_LO)  # the broken underside
			draw_rect(Rect2(r.position.x, r.position.y + 15.0, r.size.x, 1.0), JOINT)  # the course joint carries on through the broken stones
		for s: Vector3i in STUBS:
			var r2: Rect2 = Rect2(x0 + float(s.x), ragged.end.y - float(s.z), float(s.y), float(s.z))
			draw_rect(r2, FILL)
			draw_rect(Rect2(r2.position, Vector2(r2.size.x, 1.0)), EDGE)
		for s: Vector3i in RUBBLE:
			var r3: Rect2 = Rect2(x0 + float(s.x), ragged.end.y - float(s.z), float(s.y), float(s.z))
			draw_rect(r3, FILL)
			draw_rect(Rect2(r3.position, Vector2(r3.size.x, 1.0)), EDGE_LO)


class ChunkLayer:
	extends Node2D
	var owner_d: ChamberDressing = null

	func _draw() -> void:
		if owner_d == null:
			return
		for i: int in owner_d.chunks.size():
			var c: Vector4 = owner_d.chunks[i]
			var sz: int = 3 + i % 5
			draw_rect(Rect2(roundf(c.x), roundf(c.y), sz, sz - 1), Color("292636"))
			draw_rect(Rect2(roundf(c.x), roundf(c.y), sz, 1), Color("4b4357"))
