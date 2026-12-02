class_name RainWeather
extends Node
## The weather of the rain room (Night 02 B1b). Add one under the room, set `light`, `sky`, `rect` before it enters the tree.
##   RAIN     two layers of pixelfx rain tiles (world_rain_far_N behind the world, world_rain_near_N in front of it), each tile a
##            128 x 320 sheet of streaks that falls once in 2/3 s. The tiles sit side by side on different frames and a second row
##            continues every streak below the first (see tools/pixelfx/src/fx/calamity/world_rain.js). Three pre-rendered leans
##            (N = 0, 1, 2) and flip_h for the other wind: nothing is ever rotated or scaled.
##   WIND     a number in -1..1 (auto: a few slow sines, or fixed from F2). Negative blows left. It picks the lean and the mirror
##            of the rain, and it pushes the leaves (pixelfx world_leaf_* sprites, drifting on a screen canvas).
##   SPLASH   where a drop really lands: every tick some random x across the screen gets a physics ray from the top of the room down;
##            the first floor, platform or hero it hits gets a world_splash_s/l crown at the hit point. Rain that has nothing
##            under it makes none.
##   PUDDLES  PuddleRipples draws the strips and rings; WetFloor mirrors the scene into the stone under them.
##   STORM    lightning on a random clock: LightRoom.flash lights the whole room and the characters' rim for 2 frames, the sky swaps to
##            its lit picture and a pixelfx bolt cracks down, the near rain flashes, the camera shudders.
##   CLIP     (B4) rain stops at the first floor: when the room loads, one physics ray per world column finds the first solid tile or plank
##            under the ceiling; game/shaders/rain_clip.gdshader discards rain at and below that row, so a streak ends where its splash
##            is and nothing falls through stone or a platform. Walls are cut away entirely.
## Every number is an F2 row in the WEATHER tab (register_f2), read live.

const TAB: String = "WEATHER"
const HERO_CLEAR_OFFSET: Vector2 = Vector2(0.0, -24.0)  ## Run 11 E-2: the middle of his 48 px body
const HERO_CLEAR_R: Vector2 = Vector2(20.0, 32.0)        ## the rain-free ellipse round him (then a dithered edge)
const NEAR_CAP: float = 0.72  ## Run 10 E-4: the near rain's brightest streak stays under the hero's rim (#b5b4d0)
const TILE_W: int = 128
const TILE_H: int = 320
const LEANS: Array[float] = [-0.125, -0.25, -0.5]  ## dx per dy of the three pre-rendered rains (negative: falling to the left)
const COLS: Array[int] = [-3, 8]  ## tile columns from .. to (exclusive), enough for the widest row shift
const RAY_MASK: int = Actor.L_WORLD | Actor.L_ONEWAY | Actor.L_HERO
const LEAF_IDS: Array[StringName] = [&"world_leaf_rust", &"world_leaf_straw", &"world_leaf_wine"]
const SPLASH_IDS: Array[StringName] = [&"world_splash_s", &"world_splash_l"]
const FLASH_F: int = 2  ## frames the whole room is lit
const CLIP_SHADER: String = "res://game/shaders/rain_clip.gdshader"
const CLIP_MASK: int = Actor.L_WORLD | Actor.L_ONEWAY  ## what stops rain (not the hero)
const CLIP_BUILD_TICK: int = 3  ## the physics tick at which the column rays are cast (the room's tiles are in the space by then)

@export var rect: Rect2 = Rect2(0, 0, 640, 368)  ## the room (rays start under its ceiling)
@export var rain_top_y: float = 20.0
var light: LightRoom = null
var sky: StormSky = null

var wind: float = 0.0
var lean: int = 0
var flipped: bool = false
var tiles: Array[Dictionary] = []  ## {sprite, kind, row, col}
var rain_far: CanvasLayer = null
var rain_near: CanvasLayer = null
var leaf_layer: CanvasLayer = null
var leaves: Array[Dictionary] = []  ## {sprite, pos, ph, v, id}
var splashes_made: int = 0
var rays_missed: int = 0
var strikes: int = 0
var flash_left: int = 0
var next_strike_f: int = 0
var clip_ys: PackedInt32Array = PackedInt32Array()  ## per world column: the y of the first floor under the ceiling (0 = a wall, room bottom = open)
var clip_mat: ShaderMaterial = null

var _t: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _acc: float = 0.0


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"weather_rain_bright", "RAIN BRIGHTNESS", "how bright the rain streaks are (1 = as drawn)", 0.3, 1.6, 0.1, 1.0)
	F2Tunables.add_toggle(TAB, &"weather_wind_auto", "AUTO WIND", "the wind gusts by itself (off: the WIND row below)", true)
	F2Tunables.add_number(TAB, &"weather_wind", "WIND", "fixed wind when AUTO WIND is off: negative blows left, 0 is calm", -1.0, 1.0, 0.1, 0.0)
	F2Tunables.add_number(TAB, &"weather_gust_rate", "GUST SPEED", "how fast the automatic wind changes (1 = slow swells)", 0.2, 4.0, 0.2, 1.0)
	F2Tunables.add_number(TAB, &"weather_splash_rate", "SPLASHES", "drops landing on floors and platforms per second", 0.0, 90.0, 5.0, 30.0)
	F2Tunables.add_number(TAB, &"weather_ripple_rate", "PUDDLE RINGS", "rings on the puddles per second", 0.0, 40.0, 1.0, 10.0)
	F2Tunables.add_number(TAB, &"weather_reflect", "REFLECTION", "how strong the mirror is in the puddles", 0.0, 1.0, 0.05, 0.7)
	F2Tunables.add_number(TAB, &"weather_damp", "DAMP FLOOR", "how much of the dry floor still mirrors a little", 0.0, 0.6, 0.02, 0.22)
	F2Tunables.add_number(TAB, &"weather_ripple_px", "RIPPLE SHIFT", "the widest sideways shift of the mirror (pixels)", 0.0, 4.0, 1.0, 2.0)
	F2Tunables.add_toggle(TAB, &"weather_lightning", "LIGHTNING", "flashes that light the whole room for 2 frames", true)
	F2Tunables.add_number(TAB, &"weather_flash_min_s", "FLASH GAP MIN", "shortest time between two flashes (seconds)", 2.0, 30.0, 1.0, 5.0)
	F2Tunables.add_number(TAB, &"weather_flash_max_s", "FLASH GAP MAX", "longest time between two flashes (seconds)", 3.0, 60.0, 1.0, 12.0)
	F2Tunables.add_number(TAB, &"weather_flash_power", "FLASH POWER", "how bright the whole room goes in a flash", 0.0, 1.0, 0.05, 0.75)
	F2Tunables.add_number(TAB, &"weather_leaf_count", "LEAF COUNT", "how many leaves are in the air", 0.0, 30.0, 2.0, 14.0)


func _ready() -> void:
	register_f2()
	_rng.seed = 5
	clip_mat = ShaderMaterial.new()
	clip_mat.shader = load(CLIP_SHADER) as Shader
	_build_rain()
	_build_leaves()
	next_strike_f = _gap_frames()
	set_wind(compute_wind())
	_layout()


# ------------------------------------------------------------------ rain tiles
func _build_rain() -> void:
	rain_far = CanvasLayer.new()
	rain_far.name = "RainFar"
	rain_far.layer = -60  # in front of the sky (-100), behind the world
	add_child(rain_far)
	rain_near = CanvasLayer.new()
	rain_near.name = "RainNear"
	rain_near.layer = 8  # in front of the world and the near wet floor (5), behind the UI (50)
	add_child(rain_near)
	for kind: String in ["far", "near"]:
		var parent: CanvasLayer = rain_far if kind == "far" else rain_near
		for row: int in 2:
			for col: int in range(COLS[0], COLS[1]):
				var s: AnimatedSprite2D = AnimatedSprite2D.new()
				s.centered = false
				s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				s.material = clip_mat
				parent.add_child(s)
				tiles.append({"sprite": s, "kind": kind, "row": row, "col": col})


func lean_for(w: float, current: int) -> int:
	var a: float = absf(w)
	var lo: Array[float] = [0.0, 0.2, 0.55]
	var n: int = current
	while n < 2 and a > lo[n + 1] + 0.04:
		n += 1
	while n > 0 and a < lo[n] - 0.04:
		n -= 1
	return n


func compute_wind() -> float:
	if not F2Tunables.get_b(&"weather_wind_auto", true):
		return clampf(F2Tunables.get_f(&"weather_wind", 0.0), -1.0, 1.0)
	var s: float = float(_t) / 60.0 * F2Tunables.get_f(&"weather_gust_rate", 1.0)
	return clampf(0.62 * sin(s * 0.21) + 0.3 * sin(s * 0.57 + 1.3) - 0.12, -1.0, 1.0)


## Takes the wind and, when its lean or its side changed, points every tile at the right pre-rendered rain.
func set_wind(w: float) -> void:
	wind = w
	var l: int = lean_for(w, lean)
	var f: bool = w > 0.02 if absf(w) > 0.02 else flipped
	if l != lean or f != flipped or tiles.is_empty() or (tiles[0]["sprite"] as AnimatedSprite2D).sprite_frames == null:
		lean = l
		flipped = f
		_layout()


func _layout() -> void:
	var off: int = roundi(LEANS[lean] * float(TILE_H)) * (-1 if flipped else 1)  # whole pixels by the slants chosen
	for t: Dictionary in tiles:
		var s: AnimatedSprite2D = t["sprite"]
		var id: StringName = StringName("world_rain_%s_%d" % [t["kind"], lean])
		var anim: StringName = FxSpawner.configure(s, id, 1, 0.0)
		if anim == &"":
			continue
		s.offset = Vector2.ZERO  # the tile covers its own 128 x 320 box, flipped or not
		s.flip_h = flipped
		s.animation = anim
		s.stop()
		var col: int = int(t["col"])
		var x: int = col * TILE_W + (off if int(t["row"]) == 1 else 0)
		s.position = Vector2(float(x), float(int(t["row"]) * TILE_H))


func _tile_frame(col: int, count: int) -> int:
	return posmod(_t / 2 + posmod(col * 7 + 3, count), maxi(1, count))


# ------------------------------------------------------------------ the tick
func _physics_process(_delta: float) -> void:
	_t += 1
	if _t == CLIP_BUILD_TICK:
		rebuild_clip()
	clip_mat.set_shader_parameter(&"clip_on", 1.0)
	_sync_clip_origin()
	var on: bool = true
	set_wind(compute_wind())
	var bright: float = F2Tunables.get_f(&"weather_rain_bright", 1.0)
	var left: float = Beats.weather_level  # Run 13 C: after a final blow the rain dies away, a tile at a time
	for i: int in tiles.size():
		var t: Dictionary = tiles[i]
		var s: AnimatedSprite2D = t["sprite"]
		if s.sprite_frames == null:
			continue
		s.frame = _tile_frame(int(t["col"]), s.sprite_frames.get_frame_count(s.animation))
		s.visible = left >= 1.0 or float(posmod(i * 5 + 3, 8)) < left * 8.0
	rain_far.visible = on
	rain_near.visible = on
	var flash: float = 1.0 if flash_left > 0 else 0.0
	var m: float = bright * (1.0 + flash * 0.8)
	for l: CanvasLayer in [rain_far, rain_near]:
		var cap: float = NEAR_CAP if l == rain_near and flash <= 0.0 else 1.0  # E-4: the streaks stay a step under his rim
		for c: Node in l.get_children():
			(c as CanvasItem).modulate = Color(m * cap, m * cap, m * 1.08 * cap, 1.0)
	if on and (left >= 1.0 or float(_t % 8) < left * 8.0):
		_splash_tick()
		_leaf_tick()
	_storm_tick(on and left >= 1.0)


func _process(_delta: float) -> void:
	_sync_clip_origin()


func _sync_clip_origin() -> void:
	clip_mat.set_shader_parameter(&"cam_origin", get_viewport().get_canvas_transform().affine_inverse().origin.round())
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	clip_mat.set_shader_parameter(&"clear_on", 1.0 if h != null else 0.0)
	if h != null:
		clip_mat.set_shader_parameter(&"hero_c", (h.global_position + HERO_CLEAR_OFFSET).round())
		clip_mat.set_shader_parameter(&"clear_r", HERO_CLEAR_R)


## One physics ray per world column of the room: the y of the first solid tile or plank under the ceiling. A column that starts inside a
## solid (a wall) is 0; a column with nothing under it is the bottom of the room. Called once the tiles are in the space, and again by
## whoever moves the floor.
func rebuild_clip() -> void:
	var w: int = int(rect.size.x)
	var space: PhysicsDirectSpaceState2D = get_viewport().world_2d.direct_space_state
	clip_ys.resize(w)
	var img: Image = Image.create(w, 1, false, Image.FORMAT_RGBA8)
	var bottom: int = int(rect.end.y) + 8
	for i: int in w:
		var x: float = rect.position.x + float(i) + 0.5
		var y: int = bottom
		var pq: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
		pq.position = Vector2(x, rain_top_y)
		pq.collision_mask = CLIP_MASK
		if not space.intersect_point(pq, 1).is_empty():
			y = 0
		else:
			var rq: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, rain_top_y), Vector2(x, float(bottom)), CLIP_MASK)
			var r: Dictionary = space.intersect_ray(rq)
			if not r.is_empty():
				y = roundi((r["position"] as Vector2).y)
		clip_ys[i] = y
		img.set_pixel(i, 0, Color8(y >> 8, y & 255, 0, 255))
	clip_mat.set_shader_parameter(&"clip_map", ImageTexture.create_from_image(img))
	clip_mat.set_shader_parameter(&"map_w", w)
	clip_mat.set_shader_parameter(&"x0", rect.position.x)
	clip_mat.set_shader_parameter(&"top_y", rain_top_y - 4.0)


# ------------------------------------------------------------------ splashes where the rain lands
func screen_rect() -> Rect2:
	var origin: Vector2 = get_viewport().get_canvas_transform().origin
	return Rect2(-origin, Vector2(640.0, 360.0))


func _splash_tick() -> void:
	_acc += F2Tunables.get_f(&"weather_splash_rate", 30.0) / 60.0
	while _acc >= 1.0:
		_acc -= 1.0
		var sr: Rect2 = screen_rect()
		drop_at(sr.position.x + _rng.randf() * sr.size.x)


## One drop at world x: a physics ray from the top of the room down. Returns the splash sprite, or null when nothing was under it.
func drop_at(x: float) -> AnimatedSprite2D:
	var space: PhysicsDirectSpaceState2D = get_viewport().world_2d.direct_space_state
	var top: float = maxf(screen_rect().position.y, rain_top_y)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, top), Vector2(x, rect.end.y + 8.0), RAY_MASK)
	var r: Dictionary = space.intersect_ray(q)
	if r.is_empty():
		rays_missed += 1
		return null
	var at: Vector2 = (r["position"] as Vector2).round()
	var id: StringName = SPLASH_IDS[_rng.randi() % SPLASH_IDS.size()]
	var s: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, at, 1, 0.0)
	if s != null:
		splashes_made += 1
	return s


# ------------------------------------------------------------------ leaves
func _build_leaves() -> void:
	leaf_layer = CanvasLayer.new()
	leaf_layer.name = "Leaves"
	leaf_layer.layer = 7
	add_child(leaf_layer)


func _leaf_tick() -> void:
	var want: int = int(F2Tunables.get_f(&"weather_leaf_count", 14.0))
	while leaves.size() < want:
		var s: AnimatedSprite2D = AnimatedSprite2D.new()
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		leaf_layer.add_child(s)
		var id: StringName = LEAF_IDS[leaves.size() % LEAF_IDS.size()]
		var anim: StringName = FxSpawner.configure(s, id, 1, 0.0)
		s.animation = anim if anim != &"" else s.animation
		s.stop()
		leaves.append({"sprite": s, "pos": Vector2(_rng.randf() * 640.0, _rng.randf() * 360.0), "ph": _rng.randf() * TAU,
			"v": 0.7 + _rng.randf() * 0.6, "spin": 4 + _rng.randi() % 4})
	while leaves.size() > want:
		var gone: Dictionary = leaves.pop_back()
		(gone["sprite"] as Node).queue_free()
	for lf: Dictionary in leaves:
		var s2: AnimatedSprite2D = lf["sprite"]
		var ph: float = float(lf["ph"])
		var v: float = float(lf["v"])
		var p: Vector2 = lf["pos"]
		# the wind carries it (a gust is a shove, a calm lets it sink); a slow bob of its own
		p.x += wind * 2.4 * v + sin(float(_t) * 0.045 + ph) * 0.35
		p.y += 0.32 + 0.22 * v + sin(float(_t) * 0.07 + ph * 2.0) * 0.2 - absf(wind) * 0.15
		if p.x > 650.0:
			p.x = -10.0
			p.y = _rng.randf() * 340.0
		elif p.x < -10.0:
			p.x = 650.0
			p.y = _rng.randf() * 340.0
		if p.y > 370.0:
			p.y = -10.0
			p.x = _rng.randf() * 640.0
		lf["pos"] = p
		s2.position = p.round()
		s2.flip_h = wind > 0.0
		if s2.sprite_frames != null:
			s2.frame = posmod(_t / int(lf["spin"]) + int(ph * 3.0), maxi(1, s2.sprite_frames.get_frame_count(s2.animation)))
		s2.visible = true


func leaf_speed_x() -> float:
	var sum: float = 0.0
	for lf: Dictionary in leaves:
		sum += (lf["pos"] as Vector2).x
	return sum


# ------------------------------------------------------------------ lightning
func _gap_frames() -> int:
	var lo: float = F2Tunables.get_f(&"weather_flash_min_s", 5.0)
	var hi: float = maxf(lo, F2Tunables.get_f(&"weather_flash_max_s", 12.0))
	return roundi(_rng.randf_range(lo, hi) * 60.0)


func _storm_tick(on: bool) -> void:
	if flash_left > 0:
		flash_left -= 1
		if flash_left == 0 and sky != null:
			sky.unstrike()
	if not on or not F2Tunables.get_b(&"weather_lightning", true):
		return
	next_strike_f -= 1
	if next_strike_f <= 0:
		strike()
		next_strike_f = _gap_frames()


## A flash now: the whole room lit for FLASH_F frames (and the characters' rim), the sky brighter with a bolt at `x` (screen px).
func strike(x: float = NAN) -> void:
	strikes += 1
	flash_left = FLASH_F
	var sx: float = x if not is_nan(x) else 60.0 + _rng.randf() * 520.0
	if light != null:
		light.flash(FLASH_F, F2Tunables.get_f(&"weather_flash_power", 0.75))
	if sky != null:
		sky.strike(sx, strikes)
	Events.camera_shake.emit(1, 8)
