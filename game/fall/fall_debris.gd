class_name FallDebris
extends AnimatableBody2D
## Run 13 lane A: one piece of falling debris (FINALE.md section 8). Whole-pixel movement, placeholder drawing (GG: no detailed art yet).
##   slab   64-96 px, one-way top: stand and fight
##   block  48 x 48, solid: wall-kick
##   arch   a one-way top with a hook ring under it: a grapple anchor
##   glass  64 px: breaks 60 ticks after you land on it
## Every piece scrolls up with the field; near the top of the box its collision goes off (a rider drops off), so a foothold always leaves. Any piece is also a
## grapple anchor through the hook's normal rules.

const GLASS_BREAK_F: int = 60
const STONE: Color = Color("231d33")
const STONE_HI: Color = Color("b5b4d0")
const STONE_LO: Color = Color("14111e")
const UNDER_EDGE: Color = Color("2e2742")  ## Run 15 A: the lowest pixel of a broken underside, so its ragged shape reads against the dark
const GLASS: Color = Color("2c3a78")
const GLASS_HI: Color = Color("b5b4d0")

var kind: StringName = &"slab"
var size: Vector2i = Vector2i(80, 12)
var ring: GrappleRing = null
var field: FallDebrisField = null
var thrown_v: Vector2i = Vector2i.ZERO  ## px per tick while it is a thrown piece
var thrown_f: int = 0  ## ticks it stays thrown (then it is an ordinary foothold)
var age: int = 0
var landed_f: int = -1
var gone: bool = false
var _shape: CollisionShape2D = CollisionShape2D.new()


static func make(k: StringName, at: Vector2, w: int = 80) -> FallDebris:
	var d: FallDebris = FallDebris.new()
	d.kind = k
	match k:
		&"block":
			d.size = Vector2i(48, 48)
		&"glass":
			d.size = Vector2i(64, 8)
		&"arch":
			d.size = Vector2i(maxi(w, 88), 12)
		_:
			d.size = Vector2i(w, 12)
	d.position = at.round()
	return d


func _ready() -> void:
	sync_to_physics = true
	collision_mask = 0
	var solid: bool = kind == &"block"
	collision_layer = Actor.L_WORLD if solid else Actor.L_ONEWAY
	if not solid:
		add_to_group(&"oneway")
	add_to_group(&"fall_debris")
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(size)
	_shape.shape = rect
	_shape.position = Vector2(size) * 0.5
	_shape.one_way_collision = not solid
	add_child(_shape)
	if kind == &"arch":
		ring = FinaleRing.new()  # Run 15 A: the forged 7 x 7 ring, not the lab's 1 px circle
		ring.name = "Ring"
		ring.position = Vector2(size.x / 2, 30)
		ring.anchor_radius = 12.0
		add_child(ring)
	queue_redraw()


func _has_rider(hero: Hero) -> bool:
	return hero != null and hero.is_on_floor() and hero._floor_collider == self


## One tick, from the field: `dy` px upward (a thrown piece flies its own way first).
func step(dy: int, hero: Hero) -> void:
	age += 1
	if thrown_f > 0:
		thrown_f -= 1
		position += Vector2(thrown_v)
	else:
		position.y -= float(dy)
	if kind == &"glass" and not gone:
		if landed_f < 0 and _has_rider(hero):
			landed_f = age
			queue_redraw()
		elif landed_f >= 0 and age - landed_f >= GLASS_BREAK_F:
			shatter()


## Collision off and the piece is no longer an anchor: it keeps scrolling away, drawn dithered.
func retire() -> void:
	if gone:
		return
	gone = true
	_shape.set_deferred(&"disabled", true)
	if ring != null:
		ring.visible = false
	queue_redraw()


func shatter() -> void:
	retire()
	if FxSpawner.has_fx(&"fall_debris_break"):
		FxSpawner.spawn_in(get_tree(), &"fall_debris_break", global_position + Vector2(size) * 0.5, 1, 0.0)


## Placeholder tiles like the labs: stone blocks, plank slabs, a dark outline so a piece reads against the sky.
func _draw_tiles(w: int, h: int) -> void:
	var tex: Texture2D = FallDebris.tiles()
	draw_rect(Rect2(-1, -1, w + 2, h + 2), STONE_LO)
	if kind == &"block":
		for ty: int in range(0, h, 16):
			for tx: int in range(0, w, 16):
				draw_texture_rect_region(tex, Rect2(tx, ty, mini(16, w - tx), mini(16, h - ty)), Rect2(0, 0, mini(16, w - tx), mini(16, h - ty)))
		return
	for tx: int in range(0, w, 16):
		var cw: int = mini(16, w - tx)
		draw_texture_rect_region(tex, Rect2(tx, 0, cw, 4), Rect2(16, 0, cw, 4))
		draw_texture_rect_region(tex, Rect2(tx, 4, cw, h - 4), Rect2(0, 0, cw, h - 4))
	draw_rect(Rect2(0, h - 1, w, 1), STONE_LO)
	if kind == &"arch":
		for lx: int in [6, w - 11]:
			draw_rect(Rect2(lx - 1, h, 7, 13), STONE_LO)
			draw_texture_rect_region(tex, Rect2(lx, h, 5, 12), Rect2(0, 2, 5, 12))


## Run 17 C (the lead: "solid flat BLACK squares floating read as placeholders"): a block is a broken chunk of the academy's ashlar (05's
## falling stones): mid stone lit on its top and left, shadowed right and under, coursed, its corners chipped, low contrast to the sky.
const BLOCK_BODY: Color = Color("383345")
const BLOCK_LIT: Color = Color("5f5465")
const BLOCK_MID: Color = Color("4b4357")
const BLOCK_DARK: Color = Color("1d1b29")


const BLOCK_ART: String = "res://art/arenas/opening/pieces/block_%d.png"
static var _block_tex: Array[Texture2D] = []


## Run 19 C (GG's 03: "grey hexagon blobs with dot stipple read as placeholders"): a block is a clump of carved masonry (PixelLab
## text-only, tools/r19/cloister_r19.py), one of four variants by instance; F2 WORLD > FALLING MASONRY ART (OFF: Run 18's drawn stone).
static func block_texture(i: int) -> Texture2D:
	if _block_tex.is_empty():
		for k: int in 4:
			var path: String = BLOCK_ART % k
			if ResourceLoader.exists(path):
				_block_tex.append(load(path) as Texture2D)
	return _block_tex[posmod(i, _block_tex.size())] if not _block_tex.is_empty() else null


func _draw_block(w: int, h: int) -> void:
	var bk: int = int(get_instance_id() % 997)  # Run 22 (R22-L18): BLOCK ART retired, the picture always
	var tex: Texture2D = FallDebris.block_texture(bk)
	if tex != null:
		var at: Vector2 = Vector2(float((w - tex.get_width()) / 2), float(h - tex.get_height()))
		if (bk / 4) % 2 == 1:  # Run 19 C (the B1 critic: "repeated grey rubble blocks"): every other one mirrored (8 looks from 4 pictures)
			draw_texture_rect(tex, Rect2(at + Vector2(float(tex.get_width()), 0.0), Vector2(-float(tex.get_width()), float(tex.get_height()))), false)
		else:
			draw_texture(tex, at)
		return
	# Run 18 C (the lead on the merged Fall: "a grey ashlar square in mid-air reads as GG's grey block placeholder"): a block is a BROKEN
	# STONE: an irregular outline of 8 corners at seeded radii (never a square), lit on its upper left, a dark underside, a crack, one course
	# line of the wall it broke from. The collision box is unchanged; only the drawing.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(w, h, get_instance_id() % 97))
	var c0: Vector2 = Vector2(float(w) * 0.5, float(h) * 0.5)
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = rng.randi_range(9, 12)  # (the critic: 8 even corners read as a grey octagon) an uneven, lumpy outline
	for k: int in n:
		var a: float = TAU * float(k) / float(n) + rng.randf_range(-0.3, 0.3)
		var r: float = rng.randf_range(0.62, 1.0)
		pts.append(c0 + Vector2(cos(a) * float(w) * 0.5 * r, sin(a) * float(h) * 0.5 * r))
	for y: int in h:
		for x: int in w:
			var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			if not Geometry2D.is_point_in_polygon(p, pts):
				continue
			var edge: bool = not Geometry2D.is_point_in_polygon(p + Vector2(-1.5, -1.5), pts)
			var under: bool = not Geometry2D.is_point_in_polygon(p + Vector2(1.5, 2.5), pts)
			var t: float = (float(x) - float(y)) / float(w + h)  # lit from the upper left: a value ramp across the stone
			var col: Color = BLOCK_MID if t > 0.05 else (BLOCK_BODY if t > -0.25 else BLOCK_DARK)
			if edge:
				col = BLOCK_LIT
			elif under:
				col = BLOCK_DARK
			elif posmod(x * 7 + y * 13 + w, 23) == 0:
				col = BLOCK_DARK  # pits
			draw_rect(Rect2(x, y, 1, 1), col)
	var cx: int = w / 3
	for y: int in range(h / 4, h - h / 4):
		cx += 1 if (y * 7 + w) % 5 == 0 else (-1 if (y * 3 + w) % 7 == 0 else 0)
		if Geometry2D.is_point_in_polygon(Vector2(float(cx) + 0.5, float(y) + 0.5), pts):
			draw_rect(Rect2(cx, y, 1, 1), BLOCK_DARK)


func top_y() -> float:
	return global_position.y


static var _tiles: Texture2D = null


## The lab's tile sheet (RoomKit): stone at x 0, the one-way plank at x 16.
static func tiles() -> Texture2D:
	if _tiles == null:
		_tiles = (RoomKit.make_tileset().get_source(0) as TileSetAtlasSource).texture
	return _tiles


func _draw() -> void:
	var w: int = size.x
	var h: int = size.y
	# Run 15 Step 0: no lab tiles (critic: "grey lab tiles on some debris"); every piece is the plain dark stone below. _draw_tiles stays unused.
	if gone:
		for y: int in h:
			for x: int in range(y % 2, w, 2):
				draw_rect(Rect2(x, y, 1, 1), STONE_LO)
		return
	if kind == &"block":
		_draw_block(w, h)
		return
	# Run 17 C (session 5, the lead: "flat dark pills"): a slab is a broken piece of the walkway's ashlar (05's balustrade chunks): mid stone,
	# the steel top line (FINALE_WORLD E3: footholds have one pale top line), joints every 16 px, a chipped corner at each end, a darker
	# course under the top. The keel of rubble under it stays (below).
	for x: int in w:
		var chip_l: int = 2 - mini(x, 2)
		var chip_r: int = 2 - mini(w - 1 - x, 2)
		var y0: int = maxi(chip_l, chip_r)
		for y: int in range(y0, h):
			var c: Color = BLOCK_BODY
			if y == y0:
				c = STONE_HI if (x > 1 and x < w - 2) else BLOCK_LIT
			elif y == y0 + 1:
				c = BLOCK_LIT
			elif y >= h - 2:
				c = BLOCK_DARK
			elif posmod(x + (8 if y > h / 2 else 0), 16) == 0:
				c = BLOCK_DARK
			elif posmod(x * 7 + y * 3 + w, 11) == 0:
				c = BLOCK_MID
			draw_rect(Rect2(x, y, 1, 1), c)
	draw_rect(Rect2(w - 1, 2, 1, h - 2), BLOCK_DARK)
	# Run 18 C (the critic, Build 1: "flat grey slabs"): a foothold is a broken piece of the walkway: its carved face (the deck tile's slab
	# and quatrefoil frieze, in 58 px bays) over the plain stone, the pale top line kept (E3)
	var deck: Texture2D = LedgeSection.piece("deck") if ArenaStack.art_on() else null
	if deck != null and kind != &"block":
		var rows: int = mini(h - 1, 18)
		var x: int = 0
		while x < w:
			var cw: int = mini(deck.get_width(), w - x)
			draw_texture_rect_region(deck, Rect2(float(x), 1.0, float(cw), float(rows)), Rect2(0.0, 1.0, float(cw), float(rows)))
			x += cw
		draw_rect(Rect2(2, 0, w - 4, 1), STONE_HI)
	if kind == &"glass" and landed_f >= 0:  # Run 15 A (critic B2: flat blue rectangles read as placeholders): the brittle piece is stone too; it cracks once stood on
		for x: int in range(5, w - 3, 11):
			draw_rect(Rect2(x, 0, 1, h), STONE_LO)
			draw_rect(Rect2(x + 1, h / 2, 3, 1), STONE_LO)
	# Run 15 A (critic B1: "slabs on two legs, tables"): no legs. A broken, uneven underside: a slab keeps a rough keel
	# of rubble, an arch piece is thick at its shoulders and thin in the middle (the ring hangs in its curve). Drawing only; the foothold is the rect.
	if kind == &"block":
		return
	for x: int in range(1, w - 1):
		var u: float = float(x) / float(maxi(1, w - 1)) * 2.0 - 1.0
		var depth: int
		if kind == &"arch":
			depth = int(round(2.0 + 8.0 * u * u))
		else:
			depth = int(round((1.0 - u * u) * float(mini(10, 3 + w / 12)))) + posmod(x * 7 + w, 3) - 1
		for y: int in maxi(0, depth):
			# the keel of rubble: broken stone, not a flat shadow (a few lit chips, the joints of the courses it tore away)
			var kc: Color = STONE_LO
			if y < depth - 1 and posmod(x * 5 + y * 3 + w, 9) == 0:
				kc = BLOCK_MID
			elif y == 0 and posmod(x + w, 6) == 0:
				kc = BLOCK_BODY
			draw_rect(Rect2(x, h + y, 1, 1), kc)  # (critic B2: a lit last pixel drew a thin arc line under each slab: gone)
