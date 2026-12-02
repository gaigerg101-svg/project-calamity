class_name LockTrunk
extends Node2D
## Run 45 W (GG 22 Nov: "I actually am a big fan of those trees coming up on the side ... the sprite needs to look better because a lot of it looks a little clunky and weird ... for that case maybe make
## it like a brown smoky or a dirt color"; the lead 14:50: "the Run 44 mossy twisted trunk is the better drawing ... keep it, and a second copy rising 5-8 ticks later, so it is 2 trunks closing in, + your new
## smoke / clods"): the look of an arena lock's barrier.
##   * TWO trunks, both the Run 44 root column (art/arenas/forest/deep/root_gate_tall.png: the mossy twisted trunk GG liked): the lead stands left and leaves the ground first, the second (the same drawing
##     mirrored, 90 % as tall so its top is a broken stump, a little in front) comes up 6 ticks later on the right, so the barrier reads as two trunks closing in. Each is drawn from the floor up to its own
##     `px` (the lowest rows of the drawing first: it grows out of the ground, tip last, and sinks back the same way);
##   * the dirt: the pixelfx dirt explosion (art/fx/r45w/dirt_lock.png: ordered-dither alpha, soil ramp, tools/r45w/dirt_strip.py, 16 frames, no ring) at each foot as it breaks the ground, then a LOW code-made
##     billow (LowDust: dithered soil discs that drift outward along the ground, never above ~30 px) and clods that fall with gravity, all gone by LowDust.END_F (46 ticks);
##   * a heavy camera shake at the rise (Juice.shake(&"heavy")), a light one at the sink.
## The node's origin is the FLOOR under the barrier's middle. RootGate (the Deep's arena gates) owns one when F2 WORLD > R45 ARENA LOCKS is ON.

const ROW: StringName = &"r45w_locks"
const DEFAULT_ON: bool = true  ## ON since the lead's look (14:50 verdict: twin mossy trunks + the low billow); MIGRATIONS[7] carries it to saved settings
const TEX_PATH: String = "res://art/arenas/forest/deep/root_gate_tall.png"
const IDS: Array[StringName] = [&"lead", &"follower"]
const X_OFFS: Array[float] = [-10.0, 11.0]  ## the trunks' bodies are ~50 px wide: together about the collider's 48 px plus the overlap
const HEIGHTS: Array[float] = [1.0, 0.9]  ## each trunk's share of the barrier's height (the follower's top is cut: a broken stump)
const DELAY_F: Array[int] = [0, 6]  ## the lead leaves the ground first, the other follows
const SINK_DELAY_F: Array[int] = [6, 0]  ## and they sink in the opposite order
const EASE_P: Array[float] = [2.0, 2.6]
const ORDER: Array[int] = [1, 0]  ## draw order, back to front: the lead stands in front
const RISE_F: int = 30  ## ticks one trunk takes to grow out of the floor (the telegraph: >= 20, nothing hurts him meanwhile)
const END_F: int = 36  ## the follower is up (RISE_F + its delay)
const SINK_F: int = 30
const SINK_END_F: int = 36
const DIRT_PATH: String = "res://art/fx/r45w/dirt_lock.png"
const DIRT_JSON: String = "res://art/fx/r45w/dirt_lock.json"
const SOIL: Array[Color] = [Color("#2e1c17"), Color("#4a2e22"), Color("#6b4230"), Color("#8f6a46"), Color("#b8905f"), Color("#d9bb8a")]
const ICE: Array[Color] = [Color("#222b54"), Color("#4a577f"), Color("#98a0c4"), Color("#c3c9e2"), Color("#e6eaf6"), Color("#f4f6fb")]  ## the Snow gate's dust and ice chips: the belltower ramp (same index meaning as SOIL: 1 shadow, 2 body, 3 lit, 4 highlight)
const PALS: Array = [SOIL, ICE]  ## palette id 0 = soil (the Forest), 1 = ice (the Snow)
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _dirt_frames: SpriteFrames = null
static var _dirt_cell: Vector2i = Vector2i.ZERO
static var _dirt_pivot: Vector2i = Vector2i.ZERO
static var _discs: Dictionary = {}
static var _tex_lead: Texture2D = null
static var _tex_follow: Texture2D = null  ## the same drawing mirrored (whole pixels, built once)

var full_h: float = 270.0
var shown: float = 0.0  ## px of the LEAD trunk drawn, from the floor up
var _px: Array[float] = [0.0, 0.0]


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R45 ARENA LOCKS",
		"ON (Run 45, GG 22 Nov: \"those trees coming up on the side ... the sprite looks clunky ... make the smoke brown, a dirt color\"): an arena's gates are two mossy trunks (the Run 44 drawing, the second mirrored) that grow up out of the floor, the second 6 ticks after the first, with a burst of brown dirt at each foot, a low billow and falling clods, a heavy camera shake as they rise, a smaller burst and a light shake as they sink. OFF: Run 44 (the old root column and the dust puffs)", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, DEFAULT_ON)


static func _textures() -> void:
	if _tex_lead != null:
		return
	_tex_lead = load(TEX_PATH) as Texture2D
	var img: Image = _tex_lead.get_image()
	img.flip_x()
	_tex_follow = ImageTexture.create_from_image(img)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1
	_textures()


## Both trunks drawn up to `px` of the barrier's height (their own shares); 0 = none, full_h = all up.
func set_shown(px: float) -> void:
	for i: int in IDS.size():
		_px[i] = minf(full_h * HEIGHTS[i], roundf(clampf(px, 0.0, full_h) * HEIGHTS[i]))
	_after_px()


## The staggered rise / sink: `age_f` ticks since the gate started closing (rising) or opening (sinking).
func set_age(age_f: int, rising: bool) -> void:
	for i: int in IDS.size():
		var th: float = full_h * HEIGHTS[i]
		if rising:
			var k: float = clampf(float(age_f - DELAY_F[i]) / float(RISE_F), 0.0, 1.0)
			_px[i] = roundf(th * (1.0 - pow(1.0 - k, EASE_P[i])))  # eases out: it leaps, then settles
		else:
			var k2: float = clampf(float(age_f - SINK_DELAY_F[i]) / float(SINK_F), 0.0, 1.0)
			_px[i] = roundf(th * (1.0 - k2))
	_after_px()


func _after_px() -> void:
	shown = _px[0]
	queue_redraw()


func px_of(i: int) -> float:
	return _px[i]


func _draw() -> void:
	if _tex_lead == null:
		return
	for i: int in ORDER:
		var vis: float = _px[i]
		if vis <= 0.0:
			continue
		var tex: Texture2D = _tex_lead if i == 0 else _tex_follow
		var h: float = float(tex.get_height())
		var rows: float = minf(h, roundf(vis / full_h * h))  # the drawing's lowest `rows` rows stand on the floor; the foot sits 4 px under it as the old column did
		var w: float = float(tex.get_width())
		draw_texture_rect_region(tex, Rect2(Vector2(X_OFFS[i] - w * 0.5, 4.0 - rows), Vector2(w, rows)), Rect2(0.0, h - rows, w, rows))


# ------------------------------------------------------------------ the dirt
static func dirt_frames() -> SpriteFrames:
	if _dirt_frames != null:
		return _dirt_frames
	_dirt_frames = SpriteFrames.new()
	_dirt_frames.add_animation(&"burst")
	_dirt_frames.set_animation_loop(&"burst", false)
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIRT_JSON))
	var tex: Texture2D = load(DIRT_PATH) as Texture2D
	if not info is Dictionary or tex == null:
		return _dirt_frames
	var cell: Array = (info as Dictionary)["cell"] as Array
	_dirt_cell = Vector2i(int(cell[0]), int(cell[1]))
	var pv: Array = (info as Dictionary)["pivot"] as Array
	_dirt_pivot = Vector2i(int(pv[0]), int(pv[1]))
	_dirt_frames.set_animation_speed(&"burst", float((info as Dictionary).get("fps", 30)))
	for n: int in int((info as Dictionary)["frames"]):
		var a: AtlasTexture = AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(float(n * _dirt_cell.x), 0.0, float(_dirt_cell.x), float(_dirt_cell.y))
		_dirt_frames.add_frame(&"burst", a)
	return _dirt_frames


## One dirt burst whose ground line is at world `at` (whole pixels, no scale), one shot, then it frees itself. `delay_f` ticks of waiting first. Returns the node.
static func dirt(parent: Node, at: Vector2, delay_f: int = 0) -> AnimatedSprite2D:
	var sf: SpriteFrames = dirt_frames()
	if sf.get_frame_count(&"burst") == 0:
		return null
	var s: AnimatedSprite2D = AnimatedSprite2D.new()
	s.name = "LockDirt"
	s.add_to_group(&"lock_dirt")
	s.sprite_frames = sf
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = 3
	s.position = (at - Vector2(_dirt_pivot)).round()
	s.animation_finished.connect(s.queue_free)
	parent.add_child(s)
	if delay_f > 0:
		s.visible = false
		var tmr: SceneTreeTimer = s.get_tree().create_timer(float(delay_f) / 60.0, true, true)
		tmr.timeout.connect(func() -> void:
			if is_instance_valid(s):
				s.visible = true
				s.play(&"burst"))
	else:
		s.play(&"burst")
	return s


## The whole dirt show of one rise (or, `sinking`, the smaller one of a sink): the pixelfx burst at each foot as that trunk breaks the ground (a sink: the two outer feet only) and the low billow + clods.
static func puff(host: Node, at: Vector2, sinking: bool) -> void:
	var feet: Array[Vector2] = []
	var delays: Array[int] = []
	for i: int in IDS.size():
		if sinking and i == 0:
			continue  # the smaller burst: the lead's foot stays quiet
		var d: int = SINK_DELAY_F[i] if sinking else DELAY_F[i]
		feet.append(Vector2(X_OFFS[i], 0.0))
		delays.append(d)
		dirt(host, at + Vector2(X_OFFS[i], 0.0), d)
	var low: LowDust = LowDust.new()
	low.name = "LowDust"
	low.position = at
	low.setup(feet, delays, 0.6 if sinking else 1.0, hash(Vector2i(at)))
	host.add_child(low)


## A soil disc (radius `r` px) dithered to density level d (0..7) with the 4x4 ordered Bayer pattern: whole pixels, alpha 0 / 255, light from the upper left, cached.
static func disc(r: int, d: int, pal: int = 0) -> ImageTexture:
	var key: int = pal * 100000 + r * 16 + d
	var colours: Array = PALS[pal] as Array
	if _discs.has(key):
		return _discs[key] as ImageTexture
	var n: int = 2 * r + 1
	var img: Image = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var dens: float = (float(d) + 0.5) / 8.0
	for y: int in n:
		for x: int in n:
			var dx: float = float(x - r)
			var dy: float = float(y - r)
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > float(r) + 0.2:
				continue
			var edge: float = clampf((float(r) - dist) / 3.0 + 0.45, 0.0, 1.0)
			var thr: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			if thr >= dens * edge:
				continue
			var lit: float = -0.55 * dy / float(r) - 0.25 * dx / float(r)
			var ci: int = 2 + (1 if lit > 0.28 else 0) - (1 if lit < -0.3 else 0)
			img.set_pixel(x, y, colours[ci] as Color)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_discs[key] = tex
	return tex


## One tick of a falling clod {x, y, vx, vy, w, start}: gravity, the floor (y = 0) with one small bounce, then it sits.
static func step_clod(c: Dictionary) -> void:
	c["vy"] = float(c["vy"]) + CLOD_G
	c["x"] = float(c["x"]) + float(c["vx"])
	c["y"] = float(c["y"]) + float(c["vy"])
	if float(c["y"]) >= 0.0:
		c["y"] = 0.0
		if float(c["vy"]) > 1.2:
			c["vy"] = -float(c["vy"]) * 0.3
			c["vx"] = float(c["vx"]) * 0.6
		else:
			c["vy"] = 0.0
			c["vx"] = 0.0


const CLOD_G: float = 0.22


## The low billow and the falling clods of one burst. A node at the ground line under the gate's middle; frees itself at END_F ticks after its last foot starts.
class LowDust extends Node2D:
	const END_F: int = 46  ## "mostly gone by ~45 ticks" (the lead): the last puff and the last clod end here
	const PUFF_LIFE_MIN: int = 30
	const PUFF_LIFE_MAX: int = 44
	const CLOD_LIFE: int = 40
	var _t: int = 0
	var puffs: Array[Dictionary] = []
	var clods: Array[Dictionary] = []
	var _end: int = END_F

	var pal_id: int = 0  ## 0 soil, 1 ice
	var _pal: Array = LockTrunk.SOIL

	func setup(feet: Array[Vector2], delays: Array[int], strength: float, seed_v: int, pal: int = 0) -> void:
		pal_id = pal
		_pal = LockTrunk.PALS[pal] as Array
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_v
		add_to_group(&"lock_dust")
		z_index = 3
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for n: int in feet.size():
			var fx: float = feet[n].x
			var st: int = delays[n]
			_end = maxi(_end, st + END_F)
			var np: int = 7 if strength >= 1.4 else (4 if strength >= 1.0 else 2)  # the Snow gate asks for 1.4: more, bigger puffs
			for k: int in np:
				var side: float = -1.0 if k % 2 == 0 else 1.0
				puffs.append({
					"x": fx + side * rng.randf_range(2.0, 12.0), "y": -rng.randf_range(2.0, 6.0),
					"vx": side * rng.randf_range(0.5, 1.2) + (0.35 if fx > 0.0 else -0.35 if fx < 0.0 else 0.0), "vy": -rng.randf_range(0.12, 0.34),
					"r0": rng.randi_range(3, 5), "r1": rng.randi_range(11, 16) if strength >= 1.4 else (rng.randi_range(8, 12) if strength >= 1.0 else rng.randi_range(6, 9)),
					"life": rng.randi_range(PUFF_LIFE_MIN, PUFF_LIFE_MAX), "start": st + k})
			var nc: int = 9 if strength >= 1.4 else (6 if strength >= 1.0 else 3)
			for k2: int in nc:
				clods.append({
					"x": fx + rng.randf_range(-8.0, 8.0), "y": -rng.randf_range(2.0, 8.0),
					"vx": rng.randf_range(-1.7, 1.7), "vy": -rng.randf_range(1.9, 3.6),
					"w": rng.randi_range(2, 3), "start": st})

	func _physics_process(_d: float) -> void:
		_t += 1
		for p: Dictionary in puffs:
			if _t > int(p["start"]) and _t <= int(p["start"]) + int(p["life"]):
				p["x"] = float(p["x"]) + float(p["vx"])
				p["y"] = float(p["y"]) + float(p["vy"])
				p["vx"] = float(p["vx"]) * 0.94
				p["vy"] = float(p["vy"]) * 0.93  # it drifts up a few px and stops: low
		for c: Dictionary in clods:
			if _t > int(c["start"]):
				LockTrunk.step_clod(c)
		queue_redraw()
		if _t >= _end:
			queue_free()

	func _draw() -> void:
		for p: Dictionary in puffs:
			var age: int = _t - int(p["start"])
			var life: int = int(p["life"])
			if age <= 0 or age > life:
				continue
			var k: float = float(age) / float(life)
			var r: int = int(roundf(lerpf(float(int(p["r0"])), float(int(p["r1"])), sqrt(k))))
			var d: int = clampi(int(floorf(7.99 * pow(1.0 - k, 0.9))), 0, 7)
			draw_texture(LockTrunk.disc(r, d, pal_id), Vector2(roundf(float(p["x"])) - float(r), roundf(float(p["y"])) - float(r)))
		for c: Dictionary in clods:
			var age2: int = _t - int(c["start"])
			if age2 <= 0 or age2 > CLOD_LIFE:
				continue
			var w: int = int(c["w"])
			if age2 > CLOD_LIFE - 8:
				w = maxi(1, w - 1 - int(float(age2 - (CLOD_LIFE - 8)) / 4.0))  # it shrinks away at the end, whole pixels
			var px: float = roundf(float(c["x"]))
			var py: float = roundf(float(c["y"])) - float(w)
			draw_rect(Rect2(px, py, float(w), float(w)), _pal[2] as Color)
			draw_rect(Rect2(px, py, 1.0, 1.0), _pal[4] as Color)
			if w >= 3:
				draw_rect(Rect2(px + 1.0, py + 2.0, 2.0, 1.0), _pal[1] as Color)
