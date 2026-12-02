class_name LedgeSection
extends StaticBody2D
## Run 13 lane A: one stretch of the academy ledge (FINALE.md section 6). It cracks (a red tell of 60 ticks), then it falls away.
## Run 14: a real place (FINALE.md 15.2): a dark deck with corbels and the drop under it (the darkest shapes are below him), a balustrade behind the fighters
## (broken on some sections), and a broken statue on each ruined pillar. Art: assets/finale/ledge_*.png. Nothing here is brighter than his coat.

const STONE: Color = Color("231d33")
const STONE_HI: Color = Color("b5b4d0")
const STONE_LO: Color = Color("14111e")
const RED_HI: Color = Color("ff3b2f")
const RED: Color = Color("9a1d3c")
const SLAB: Color = Color("1a1526")
const SLAB_EDGE: Color = Color("4a4166")
const SLAB_JOINT: Color = Color("130f1d")
const SLAB_SIDE: Color = Color("2e2742")
const CRACK: Color = Color("0b0912")
const SEAM: Color = Color("b5b4d0")
const SEAM_LO: Color = Color("767f9e")
const DEPTH: int = 160

var size: Vector2i = Vector2i(208, DEPTH)
## Run 17 C (Step 0, GG: "a weird wall that gets you stuck"): the ruined 16x64 pillar on the deck is gone for good; the deck is one clear floor.
var broken_rail: bool = false  ## this stretch of the balustrade is broken
## Run 17 C (mock-ups 16, 04): the painted walkway (F2 ARENA ART): the pale ashlar deck with the arcade's arches under it, the balustrade
## behind the fighters (stubs where it is broken), an Ichor lantern on a post. `rope`: this stretch is the gap with the rope bridge (16):
## a one-way plank bridge you walk over or drop through (Down), never a wall, never a pit trap (the pit puts you back, LEDGE PIT HURTS off).
var rope: bool = false
var lantern_x: int = -1  ## a lantern on a post stands here (px from the left), or -1
var bridged: bool = false  ## Run 17 C: this stretch crumbled and its rope bridge hangs where it stood (walkable floor: FinaleRoom.walkable)
signal fell(section: LedgeSection)
const PIECES: String = "res://art/arenas/ledge/pieces/"
static var _tex: Dictionary[String, Texture2D] = {}
var tell_left: int = 0
var falling: bool = false
var gone: bool = false
var _v: float = 0.0
var _shapes: Array[CollisionShape2D] = []


static func piece(id: String) -> Texture2D:
	if not _tex.has(id):
		var path: String = PIECES + id + ".png"
		var t: Texture2D = null
		if ResourceLoader.exists(path):
			t = load(path) as Texture2D
		else:
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				t = ImageTexture.create_from_image(img)
		_tex[id] = t
	return _tex[id]


## The painted walkway shows (F2 ARENA ART on and its pictures exist).
static func painted() -> bool:
	return ArenaStack.art_on() and LedgeSection.piece("deck") != null


func _ready() -> void:
	collision_mask = 0
	if rope:
		collision_layer = Actor.L_ONEWAY
		add_to_group(&"oneway")
		_add(Rect2(0.0, 0.0, float(size.x), 6.0))
		_shapes[0].one_way_collision = true
	else:
		collision_layer = Actor.L_WORLD
		_add(Rect2(Vector2.ZERO, Vector2(size)))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	z_index = -6  # the balustrade stands behind the fighters, their wings and his aura (z -3)
	queue_redraw()


func _add(r: Rect2) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = r.size
	cs.shape = rs
	cs.position = r.get_center()
	add_child(cs)
	_shapes.append(cs)


## True while a hero can still stand on it.
func solid() -> bool:
	return not falling and not gone


func centre_x() -> float:
	return global_position.x + float(size.x) * 0.5


func crack(tell_f: int) -> void:
	if tell_left > 0 or falling:
		return
	tell_left = tell_f


func _physics_process(_delta: float) -> void:
	if tell_left > 0:
		tell_left -= 1
		if tell_left % 3 == 0:
			queue_redraw()
		if tell_left == 0:
			_fall()
	elif falling and not gone:
		_v = minf(_v + 0.5, 12.0)
		position.y += roundf(_v)
		if position.y > float(FinaleRoom.LEDGE_Y) + 700.0:  # Run 16 C: the deck is at y 400 now; a fallen slab is gone 700 px under it (was a fixed y 800)
			gone = true
			visible = false


func _fall() -> void:
	falling = true
	fell.emit(self)
	for c: CollisionShape2D in _shapes:
		c.set_deferred(&"disabled", true)
	Events.camera_shake.emit(3, 12)
	# Run 19 C (the B2 critic: "a grey dithered smoke blob over the chapel"): the falling stone carries the moment; no debris smoke cloud
	queue_redraw()


func _draw() -> void:
	if rope:
		LedgeSection.draw_broken_arcade(self, size.x)
		LedgeSection.draw_rope(self, size.x)
		return
	if LedgeSection.painted():
		_draw_painted()
	else:
		_draw_plain()
	_draw_tell()


## Run 19 C (the Cloister's gaps showed pale pillars of whatever lay deep behind, under the hanging slabs: "the walkway step seam"):
## under a crumbled stretch the arcade still stands, broken: its piers and arches (the deck tile below its frieze) with a ragged top where the
## deck tore away, so the gap reads as the same walkway, ruined. Drawing only (the gap is still a gap). F2 WORLD > BROKEN ARCADE UNDER GAPS.
## Drawn by a rope section and by the RopeBridge a crumbled section leaves (the B3 joins pass: those gaps showed the backdrop's pale piers).
static func draw_broken_arcade(ci: CanvasItem, w: int) -> void:
	if not LedgeSection.painted():
		return
	var deck: Texture2D = LedgeSection.piece("deck")
	if deck == null or deck.get_height() < 40:
		return
	var tw: int = deck.get_width()
	for x: int in w:
		# the ragged top, rows under the walk line: the piers (each bay's ends) stand taller than the arches between them, which broke
		# lower, in chunks of 3-6 px (the B3 joins pass: one even comb of tops read as grass in the 2x close)
		var bay: int = posmod(x, tw)
		var pier: bool = bay < 8 or bay >= tw - 8
		var chunk: int = posmod((x / 4) * 37 + (x / 11) * 23, 7)
		var torn: int = (16 + chunk if pier else 34 + chunk * 2) + posmod(x * 5, 3)
		var h: int = deck.get_height() - torn
		if h > 0:
			ci.draw_texture_rect_region(deck, Rect2(float(x), float(torn), 1.0, float(h)), Rect2(float(posmod(x, tw)), float(torn), 1.0, float(h)))
			ci.draw_rect(Rect2(float(x), float(torn), 1.0, 1.0), SLAB_JOINT)  # the broken edge's dark lip


## The rope bridge (16): two hand ropes sagging between posts, planks hung on suspenders, sagging 4 px at the middle (its walk line is
## y 0: the feet ride the planks' tops within 4 px). Drawn by a rope section, and by a RopeBridge left where a crumbled section stood.
static func draw_rope(ci: CanvasItem, w: int) -> void:
	# Run 18 C (GG's 05_cloister_overlap.png: "the rope bridge is a different style, blue-grey rope: a seam"): the same walk line, now drawn
	# in the walkway's own stone and the lanterns' iron: deck slabs (the deck's edge, face and joint colours) hung from two iron chains
	# between stone stubs. Nothing blue, nothing timber.
	var edge: Color = SLAB_EDGE
	var face: Color = SLAB_SIDE
	var dark: Color = SLAB_JOINT
	var iron: Color = Color("383345")
	var iron_hi: Color = Color("5f5465")
	for x: int in w:
		var t: float = float(x) / float(maxi(1, w - 1))
		var sag: int = roundi(4.0 * sin(t * PI))
		var csag: int = roundi(9.0 * sin(t * PI))
		# the hand chain: Run 19 C (the B1 critic: "a white dot row on the walkway"): one dark unbroken line, a dim highlight on an uneven few links
		ci.draw_rect(Rect2(x, -18 + csag, 1, 1), iron_hi if posmod(x * 7 + (x / 11) * 5, 17) == 0 else iron)
		var k: int = x % 24
		if k < 22:  # a deck slab, 22 px, with a 2 px gap
			ci.draw_rect(Rect2(x, sag, 1, 1), edge)
			ci.draw_rect(Rect2(x, sag + 1, 1, 3), face)
			ci.draw_rect(Rect2(x, sag + 4, 1, 1), dark)
		if k == 11:  # each slab hangs from the chain on one iron rod
			for y: int in range(-17 + csag, sag):
				ci.draw_rect(Rect2(x, y, 1, 1), iron)
	# the stone stubs at both ends (the balustrade's broken posts)
	for px: int in [0, w - 4]:
		ci.draw_rect(Rect2(px, -22, 4, 26), face)
		ci.draw_rect(Rect2(px, -22, 4, 1), edge)
		ci.draw_rect(Rect2(px + 3, -21, 1, 25), dark)


func _draw_painted() -> void:
	var deck: Texture2D = LedgeSection.piece("deck")
	if size.x == FinaleRoom.EDGE_W:  # Run 18 C (GG's 07: "the walkway ends in empty sky"): the Edge rests on the god's ribs out of the cliff
		var eu: Texture2D = LedgeSection.piece("edge_under")
		if eu != null:
			draw_texture(eu, Vector2(0.0, 26.0))  # right under the 32 px slab: the ribs fill the arcade zone and go down out of view
	draw_texture_rect(deck, Rect2(0.0, 0.0, float(size.x), float(deck.get_height())), true)
	var bal: Texture2D = LedgeSection.piece("balustrade")
	if bal != null:
		if broken_rail:
			var st: Texture2D = LedgeSection.piece("stub")
			for x: int in range(10, size.x - 10, 58):
				draw_texture(st, Vector2(float(x), -16.0))
			draw_texture_rect(bal, Rect2(float(size.x - 72), -22.0, 72.0, 22.0), true)
		else:
			draw_texture_rect(bal, Rect2(0.0, -22.0, float(size.x), 22.0), true)
	if lantern_x >= 0:
		var ln: Texture2D = LedgeSection.piece("lantern")
		if ln != null:
			draw_texture(ln, Vector2(float(lantern_x) - 5.0, -34.0))


func _draw_plain() -> void:
	# Run 15 A (lane B / critic B1: the balustrade and arches under the deck read as scenery): a plain dark stone slab, no rail, no picture
	draw_rect(Rect2(Vector2.ZERO, Vector2(size)), SLAB)
	draw_rect(Rect2(0, 0, size.x, 1), SLAB_EDGE)
	for y: int in range(15, size.y, 16):
		draw_rect(Rect2(0, y, size.x, 1), SLAB_JOINT)
		for x: int in range((y / 16 % 2) * 16 + 8, size.x, 32):
			draw_rect(Rect2(x, y - 15, 1, 15), SLAB_JOINT)
	draw_rect(Rect2(0, 0, 1, size.y), SLAB_SIDE)
	draw_rect(Rect2(size.x - 1, 0, 1, size.y), SLAB_SIDE)


func _draw_tell() -> void:
	if tell_left > 0:
		# Run 15 A (critic B1: "red dashes"): the tell is the stone splitting, dark cracks with cold light in them, growing as the tell runs out. No red.
		var flick: bool = (tell_left / 4) % 2 == 0
		var grow: float = clampf(1.0 - float(tell_left) / 60.0, 0.15, 1.0)
		for c: int in 5:
			var x: int = 18 + c * 42
			var y: int = 0
			var steps: int = int(grow * 22.0)
			for s: int in steps:
				var nx: int = x + posmod(s * 7 + c * 5, 5) - 2
				draw_rect(Rect2(mini(x, nx), y, absi(nx - x) + 2, 1), CRACK)
				draw_rect(Rect2(nx, y, 2, 2), CRACK)
				if s % 2 == 0:
					draw_rect(Rect2(nx, y, 1, 1), SEAM if flick else SEAM_LO)
				if s == 6 or s == 13:  # a side branch
					draw_rect(Rect2(nx + 2, y, 5 + c % 3, 1), CRACK)
				x = nx
				y += 2



## Run 17 C: what is left where a crumbled stretch of deck stood: the planks that hung under it, a rope bridge (one-way; Down drops
## through). The crumbled deck never cuts him off from Desire (the lead's walkthrough waited 3 s at a gap).
class RopeBridge:
	extends StaticBody2D
	var w: int = 232

	func _ready() -> void:
		collision_layer = Actor.L_ONEWAY
		collision_mask = 0
		add_to_group(&"oneway")
		var cs: CollisionShape2D = CollisionShape2D.new()
		var rs: RectangleShape2D = RectangleShape2D.new()
		rs.size = Vector2(float(w), 6.0)
		cs.shape = rs
		cs.position = Vector2(float(w) * 0.5, 3.0)
		cs.one_way_collision = true
		add_child(cs)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = -6

	func _draw() -> void:
		LedgeSection.draw_broken_arcade(self, w)
		LedgeSection.draw_rope(self, w)
