class_name DesireFinaleHazards
extends RefCounted
## Run 13 lane A: what Desire throws in the finale (docs/design/FINALE.md). Same rules as DesireHazards: Node2D under /World/Effects, group DesireHazards.GROUP (a time
## stop freezes them, the end of a phase clears them), whole-pixel positions, no scale, no rotation. Red means dodge, gold means parry.
##   Band    wing sweep / wing slash (red): a band at his height shows, then a cut crosses the whole width
##   TellLine  a red line from her to where a blow will land (dive-bomb, debris throw); does no damage itself
##   Lance   sky lance (red): a column from the top of the box to the bottom
##   Thrown  rides a piece of debris she threw: red while it flies, an ordinary foothold after
##   Shard   shard ring (gold): orbits her, then flies; a parry sends it where you aim

const RED_HI: Color = Color("ff3b2f")
const RED: Color = Color("9a1d3c")
const RED_LO: Color = Color("5a1e2e")
const IVORY: Color = Color("f8f2e0")
const GOLD_HI: Color = Color("fff08a")
const GOLD: Color = Color("ffc934")
const GOLD_LO: Color = Color("e08a14")


# ---------------------------------------------------------------------------------------------------------------------
class Band:
	extends Node2D
	var w: int = 640
	var h: int = 54
	var dir: int = 1
	var tell_f: int = 36
	var active_f: int = 12
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var hits: int = 0
	var exempt: bool = false
	var knock: Vector2 = Vector2(200.0, -120.0)
	var _marked: Array[Hurtbox] = []

	## `at` = the band's left end at its centre height; the cut runs from the `dir` side's far end of the band.
	static func spawn(tree: SceneTree, at: Vector2, width: int, height: int, cut_dir: int, from: Node, dmg: int, tell: int, active: int) -> Band:
		var b: Band = Band.new()
		b.w = width
		b.h = height
		b.dir = cut_dir
		b.owner_node = from
		b.damage = dmg
		b.tell_f = tell
		b.active_f = active
		b.knock = Vector2(float(cut_dir) * 200.0, -120.0)
		FxSpawner.fx_root(tree).add_child(b)
		b.global_position = at.round()
		return b

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)
		z_index = -2  # behind him (Run 14): a tell never covers the hero

	func cut_rect() -> Rect2:
		var k: float = clampf(float(age - tell_f + 1) / float(maxi(1, active_f)), 0.0, 1.0)
		var len: float = float(w) * k
		var x0: float = global_position.x if dir > 0 else global_position.x + float(w) - len
		return Rect2(x0, global_position.y - float(h) * 0.5, len, float(h))

	func _physics_process(_delta: float) -> void:
		if not is_instance_valid(owner_node):
			queue_free()
			return
		age += 1
		queue_redraw()
		if age >= tell_f and age < tell_f + active_f:
			if DesireHazards.hit_hero(get_tree(), cut_rect(), owner_node, damage, global_position + Vector2(float(w if dir < 0 else 0), 0.0), knock, _marked):
				hits += 1
		if age >= tell_f + active_f + 6:
			queue_free()

	func despawn() -> void:
		queue_free()

	## Run 14 (lead, critic: "a flat red slab covering his whole body"): a drawn tell, behind him. The tell is a thin dithered red line at the band's
	## middle that thickens toward the strike, with sparse marks at the band's top and bottom so its height still reads; the cut is a tapered blade
	## of light with an ivory crescent at its head, never a filled block.
	func _draw() -> void:
		var top: int = -h / 2
		if age < tell_f:
			return  # Run 15 A (DESIRE_FIGHT.md section 7; critic B1: "a red dotted line across the deck at knee height"): no screen line; her drawn wing is the tell
		var r: Rect2 = cut_rect()
		var lx: int = int(r.position.x - global_position.x)
		var len: int = int(r.size.x)
		var head: int = lx + len if dir > 0 else lx
		for x: int in range(lx, lx + len, 1):  # the blade: thick at the head, a thread at the tail
			var d: int = absi(x - head)
			var half: int = clampi(10 - d / 14, 1, 10)
			draw_rect(Rect2(x, -1, 1, 2), DesireFinaleHazards.RED_HI)
			if x % 2 == 0:
				draw_rect(Rect2(x, -half, 1, half * 2), DesireFinaleHazards.RED)
		for y: int in range(top, top + h, 1):  # the crescent at its head
			var u: float = float(y - top) / float(h) * 2.0 - 1.0
			var bulge: int = int((1.0 - u * u) * 9.0)
			draw_rect(Rect2(head + (bulge - 3) * dir, y, 3, 1), DesireFinaleHazards.IVORY)
			if y % 2 == 0:
				draw_rect(Rect2(head + (bulge - 6) * dir, y, 2, 1), DesireFinaleHazards.RED_HI)


# ---------------------------------------------------------------------------------------------------------------------
class TellLine:
	extends Node2D
	var to: Vector2i = Vector2i.ZERO
	var life: int = 26
	var age: int = 0
	var exempt: bool = false
	var _px: Array[Vector2i] = []

	func beat_live() -> bool:
		return false  # a line only warns: it cannot hurt

	static func spawn(tree: SceneTree, a: Vector2, b: Vector2, frames: int) -> TellLine:
		var l: TellLine = TellLine.new()
		l.life = frames
		l.to = Vector2i((b - a).round())
		FxSpawner.fx_root(tree).add_child(l)
		l.global_position = a.round()
		return l

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)
		var steps: int = maxi(absi(to.x), absi(to.y))
		for i: int in range(0, steps + 1, 2):
			_px.append(Vector2i(Vector2(to) * float(i) / float(maxi(1, steps))))

	func _physics_process(_delta: float) -> void:
		age += 1
		if age % 3 == 0:
			queue_redraw()
		if age >= life:
			queue_free()

	func despawn() -> void:
		queue_free()

	func _draw() -> void:
		var flick: bool = (age / 3) % 2 == 0
		for i: int in _px.size():
			draw_rect(Rect2(Vector2(_px[i]), Vector2.ONE * 2.0), DesireFinaleHazards.RED_HI if (i % 2 == 0) == flick else DesireFinaleHazards.RED)


# ---------------------------------------------------------------------------------------------------------------------
## Run 15 A (DESIRE_FIGHT.md section 7): where a blow from off screen will land, as a thin mark ON THE FLOOR only (her width, 1 px, a darker
## pixel under it), never a line through the air or through him. It grows from the middle out over its life and does no damage.
class FloorMark:
	extends Node2D
	var half: int = 24
	var life: int = 20
	var age: int = 0
	var exempt: bool = false

	func beat_live() -> bool:
		return false

	static func spawn(tree: SceneTree, at: Vector2, half_w: int, frames: int) -> FloorMark:
		var m: FloorMark = FloorMark.new()
		m.half = half_w
		m.life = frames
		FxSpawner.fx_root(tree).add_child(m)
		m.global_position = at.round()
		return m

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)
		z_index = -2  # behind him

	func _physics_process(_delta: float) -> void:
		age += 1
		queue_redraw()
		if age >= life:
			queue_free()

	func despawn() -> void:
		queue_free()

	func _draw() -> void:
		var k: float = clampf(float(age + 6) / 10.0, 0.5, 1.0)  # at its full width within 4 ticks (it grew over its whole life: the critic saw it for about 5 ticks)
		var hw: int = int(float(half) * k)
		var flick: bool = (age / 3) % 2 == 0
		# Run 16 A: 2 px of crimson-magenta (a 1 px line was hard to see on the dark deck). Run 18 A (brief: no end bars): no white ticks at the
		# ends; a short glow rises off it and fades upward instead, thinner toward its ends
		var col: Color = DesireFinale.DANGER if flick else DesireFinaleHazards.RED_HI
		draw_rect(Rect2(-hw, -2, hw * 2, 2), col)
		draw_rect(Rect2(-hw + 2, 0, maxi(0, hw * 2 - 4), 1), DesireFinaleHazards.RED_LO)
		for x: int in range(-hw, hw, 2):
			var edge: float = 1.0 - absf(float(x) + 1.0) / float(maxi(1, hw))
			var up: int = int(2.0 + 7.0 * edge * (0.6 + 0.4 * float((absi(x * 7 + age / 4 * 13)) % 5) / 4.0))
			draw_texture_rect(DangerMark.tile(3), Rect2(x, -2 - up, 2, up), true)


# ---------------------------------------------------------------------------------------------------------------------
class Lance:
	extends Node2D
	var half: int = 18
	var height: int = 360
	var tell_f: int = 40
	var active_f: int = 14
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var hits: int = 0
	var exempt: bool = false
	var _marked: Array[Hurtbox] = []

	static func spawn(tree: SceneTree, top: Vector2, h: int, half_w: int, from: Node, dmg: int, tell: int, active: int) -> Lance:
		var l: Lance = Lance.new()
		l.height = h
		l.half = half_w
		l.owner_node = from
		l.damage = dmg
		l.tell_f = tell
		l.active_f = active
		FxSpawner.fx_root(tree).add_child(l)
		l.global_position = top.round()
		return l

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)

	func rect() -> Rect2:
		return Rect2(global_position.x - float(half), global_position.y, float(half) * 2.0, float(height))

	## The picked column (data/fx_picks.json row 66), tiled upward to the top of the box: never scaled.
	func _tile_fx() -> void:
		if not FxSpawner.has_fx(&"finale_sky_lance") or not F2Tunables.get_b(&"finale_lance_sheet", false):
			return
		var step: int = int((FxSpawner.fx_entry(&"finale_sky_lance").get("size", [36, 74]) as Array)[1]) - 8
		for y: int in range(height, 0, -step):
			FxSpawner.spawn_in(get_tree(), &"finale_sky_lance", global_position + Vector2(0.0, float(y)), 1, 0.0)

	func _physics_process(_delta: float) -> void:
		if not is_instance_valid(owner_node):
			queue_free()
			return
		age += 1
		queue_redraw()
		if age == tell_f:
			Events.camera_shake.emit(2, 8)
			_tile_fx()
		if age >= tell_f and age < tell_f + active_f:
			if DesireHazards.hit_hero(get_tree(), rect(), owner_node, damage, global_position, Vector2(0.0, 140.0), _marked):
				hits += 1
		if age >= tell_f + active_f + 4:
			queue_free()

	func despawn() -> void:
		queue_free()

	func _draw() -> void:
		if age < tell_f:
			var k: float = float(age) / float(maxi(1, tell_f))
			var rx: int = int(lerpf(float(half) + 10.0, float(half) - 2.0, k))
			var flick: bool = (age / 3) % 2 == 0
			var col: Color = DesireFinaleHazards.RED_HI if flick else DesireFinaleHazards.RED
			# Run 18 A (brief: never a box, no end bars): a column of falling light, three thin streaks that fall faster as it comes
			for ln: int in 3:
				var lx: int = (ln - 1) * maxi(2, rx - 3)
				var y: int = (age * (4 + ln) + ln * 37) % maxi(1, height)
				var tail: int = mini(8 + int(k * 10.0), y)
				draw_rect(Rect2(lx, y - tail, 1, tail), DesireFinaleHazards.RED)
				draw_rect(Rect2(lx, y, 1, 3), col)
			return
		if FxSpawner.has_fx(&"finale_sky_lance") and F2Tunables.get_b(&"finale_lance_sheet", false):
			return  # the tiled sheets are the column (Run 14's look, F2 FINALE > LANCE SHEET)
		# Run 15 A (DESIRE_FIGHT.md section 6; critic: "he is lost inside the red lance beam"): a hollow column. Two solid edges and an ivory
		# core line; between them only a sparse dither, so he stays readable inside it.
		draw_rect(Rect2(-half, 0, 3, height), DesireFinaleHazards.RED_HI)
		draw_rect(Rect2(half - 3, 0, 3, height), DesireFinaleHazards.RED_HI)
		draw_rect(Rect2(-half + 3, 0, 1, height), DesireFinaleHazards.IVORY)
		draw_rect(Rect2(half - 4, 0, 1, height), DesireFinaleHazards.IVORY)
		var sh: int = (age / 2) % 4
		for y: int in range(sh, height, 4):
			for x: int in range(-half + 6 + posmod(y / 4, 2) * 3, half - 5, 6):
				draw_rect(Rect2(x, y, 1, 1), DesireFinaleHazards.RED)


# ---------------------------------------------------------------------------------------------------------------------
class Thrown:
	extends Node2D
	var piece: FallDebris = null
	var damage: int = 1
	var owner_node: Node = null
	var hits: int = 0
	var exempt: bool = false
	var dir: int = 1
	var _marked: Array[Hurtbox] = []

	static func spawn(tree: SceneTree, p: FallDebris, from: Node, dmg: int, knock_dir: int) -> Thrown:
		var t: Thrown = Thrown.new()
		t.piece = p
		t.owner_node = from
		t.damage = dmg
		t.dir = knock_dir
		FxSpawner.fx_root(tree).add_child(t)
		return t

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)

	func _physics_process(_delta: float) -> void:
		if not is_instance_valid(owner_node) or not is_instance_valid(piece) or piece.thrown_f <= 0:
			queue_free()
			return
		var r: Rect2 = Rect2(piece.global_position, Vector2(piece.size))
		if DesireHazards.hit_hero(get_tree(), r.grow(2.0), owner_node, damage, r.get_center(), Vector2(float(dir) * 180.0, -100.0), _marked):
			hits += 1

	func despawn() -> void:
		queue_free()  # the piece itself stays: it is a foothold now


# ---------------------------------------------------------------------------------------------------------------------
class Shard:
	extends DesireHazards.Feather
	const ORBIT_TINT: Color = Color(1.7, 0.36, 0.8, 1.0)  ## crimson-magenta over the gold art while it circles
	var orbiting: bool = true
	var orbit_px: float = 34.0
	var orbit_a: float = 0.0
	var launch_speed: float = 3.5

	static func make(tree: SceneTree, from: Node, angle: float, radius: float, speed: float, life_f: int, dmg: int, reflect_dmg: int) -> Shard:
		var s: Shard = Shard.new()
		s.owner_node = from
		s.orbit_a = angle
		s.orbit_px = radius
		s.launch_speed = speed
		s.life = life_f
		s.damage = dmg
		s.reflect_damage = reflect_dmg
		s.reflect_speed = 8.0
		s.half = Vector2(6.0, 6.0)
		s.data = DesireMoves.build(&"shard_ring")
		s.data.id = &"desire_shard"
		s.data.damage = dmg
		s.data.hit_rects = [] as Array[Rect2]
		FxSpawner.fx_root(tree).add_child(s)
		s._orbit()
		return s

	func _set_art() -> void:
		queue_redraw()  # a drawn piece until the shard art arrives

	func _orbit() -> void:
		if not is_instance_valid(owner_node):
			return
		var c: Vector2 = (owner_node as Node2D).global_position + Vector2(0.0, -44.0)
		_pos = c + Vector2(cos(orbit_a), sin(orbit_a)) * orbit_px
		global_position = _pos.round()

	func launch(to: Vector2) -> void:
		orbiting = false
		age = 0
		var d: Vector2 = to - _pos
		vel = d.normalized() * launch_speed if d.length() > 1.0 else Vector2.RIGHT * launch_speed
		dir = 1 if vel.x >= 0.0 else -1
		queue_redraw()

	func _physics_process(delta: float) -> void:
		if orbiting:
			if not is_instance_valid(owner_node):
				despawn()
				return
			# Run 17 A (lane B, walk_pre8 strip 10: a ring of gold diamonds round its body through a BREAK): a ring whose move was cut short
			# (a break, a stagger, the phase's end) goes with it; it never hangs round its body
			if owner_node.get(&"move_id") != null and StringName(String(owner_node.get(&"move_id"))) != &"shards":
				despawn()
				return
			if is_instance_valid(sprite) and sprite.self_modulate != DesireFall.SHARD_GLINT:
				sprite.self_modulate = ORBIT_TINT  # the shard art is gold: tinted crimson while it circles (gold is its parry, once it flies)
			orbit_a += 0.12
			_orbit()
			return
		super(delta)

	func _draw() -> void:
		var hi: Color = DesireFinaleHazards.IVORY if reflected else DesireFinaleHazards.GOLD_HI
		var mid: Color = DesireFinaleHazards.IVORY if reflected else DesireFinaleHazards.GOLD
		var lo: Color = DesireFinaleHazards.GOLD_HI if reflected else DesireFinaleHazards.GOLD_LO
		if orbiting and not reflected:  # Run 17 A (the B1 critic: a gold ring round it in every Fall still): gold means parry, and a shard circling it
			hi = DesireFinaleHazards.RED_HI  # cannot be parried yet: crimson danger while it circles, gold once it flies (its parry window)
			mid = DesireFinaleHazards.RED
			lo = DesireFinaleHazards.RED_LO
		for y: int in range(-6, 7):
			var hw: int = 3 - absi(y) / 2
			for x: int in range(-hw, hw + 1):
				draw_rect(Rect2(x, y, 1, 1), hi if x == -hw else (lo if x == hw else mid))


## Run 18 A (GG's 06_cloister_box_mark.png: "the danger mark is a literal rectangle with a dotted fill"; brief: "never a box"): the danger
## shows at least 30 ticks before the blow, over the hitbox's footprint (`rects`, world space, the same numbers the hitbox uses), but drawn in
## the SHAPE of its attack, never as a filled or outlined box:
##   GLOW   a glow rising off the floor and fading upward (a floor blow: the Rake, the Grasp, a sweep): bright floor line, a dither that thins
##          with height to nothing at the box's top, ragged per column like heat; crimson embers rise off it (pixelfx acc_ember_boot)
##   LINE   a thin line along a lunge's path (the Snatch, the Plunge): one bright core pixel, a dim pixel each side, sparks that run along it
##   COLUMN a column of falling light (a dive, a lance, a falling shard): thin streaks that fall inside the column and a short glow where it lands
##   RING   a ring (a ring of shards, the Rose)
##   FLARE  a short flare where a projectile will appear (the Volley)
## No dotted rectangles, no end bars, no staircases of squares. Whole pixels, alpha 0 or 255, behind him. `shape_for(move)` picks the shape.
class DangerMark:
	extends Node2D
	const EMBER_FX: StringName = &"acc_ember_boot"
	const EMBER_TINT: Color = Color(1.9, 0.32, 0.78, 1.0)  ## the ember sheet (amber) multiplied to crimson-magenta, lifted so it glows
	const EMBER_EVERY: int = 7
	const GLOW: StringName = &"glow"
	const LINE: StringName = &"line"
	const COLUMN: StringName = &"column"
	const RING: StringName = &"ring"
	const FLARE: StringName = &"flare"
	const SHAPES: Array[StringName] = [&"glow", &"line", &"column", &"ring", &"flare"]
	static var _tiles: Array[ImageTexture] = []
	var rects: Array[Rect2] = []
	var shape: StringName = &"glow"
	var dir: int = 1  ## LINE: the way the blow travels along it (sparks run that way)
	var life: int = 30
	var age: int = 0
	var exempt: bool = false
	var embers: int = 0  ## tests
	var _seed: int = 0

	func beat_live() -> bool:
		return false

	static func shape_for(move: StringName) -> StringName:
		match move:
			&"lunge", &"last_gift", &"plunge", &"snatch", &"last_snatch", &"clutch", &"grab", &"swoop":
				return LINE
			&"stoop", &"lance", &"rain", &"glass", &"tempest", &"falling_star", &"hurl":
				return COLUMN
			&"shards", &"rose", &"rain_of_shards", &"shriek":
				return RING
			&"volley", &"wisps", &"spit":
				return FLARE
		return GLOW

	static func spawn(tree: SceneTree, rs: Array[Rect2], frames: int, kind: StringName = &"glow", travel_dir: int = 1) -> DangerMark:
		var m: DangerMark = DangerMark.new()
		m.life = maxi(1, frames)
		m.shape = kind if kind in SHAPES else GLOW
		m.dir = 1 if travel_dir >= 0 else -1
		m.set_rects(rs)
		FxSpawner.fx_root(tree).add_child(m)
		m.global_position = Vector2.ZERO
		return m

	static func tile(level: int) -> ImageTexture:
		if _tiles.is_empty():
			var bayer: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
			for n: int in range(0, 9):
				var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
				img.fill(Color(0.0, 0.0, 0.0, 0.0))
				for i: int in 16:
					if bayer[i] < n:
						img.set_pixel(i % 4, i / 4, DesireFinaleHazards.RED_HI)
				_tiles.append(ImageTexture.create_from_image(img))
		return _tiles[clampi(level, 0, 8)]

	func set_rects(rs: Array[Rect2]) -> void:
		rects.clear()
		for r: Rect2 in rs:
			rects.append(Rect2(r.position.round(), r.size.round()))
		queue_redraw()

	## The footprint as one box (a plunge's slanted path comes as many 4 px columns: drawn as one shape along it).
	func bounds() -> Rect2:
		if rects.is_empty():
			return Rect2()
		var b: Rect2 = rects[0]
		for r: Rect2 in rects:
			b = b.merge(r)
		return b

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)
		add_to_group(&"desire_danger_mark")
		z_index = -2  # behind him
		_seed = get_instance_id() % 997

	func _physics_process(_delta: float) -> void:
		age += 1
		queue_redraw()
		# Run 18 A (Build 2 strips at 3x: the ember sprites read as the "flame glyphs" of GG's 06_cloister_box_mark): no embers on a mark
		if age >= life:
			queue_free()

	func despawn() -> void:
		queue_free()

	func _hash(a: int, b: int) -> int:
		return absi((a * 73856093) ^ (b * 19349663) ^ (_seed * 83492791)) % 1000

	func _k() -> float:
		return clampf(float(age) / float(maxi(1, life)), 0.0, 1.0)  # how near the blow is

	func _hot() -> Color:
		var k: float = _k()
		# Run 19 A (brief: "telegraphs and danger glows pulse on the beat"): a short lift on each beat of the song (none with MUSIC SYNC off)
		var pulse: float = 0.35 * maxf(0.0, 1.0 - Music.beat_phase() * 4.0) if Music.sync_enabled() and Music.conductor_playing() else 0.0
		return DesireFinale.DANGER * Color(1.1 + k * 0.6 + pulse, 1.0 + pulse * 0.4, 1.05 + k * 0.4 + pulse, 1.0)

	func _draw() -> void:
		match shape:
			LINE:
				_draw_line()
			COLUMN:
				_draw_column()
			RING:
				_draw_ring()
			FLARE:
				_draw_flare()
			_:
				for r: Rect2 in rects:
					_draw_glow(r)

	## GLOW: per 2 px column a flame of dither that is dense at the floor and thins to nothing at a ragged height near the box's top.
	func _draw_glow(r: Rect2) -> void:
		var x0: int = int(r.position.x)
		var w: int = int(r.size.x)
		var bot: int = int(r.end.y)
		var h: int = int(r.size.y)
		if w <= 0 or h <= 0:
			return
		var left: int = life - age
		var lift: float = 1.0 + (0.5 if left <= 8 else 0.0)
		var mod: Color = Color(lift, lift * 0.85, lift, 1.0)
		var shift: int = age / 6
		for cx: int in range(x0, x0 + w, 2):
			var cw: int = mini(2, x0 + w - cx)
			var reach: int = maxi(3, int(float(h) * (0.62 + 0.38 * float(_hash(cx / 2 + shift, 5) % 100) / 100.0)))
			var bands: int = 4
			for bnd: int in bands:
				var y_hi: int = bot - 2 - int(float(reach) * float(bnd + 1) / float(bands))
				var y_lo: int = bot - 2 - int(float(reach) * float(bnd) / float(bands))
				if y_lo - y_hi <= 0:
					continue
				var lvl: int = (3 - bnd) if left > 8 else (4 - bnd)  # a glow, never a slab: at most 4 of 16 pixels lit, even at the blow
				if w < 40:
					lvl = maxi(0, lvl - 2)  # a small glow (a pane's landing spot): sparse, or the bloom makes it a block
				if lvl > 0:
					draw_texture_rect(DangerMark.tile(lvl), Rect2(cx, y_hi, cw, y_lo - y_hi), true, mod)
		draw_rect(Rect2(x0, bot - 1, w, 1), _hot() if w >= 40 or left <= 10 else DesireFinaleHazards.RED_HI)  # the floor: the brightest line (no end bars)
		draw_rect(Rect2(x0, bot - 2, w, 1), DesireFinaleHazards.RED_HI)
		for sx: int in range(x0 + (age % 6), x0 + w, 9):
			if _hash(sx, age / 3) % 3 == 0:
				draw_rect(Rect2(sx, bot - 2, 1, 1), Color(2.4, 2.2, 2.3, 1.0))

	## LINE: from the start of the path to its end at the middle height of the blow's box (a slanted path: through the middle of each step).
	func _draw_line() -> void:
		if rects.is_empty():
			return
		var pts: PackedVector2Array = PackedVector2Array()
		if rects.size() == 1:
			var r: Rect2 = rects[0]
			var cy: float = roundf(r.get_center().y)
			if r.size.y > r.size.x * 2.0:  # straight down
				pts.append(Vector2(roundf(r.get_center().x), r.position.y))
				pts.append(Vector2(roundf(r.get_center().x), r.end.y))
			elif dir > 0:
				pts.append(Vector2(r.position.x, cy))
				pts.append(Vector2(r.end.x, cy))
			else:
				pts.append(Vector2(r.end.x, cy))
				pts.append(Vector2(r.position.x, cy))
		else:
			var a: Rect2 = rects[0] if dir > 0 else rects[rects.size() - 1]
			var b: Rect2 = rects[rects.size() - 1] if dir > 0 else rects[0]
			pts.append(a.get_center().round())
			pts.append(b.get_center().round())
		var p0: Vector2 = pts[0]
		var p1: Vector2 = pts[1]
		var n: int = maxi(1, int(maxf(absf(p1.x - p0.x), absf(p1.y - p0.y))))
		var k: float = _k()
		var shown: int = int(float(n) * clampf(0.35 + k * 1.4, 0.0, 1.0))  # it draws itself out along the path, then holds
		# Run 18 A (B1 strips: a thick blooming beam read as a laser): one thin plain line, a dim dashed edge on one side, brighter only in
		# its last 10 ticks; the sparks running along it are the only HDR pixels
		var core: Color = DesireFinaleHazards.RED_HI if life - age <= 10 else Color("c42a52")
		var dim: Color = DesireFinaleHazards.RED_LO
		var steep: bool = absf(p1.y - p0.y) > absf(p1.x - p0.x)
		for i: int in shown + 1:
			var q: Vector2 = (p0 + (p1 - p0) * float(i) / float(n)).round()
			draw_rect(Rect2(q, Vector2.ONE), core)
			draw_rect(Rect2(q + (Vector2(1, 0) if steep else Vector2(0, 1)), Vector2.ONE), dim)  # Run 19 A: a solid dim edge (a dashed one read as dots)
		for j: int in 3:  # sparks run along it the way the blow will go
			var t: float = fmod(float(age) * 0.035 + float(j) / 3.0, 1.0) * float(shown) / float(n)
			var sq: Vector2 = (p0 + (p1 - p0) * t).round()
			draw_rect(Rect2(sq, Vector2.ONE), Color(2.0, 1.2, 1.7, 1.0))

	## COLUMN: thin streaks of light falling down the column (a slanted dive: down its slant), and a short glow where it lands.
	func _draw_column() -> void:
		for r: Rect2 in ([bounds()] if rects.size() > 3 else rects):
			var x0: int = int(r.position.x)
			var w: int = maxi(2, int(r.size.x))
			var top: int = int(r.position.y)
			var h: int = maxi(4, int(r.size.y))
			var hot: Color = _hot()
			var lanes: int = maxi(1, w / 9)
			for ln: int in lanes:  # long thin streaks of light falling down it, a dim tail and a 1 px head (no blobs in the air)
				var lx: int = x0 + int(float(w) * (float(ln) + 0.5) / float(lanes))
				for k2: int in 2:
					var speed: int = 5 + _hash(ln, 1 + k2) % 3
					var len_px: int = 14 + _hash(ln, 2 + k2) % 12
					var y: int = top + ((age * speed + _hash(ln, 3 + k2) + k2 * h / 2) % maxi(1, h))
					var tail: int = mini(len_px, y - top)
					if tail > 0:
						draw_rect(Rect2(lx, y - tail, 1, tail), DesireFinaleHazards.RED_LO if tail > 8 else DesireFinaleHazards.RED)
						draw_rect(Rect2(lx, y - mini(6, tail), 1, mini(6, tail)), DesireFinaleHazards.RED)
					draw_rect(Rect2(lx, y, 1, 1), Color(1.0, 0.5, 0.7, 1.0))  # a plain head (an HDR one bloomed into round blobs in the air)
			_draw_glow(Rect2(r.position.x, r.end.y - 10.0, r.size.x, 10.0))

	## RING: the rect is the ring's bounding square; a dithered circle of light that turns.
	## RING: a SOLID ring (Run 19 A, the B1 critic: "a dotted crimson ring around Desire" in r17_10): every pixel of the circle, 2 px
	## thick (crimson outside, the hot colour inside), and one bright arc running round it the way it will turn.
	func _draw_ring() -> void:
		for r: Rect2 in rects:
			var c: Vector2 = r.get_center().round()
			var rad: float = maxf(4.0, minf(r.size.x, r.size.y) * 0.5)
			var steps: int = maxi(24, int(rad * TAU * 1.5))
			var hot: Color = _hot()
			var run_at: float = fmod(float(age) * 0.06, TAU)
			for i: int in steps:
				var a: float = TAU * float(i) / float(steps)
				var q: Vector2 = (c + Vector2(cos(a), sin(a)) * rad).round()
				var q2: Vector2 = (c + Vector2(cos(a), sin(a)) * (rad - 1.0)).round()
				draw_rect(Rect2(q, Vector2.ONE), DesireFinaleHazards.RED)
				var lit: bool = absf(wrapf(a - run_at, -PI, PI)) < 0.6
				draw_rect(Rect2(q2, Vector2.ONE), Color(2.2, 1.6, 2.0, 1.0) if lit else hot)

	## FLARE: a short four-point flare at each spot a projectile will appear, growing toward its release.
	func _draw_flare() -> void:
		var k: float = _k()
		for r: Rect2 in rects:
			var c: Vector2 = r.get_center().round()
			var arm: int = 1 + int(k * 4.0) + ((age / 3) % 2)
			var hot: Color = _hot()
			draw_rect(Rect2(c + Vector2(-1, -1), Vector2(3, 3)), Color(2.4, 2.1, 2.3, 1.0))
			draw_rect(Rect2(c + Vector2(-arm, 0), Vector2(arm * 2 + 1, 1)), hot)
			draw_rect(Rect2(c + Vector2(0, -arm), Vector2(1, arm * 2 + 1)), hot)
