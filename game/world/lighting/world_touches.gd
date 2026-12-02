class_name WorldTouches
extends Node2D
## Run 18 lane C: the small lights and weather that make the original backgrounds live (V3_RUN_18.md, "Lighting and weather"). Every touch
## is one F2 switch (tab WORLD) and its numbers live in data/world/touches.json. All of it is pixel art: ordered-dither light, 1 px motes,
## PointLight2D with stepped pixel textures, glow only on HDR values (the WorldEnvironment, threshold over 1.0).
##   THE HALL (chamber)
##   hall_shafts     moonlight through the clerestory: dithered additive bands leaning from the upper right, breathing as clouds pass
##   hall_pools      stained-glass colour pools on the floor under the windows (blue, violet, a dim wine), sliding and fading with the clouds
##   hall_dust       dust motes drifting inside the shafts (lit only where a shaft is)
##   hall_candles    PointLight2D on every candle (the sconces on the piers, the candelabra on the floor), each with its own flicker
##   hall_lightning  far lightning: the clerestory glass and the shafts flare for a few ticks, then a slow fade (never the whole screen)
##   hall_fog        a low fog band drifting along the floor, two speeds
##   glow            the WorldEnvironment glow on HDR values only (candle cores, the eye; nothing in the backdrops reaches it)
## Attached by FinaleLight (game/world/lighting/finale_light.gd) to the finale room.

const TAB: String = "WORLD"
const DATA: String = "res://data/world/touches.json"
const LIGHTS_JSON: String = "res://art/arenas/chamber/s0/lights.json"
const TOUCHES: Array[StringName] = [&"hall_shafts", &"hall_pools", &"hall_dust", &"hall_candles", &"hall_candle_pools", &"hall_lightning", &"hall_fog", &"glow",
		&"clo_lanterns", &"clo_splashes", &"clo_drips", &"clo_puddles", &"clo_mist", &"clo_storm_steps",
		&"fall_lightning", &"fall_ash", &"fall_mist", &"fall_underlight"]
const LABELS: Dictionary[StringName, String] = {
	&"hall_shafts": "HALL MOON SHAFTS", &"hall_pools": "HALL GLASS POOLS", &"hall_dust": "HALL DUST", &"hall_candles": "HALL CANDLES",
	&"hall_candle_pools": "HALL CANDLE POOLS", &"hall_lightning": "HALL LIGHTNING", &"hall_fog": "HALL FLOOR FOG", &"glow": "HDR GLOW",
	&"clo_lanterns": "CLOISTER LANTERNS", &"clo_splashes": "CLOISTER RAIN SPLASHES", &"clo_drips": "CLOISTER DRIPS", &"clo_puddles": "CLOISTER PUDDLES",
	&"clo_mist": "CLOISTER MIST", &"clo_storm_steps": "CLOISTER STORM BY STAGE",
	&"fall_lightning": "FALL LIGHTNING", &"fall_ash": "FALL ASH", &"fall_mist": "FALL DAWN MIST", &"fall_underlight": "FALL DAWN UNDER-LIGHT"}
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _registered: bool = false
static var cfg: Dictionary = {}

var room: Node2D = null
var floor_y: float = 304.0
var t: int = 0
var cloud: float = 1.0  ## 0..1: how much moon comes through right now (clouds passing)
var flash: float = 0.0  ## lightning, 0..1
var _next_flash: int = 600
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _motes: Array[Vector3] = []  ## x, y, phase (world px)
var _candles: Array[PointLight2D] = []
var _candle_base: Array[float] = []
var _env: WorldEnvironment = null
var _back: TouchLayer = null
var _mid: TouchLayer = null
var _arcade_glow: Array[float] = []  ## the lanterns' world x (Run 19 C)
var arcade_drawn: int = 0  ## tests  ## shafts, dust, fog: behind the fighters
var _floor: TouchLayer = null  ## the glass pools: on the floor, under the fighters
var shaft_x: Array[float] = []  ## world x of each shaft's top
var _front: TouchLayer = null  ## splashes, drips, puddles: over the deck, normal blend
var _splash: Array[Vector3i] = []  ## x, y, age
var _drip: Array[Vector3] = []  ## x, y, y_end
var _ripple: Array[Vector3i] = []  ## x, y, age
var _puddles: Array[Vector2i] = []  ## x, half width (on the deck's top line)
var _lanterns: Array[PointLight2D] = []
var _mist_rects: Array[ColorRect] = []
var _mist_mats: Array[ShaderMaterial] = []
var clo_stage: int = 0
var fall_stage: int = 0
var _hall_stage_t: int = 0
var hall_stage: int = 0  ## FINALE_WORLD 5: at the Hall's s1 the lamps go out one by one until two are left
var _ash: Array[Vector3] = []  ## x, y (screen px), speed
var _fall_wash: ColorRect = null
var _fall_wash_mat: ShaderMaterial = null
var _fall_mist: ColorRect = null
var _fall_mist_mat: ShaderMaterial = null
var _fall_flash: float = 0.0
var _fall_dawn: ColorRect = null  ## Run 19 C: the dawn rising through the Fall
var _fall_dawn_mat: ShaderMaterial = null
var dawn_h: int = 0  ## tests: the dawn's height now (px)
var _fall_next: int = 300
var ash_drawn: int = 0
var _under: PointLight2D = null  ## FINALE_WORLD 5, the Fall from s2: the dawn lights Desire from below (its dark wine reads against the sky)
var splashes_drawn: int = 0
var storm: bool = false  ## Run 18 (lane B's transformation, hook fin_storm_in): the Hall goes from moonlit to storm
var pools_drawn: int = 0  ## pixels the pools drew last frame (tests)
var shafts_drawn: int = 0


static func register_f2() -> void:
	cfg = load_cfg()
	if F2Tunables.has(&"r18c_glow") and F2Tunables.has(StringName("r18c_" + String(TOUCHES[0]))):
		return
	_registered = true
	for id: StringName in TOUCHES:
		var c: Dictionary = cfg.get(String(id), {}) as Dictionary
		F2Tunables.add_toggle(TAB, StringName("r18c_" + String(id)), LABELS[id], String(c.get("desc", "")), true)


static func load_cfg() -> Dictionary:
	if not FileAccess.file_exists(DATA):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return d as Dictionary if d is Dictionary else {}


static func on(id: StringName) -> bool:
	return F2Tunables.get_b(StringName("r18c_" + String(id)), true)


static func num(id: StringName, key: String, fallback: float) -> float:
	var c: Dictionary = cfg.get(String(id), {}) as Dictionary
	return float(c.get(key, fallback))


static func attach(r: Node2D) -> WorldTouches:
	register_f2()
	var w: WorldTouches = r.get_node_or_null(^"WorldTouches") as WorldTouches
	if w == null:
		w = WorldTouches.new()
		w.name = "WorldTouches"
		w.room = r
		r.add_child(w)
	return w


func _ready() -> void:
	_rng.seed = 1818
	if not Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.connect(_on_hit_landed)
	if room.get(&"FLOOR_Y") != null:
		floor_y = float(room.get(&"FLOOR_Y"))
	for i: int in int(num(&"hall_shafts", "count", 5)):
		shaft_x.append(num(&"hall_shafts", "first_x", 180.0) + float(i) * num(&"hall_shafts", "spacing", 224.0))
	_back = TouchLayer.new()
	_back.name = "Back"
	_back.owner_t = self
	_back.kind = &"back"
	_back.z_index = -10  # over the arena's back layers (-13..-11), under the dressing (-9), Desire (-1) and him
	_back.z_as_relative = false
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_back.material = add
	add_child(_back)
	_floor = TouchLayer.new()
	_floor.name = "Floor"
	_floor.owner_t = self
	_floor.kind = &"floor"
	_floor.z_index = 0  # on the floor's face (the floor sprite is z 0, earlier in the tree): additive and dim, it only reaches the reflections
	_floor.z_as_relative = false
	_floor.material = add
	add_child(_floor)
	for i: int in int(num(&"hall_dust", "count", 70)):
		_motes.append(Vector3(_rng.randf_range(0.0, 1152.0), _rng.randf_range(-180.0, floor_y), _rng.randf() * TAU))
	_build_light_rects()
	_build_candles()
	_build_glow()
	_mid = TouchLayer.new()  # Run 19 C: over the deck (-6), under Desire (-1) and him: the lanterns' light on the arcade
	_mid.name = "Mid"
	_mid.owner_t = self
	_mid.kind = &"mid"
	_mid.z_index = -4
	_mid.z_as_relative = false
	var am: CanvasItemMaterial = CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_mid.material = am
	add_child(_mid)
	_front = TouchLayer.new()
	_front.name = "Front"
	_front.owner_t = self
	_front.kind = &"front"
	_front.z_index = 1
	_front.z_as_relative = false
	add_child(_front)
	_build_cloister.call_deferred()  # the room builds its Cloister sections after the light is attached
	if not Events.boss_stage_changed.is_connected(_on_stage):
		Events.boss_stage_changed.connect(_on_stage)
	if not Beats.sound_hook.is_connected(_on_hook):
		Beats.sound_hook.connect(_on_hook)
	if not Beats.started.is_connected(_on_beat_started):
		Beats.started.connect(_on_beat_started)


func _exit_tree() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Beats.sound_hook.is_connected(_on_hook):
		Beats.sound_hook.disconnect(_on_hook)
	if Beats.started.is_connected(_on_beat_started):
		Beats.started.disconnect(_on_beat_started)
	if Events.boss_stage_changed.is_connected(_on_stage):
		Events.boss_stage_changed.disconnect(_on_stage)


func _on_stage(_boss: Node, phase_id: StringName, n: int) -> void:
	if phase_id == &"ledge":
		clo_stage = n
	elif phase_id == &"fall":
		fall_stage = n
		if n >= 3:
			_clear_footholds()
	elif phase_id == &"chamber":
		hall_stage = n
		_hall_stage_t = t


const DECK_Y: float = 400.0


## The Cloister: lanterns (PointLight2D + a warm pool on the deck), puddles at fixed spots, mist under the walkway.
func _build_cloister() -> void:
	var secs: Variant = room.get(&"sections")
	var tex: Texture2D = WorldTouches.stepped_light(int(num(&"clo_lanterns", "radius", 36)), [1.0, 0.5, 0.25, 0.1])
	var col: Color = Color(str(cfg.get("clo_lanterns", {}).get("colour", "#e08a14")))
	if secs is Array:
		for sec: Variant in secs as Array:
			var ls: LedgeSection = sec as LedgeSection
			if ls != null and ls.lantern_x >= 0:
				var l: PointLight2D = PointLight2D.new()
				l.name = "Lantern%d" % _lanterns.size()
				l.texture = tex
				l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				l.color = col
				l.energy = num(&"clo_lanterns", "energy", 0.6)
				l.position = Vector2(float(ls.lantern_x), -28.0)
				l.blend_mode = Light2D.BLEND_MODE_ADD
				ls.add_child(l)
				_lanterns.append(l)
				_warm_pool(ls.position + Vector2(float(ls.lantern_x), 0.0), DECK_Y)
				_arcade_glow.append(ls.position.x + float(ls.lantern_x))
	var x0: int = int(num(&"clo_puddles", "x0", 1420))
	for i: int in int(num(&"clo_puddles", "count", 7)):
		_puddles.append(Vector2i(x0 + i * int(num(&"clo_puddles", "spacing", 220)) + (i * 37) % 60, 8 + (i * 5) % 7))
	var mc: Color = Color(str(cfg.get("clo_mist", {}).get("colour", "#221a3d")))
	for band: int in 2:
		var m: ShaderMaterial = _mat(2, Vector2(1904.0, 12.0), mc)
		m.set_shader_parameter(&"phase", float(band) * 1.7 + 0.5)
		_mist_mats.append(m)
		_mist_rects.append(_rect(_back, Vector2(1136.0, DECK_Y + 44.0 + float(band) * 14.0), Vector2(1904.0, 12.0), m))
	# the Fall: a lightning wash over the cloud layers (behind the fighters) and the dawn mist under him; both follow the view
	_fall_wash_mat = _mat(0, Vector2(656.0, 376.0), Color(str(cfg.get("fall_lightning", {}).get("colour", "#2c3764"))))
	_fall_wash_mat.set_shader_parameter(&"width", 656.0)
	_fall_wash_mat.set_shader_parameter(&"lean", 0.0)
	_fall_wash_mat.set_shader_parameter(&"soft", 0.0)
	_fall_wash_mat.set_shader_parameter(&"dens_top", 0.0)
	_fall_wash_mat.set_shader_parameter(&"dens_bottom", 0.0)
	_fall_wash = _rect(_back, Vector2.ZERO, Vector2(656.0, 376.0), _fall_wash_mat)
	_fall_mist_mat = _mat(2, Vector2(656.0, 12.0), Color(str(cfg.get("fall_mist", {}).get("colour", "#3b3368"))))
	_fall_mist = _rect(_back, Vector2.ZERO, Vector2(656.0, 12.0), _fall_mist_mat)
	_fall_dawn_mat = _mat(3, Vector2(656.0, 8.0), Color(str(cfg.get("fall_dawn_rise", {}).get("colour", "#94587a"))))
	_fall_dawn_mat.set_shader_parameter(&"solid_steps", int(num(&"fall_dawn_rise", "steps", 5)))
	_fall_dawn_mat.set_shader_parameter(&"solid_top", num(&"fall_dawn_rise", "bottom_level", 0.34))
	_fall_dawn_mat.set_shader_parameter(&"solid_bottom", num(&"fall_dawn_rise", "top_level", 0.05))
	_fall_dawn = _rect(_back, Vector2.ZERO, Vector2(656.0, 8.0), _fall_dawn_mat)
	_fall_dawn.visible = false
	for i: int in int(num(&"fall_ash", "count", 40)):
		_ash.append(Vector3(_rng.randf_range(0.0, 640.0), _rng.randf_range(0.0, 360.0), _rng.randf_range(1.0, 3.5)))


## The fight is over (the Fall's last stage, or the ending's beats): no foothold hangs in the ending's frame (the lead, walk m3).
func _clear_footholds() -> void:
	var f: Variant = room.get(&"field")
	if f is FallDebrisField:
		for p: FallDebris in (f as FallDebrisField).pieces:
			if is_instance_valid(p):
				p.visible = false


func _on_beat_started(id: StringName) -> void:
	if String(id).begins_with("fin_ground") or String(id).begins_with("fin_choice") or String(id).begins_with("fin_end") or String(id).begins_with("finale_freeze"):
		_clear_footholds()


func _on_hook(_beat: StringName, hook: StringName) -> void:
	if hook == &"fin_storm_in":
		set_storm(true)
	elif hook == &"fin_window_burst":
		break_rose()


## Run 18 C (lane B: "the rose window picture stays whole under the shards when it bursts"): on the hook fin_window_burst the rose's glass
## goes: its panes are cut out to the night (a ragged hole), the outer tracery ring stays with a few broken spoke stubs. A sprite over the
## Hall's near wall (mid_near pixel space, the rose at ROSE_PX, r ROSE_R), so it rides that layer like the candles.
const ROSE_PX: Vector2i = Vector2i(1084, 426)
const ROSE_R: int = 64
var rose_broken: Sprite2D = null


static func burst_rose(r: Node) -> void:
	var w: WorldTouches = r.get_node_or_null(^"WorldTouches") as WorldTouches
	if w != null:
		w.break_rose()


func break_rose() -> void:
	if rose_broken != null and is_instance_valid(rose_broken):
		return
	var stack: Variant = room.get(&"arena")
	if not stack is ArenaStack:
		return
	var layer: ArenaStack.Layer = (stack as ArenaStack).layers.get(&"mid_near") as ArenaStack.Layer
	if layer == null or layer.cur == null or layer.cur.tex == null:
		return
	var src: Image = layer.cur.tex.get_image()
	if src == null:
		return
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var box: Rect2i = Rect2i(ROSE_PX - Vector2i(ROSE_R, ROSE_R), Vector2i(ROSE_R * 2, ROSE_R * 2))
	if not Rect2i(Vector2i.ZERO, src.get_size()).encloses(box):
		return
	var img: Image = src.get_region(box)
	var night: Color = Color("#0d1024")
	var night2: Color = Color("#131833")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1811
	var stub: Array[float] = []
	for k: int in 8:
		stub.append(26.0 + rng.randf() * 16.0)  # how far in each spoke's broken stub reaches (from the centre: it stops at this radius)
	var c: Vector2 = Vector2(float(ROSE_R), float(ROSE_R))
	for y: int in ROSE_R * 2:
		for x: int in ROSE_R * 2:
			if img.get_pixel(x, y).a < 0.5:
				continue
			var v: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5) - c
			var d: float = v.length()
			var ang: float = v.angle()
			var edge: float = 50.0 + 3.0 * sin(ang * 7.0) + 2.0 * sin(ang * 13.0 + 1.0)  # the ragged inner edge of the ring
			if d >= edge:
				continue  # the outer tracery ring stays
			var k: int = posmod(roundi(ang / (TAU / 8.0)), 8)
			var off: float = absf(wrapf(ang - float(k) * TAU / 8.0, -PI, PI)) * d
			if off < 2.6 and d > stub[k]:
				continue  # a broken spoke's stub, still standing from the ring
			img.set_pixel(x, y, night if (x + y) % 2 == 0 else night2)
	rose_broken = Sprite2D.new()
	rose_broken.name = "RoseBroken"
	rose_broken.centered = false
	rose_broken.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rose_broken.texture = ImageTexture.create_from_image(img)
	rose_broken.position = Vector2(box.position)
	layer.cur.add_child(rose_broken)


## Lane B's call (or the hook fin_storm_in): the moonlit Hall turns to storm. The moon shafts go to a cold grey storm light and stutter, the
## glass pools die, the candles gutter, far lightning comes every 2-5 s. Never a full-screen change: light only.
static func storm_in(r: Node) -> void:
	var w: WorldTouches = r.get_node_or_null(^"WorldTouches") as WorldTouches
	if w != null:
		w.set_storm(true)


func set_storm(v: bool) -> void:
	storm = v
	if _shaft_mat != null:
		_shaft_mat.set_shader_parameter(&"tint", Color(str(cfg.get("hall_storm", {}).get("shaft_colour", "#394572"))) if v else Color(str(cfg.get("hall_shafts", {}).get("colour", "#1a2142"))))
	if v and _storm_rects.is_empty():
		_build_storm()
	storm_f = 0
	_next_flash = 1 if v else _next_flash  # the window bursts: lightning at once


## The storm floods in (lead, after the merged transformation: "storm light floods the nave"): a big cold dithered shaft from the broken
## rose window down across the floor toward us, a wide cold pool on the floor, a steady grey-steel wash over the Hall's back layers
## (brighter than the moonlit look), and at each lightning stroke the back layers light up for 2-3 ticks so Desire and he stand as
## silhouettes against them. All of it behind the fighters (never a full-screen flash).
var _storm_rects: Array[ColorRect] = []
var _storm_mats: Dictionary[StringName, ShaderMaterial] = {}
var storm_f: int = 0


func _build_storm() -> void:
	var rose: Vector2 = Vector2(1084.0, 158.0)
	var cold: Color = Color(str(cfg.get("hall_storm", {}).get("flood_colour", "#4a577f")))
	var h: float = floor_y - rose.y
	var lean: float = num(&"hall_storm", "flood_lean", 2.2)
	var w: float = num(&"hall_storm", "flood_width", 120)
	var span: float = ceilf(lean * h)
	var sm: ShaderMaterial = _mat(0, Vector2(w + span, h), cold)
	sm.set_shader_parameter(&"width", w)
	sm.set_shader_parameter(&"lean", lean)
	sm.set_shader_parameter(&"soft", 8.0)
	sm.set_shader_parameter(&"dens_top", 12.0)
	sm.set_shader_parameter(&"dens_bottom", 7.0)
	sm.set_shader_parameter(&"solid_steps", int(num(&"hall_storm", "solid_steps", 4)))
	sm.set_shader_parameter(&"solid_top", num(&"hall_storm", "solid_top", 0.55))
	sm.set_shader_parameter(&"solid_bottom", num(&"hall_storm", "solid_bottom", 0.22))
	_storm_mats[&"flood"] = sm
	_storm_rects.append(_rect(_back, Vector2(floorf((rose.x - 64.0 - span) / 4.0) * 4.0, rose.y), Vector2(w + span, h), sm))
	var pw: float = num(&"hall_storm", "pool_width", 520)
	var pm: ShaderMaterial = _mat(1, Vector2(pw, 8.0), cold)
	pm.set_shader_parameter(&"width", pw)
	pm.set_shader_parameter(&"dens_top", 10.0)
	_storm_mats[&"pool"] = pm
	_storm_rects.append(_rect(_floor, Vector2(floorf((1100.0 - pw) / 4.0) * 4.0, floor_y), Vector2(pw, 8.0), pm))
	var wash: ShaderMaterial = _mat(0, Vector2(1152.0, 568.0), Color(str(cfg.get("hall_storm", {}).get("wash_colour", "#1a2142"))))
	wash.set_shader_parameter(&"width", 1152.0)
	wash.set_shader_parameter(&"lean", 0.0)
	wash.set_shader_parameter(&"soft", 0.0)
	wash.set_shader_parameter(&"dens_top", num(&"hall_storm", "wash_dens", 5))
	wash.set_shader_parameter(&"dens_bottom", num(&"hall_storm", "wash_dens", 5))
	wash.set_shader_parameter(&"solid_steps", 1)
	wash.set_shader_parameter(&"solid_top", num(&"hall_storm", "wash_dens", 5) / 16.0)
	wash.set_shader_parameter(&"solid_bottom", num(&"hall_storm", "wash_dens", 5) / 16.0)
	_storm_mats[&"wash"] = wash
	_storm_rects.append(_rect(_back, Vector2(0.0, -204.0), Vector2(1152.0, 568.0), wash))


func _update_storm() -> void:
	var on: bool = storm and _in_hall()
	for r: ColorRect in _storm_rects:
		r.visible = on
	if not on:
		return
	storm_f += 1
	var lit: float = 1.0 if flash > 0.6 else 0.0
	_storm_mats[&"wash"].set_shader_parameter(&"flash", lit * 1.6)  # a stroke: the back layers light up, the fighters stay dark
	_storm_mats[&"flood"].set_shader_parameter(&"level", clampf(float(storm_f) / 24.0, 0.0, 1.0))  # the flood opens over 24 ticks
	_storm_mats[&"flood"].set_shader_parameter(&"flash", flash)
	_storm_mats[&"pool"].set_shader_parameter(&"level", clampf(float(storm_f) / 24.0, 0.0, 1.0))


## The candles: the sconces on the piers come from the Hall's lights.json (written by tools/r18/hall.py: plate px on the mid_near layer, so
## the light rides that layer's parallax), the candelabra from the room's HallSet.
func _build_candles() -> void:
	var tex: Texture2D = WorldTouches.stepped_light(int(num(&"hall_candles", "radius", 32)), [1.0, 0.5, 0.25, 0.1])
	var col: Color = Color(str(cfg.get("hall_candles", {}).get("colour", "#e08a14")))
	var energy: float = num(&"hall_candles", "energy", 0.7)
	var stack: Variant = room.get(&"arena")
	if stack is ArenaStack and FileAccess.file_exists(LIGHTS_JSON):
		var lj: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIGHTS_JSON))
		var layer: ArenaStack.Layer = (stack as ArenaStack).layers.get(&"mid_near") as ArenaStack.Layer
		if lj is Dictionary and layer != null:
			for p: Variant in (lj as Dictionary).get("candles", []):
				var a: Array = p as Array
				_candle(layer.cur, Vector2(float(a[0]), float(a[1])), tex, col, energy)
	var hs: Variant = room.get(&"hall_set")
	if hs is Node2D:
		for c: Node in (hs as Node2D).get_children():
			if c is Sprite2D and (c as Sprite2D).texture == HallSet.tex("candelabrum"):
				_candle(c as Node2D, Vector2(8.0, 2.0), tex, col, energy * 0.8)


func _candle(parent: Node2D, at: Vector2, tex: Texture2D, col: Color, energy: float) -> void:
	_warm_pool(parent.get_global_transform() * at)
	var l: PointLight2D = PointLight2D.new()
	l.name = "Candle%d" % _candles.size()
	l.texture = tex
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.color = col
	l.energy = energy
	l.position = at
	l.blend_mode = Light2D.BLEND_MODE_ADD
	parent.add_child(l)
	_candles.append(l)
	_candle_base.append(energy)


## A light texture in hard steps (pixel art light, never a smooth gradient): `steps` are the brightness of each ring, outermost last.
static func stepped_light(r: int, steps: Array[float]) -> ImageTexture:
	var img: Image = Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y: int in r * 2:
		for x: int in r * 2:
			var d: float = Vector2(float(x - r) + 0.5, float(y - r) + 0.5).length() / float(r)
			if d >= 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var k: int = mini(steps.size() - 1, int(d * float(steps.size())))
			var v: float = steps[k]
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(img)


func _build_glow() -> void:
	if not WorldTouches.on(&"glow"):
		return
	if get_viewport().find_children("*", "WorldEnvironment", true, false).size() > 0:
		return
	_env = WorldEnvironment.new()
	_env.name = "Glow"
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_CANVAS
	e.glow_enabled = true
	e.glow_hdr_threshold = num(&"glow", "threshold", 1.0)
	e.glow_intensity = num(&"glow", "intensity", 0.6)
	e.glow_bloom = 0.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.set_glow_level(0, 0.0)
	e.set_glow_level(1, 1.0)
	e.set_glow_level(2, 0.6)
	e.set_glow_level(3, 0.0)
	_env.environment = e
	add_child(_env)


func _physics_process(_delta: float) -> void:
	t += 1
	# the clouds over the moon: two slow sines, stepped to whole sixteenths so the dither changes in clean steps
	var c: float = 0.62 + 0.25 * sin(float(t) * TAU / 960.0) + 0.13 * sin(float(t) * TAU / 337.0 + 1.3)
	if storm:  # torn cloud racing over: the light stutters, lower
		c = 0.8 + 0.12 * sin(float(t) * TAU / 140.0) + 0.08 * sin(float(t) * TAU / 53.0)
	cloud = clampf(roundf(c * 16.0) / 16.0, 0.0, 1.0)
	if WorldTouches.on(&"hall_lightning"):
		_next_flash -= 1
		if _next_flash <= 0:
			flash = 1.0
			_next_flash = _rng.randi_range(int(num(&"hall_lightning", "min_gap_f", 480)), int(num(&"hall_lightning", "max_gap_f", 900)))
			if storm:
				_next_flash = _rng.randi_range(int(num(&"hall_storm", "min_gap_f", 120)), int(num(&"hall_storm", "max_gap_f", 300)))
		elif flash > 0.0:
			flash = maxf(0.0, flash - (0.34 if flash > 0.6 else 0.06))  # 2-3 ticks bright, then a slow fade
	else:
		flash = 0.0
	if WorldTouches.on(&"hall_dust"):
		for i: int in _motes.size():
			var m: Vector3 = _motes[i]
			m.x += sin(float(t) * 0.01 + m.z) * 0.15 - 0.05
			m.y += 0.08 + 0.05 * sin(float(t) * 0.02 + m.z)
			if m.y > floor_y:
				m.y = -180.0
			_motes[i] = m
	var cand: bool = WorldTouches.on(&"hall_candles")
	for i: int in _candles.size():
		if not is_instance_valid(_candles[i]):
			continue  # its layer was rebuilt (a test, a dropped-in picture)
		_candles[i].visible = cand and (hall_stage < 1 or i < 2 or t - _hall_stage_t < 20 * (i - 1))  # one goes out every 20 ticks
		if cand and (t + i * 7) % 5 == 0:  # flicker: a new step every 5 ticks, small (in the storm they gutter: low, jumpy)
			_candles[i].energy = _candle_base[i] * ((0.25 + 0.1 * float(_rng.randi_range(0, 4))) if storm else (0.82 + 0.06 * float(_rng.randi_range(0, 3))))
	if _env != null:
		_env.environment.glow_enabled = WorldTouches.on(&"glow")
	_update_light_rects()
	_update_storm()
	_step_impacts()
	_back.queue_redraw()
	if _mid != null:
		_mid.queue_redraw()
	_front.queue_redraw()
	_outside_mask()
	_hall_plates()


## Run 18 C (a black column at the Cloister's west end in every capture from checkpoint 2): the room's OutsideMask (a flat ink rect behind
## the Hall's east wall, x 1152..1412) is only needed while the view is in the Hall; on a start in the Cloister the wall never breaks, so
## the rect stayed over the sky. It hides whenever the view's middle is east of the Hall's last camera position.
func _outside_mask() -> void:
	var m: Variant = room.get(&"mask")
	if not (m is CanvasItem) or not is_instance_valid(m):
		return
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null:
		(m as CanvasItem).visible = cam.get_screen_center_position().x <= 840.0


## Run 18 C (the critic, Build 1: "the pan shows the Hall's picture ending as a rectangle against the sky"): the Hall's painted layers
## end at its view's edges (x 1152, y 364); when a cutscene pans the view out of the Hall (C2 through the hole) they hide, and the
## Cloister's sky and the tower face carry the frame.
func _hall_plates() -> void:
	var a: Variant = room.get(&"arena")
	var cam: Camera2D = get_viewport().get_camera_2d()
	if not (a is ArenaStack) or cam == null:
		return
	var p: Vector2 = cam.get_screen_center_position()
	var inside: bool = p.x <= FinaleRoom.CHAMBER_VIEW.end.x - 316.0 and p.y <= FinaleRoom.CHAMBER_VIEW.end.y - 176.0
	for id: StringName in [&"far", &"mid_far", &"mid_near", &"fg"]:
		var l: ArenaStack.Layer = (a as ArenaStack).layers.get(id) as ArenaStack.Layer
		if l != null:
			l.modulate.a = 1.0 if inside else 0.0


func _bayer(x: int, y: int) -> int:
	return BAYER[(y & 3) * 4 + (x & 3)]


const LIGHT_SHADER: String = "res://game/shaders/dither_light.gdshader"
var _shaft_mat: ShaderMaterial = null
var _pool_mats: Array[ShaderMaterial] = []
var _fog_mats: Array[ShaderMaterial] = []
var _shaft_rects: Array[ColorRect] = []
var _pool_rects: Array[ColorRect] = []
var _fog_rects: Array[ColorRect] = []
var _warm_rects: Array[ColorRect] = []
var _warm_mat: ShaderMaterial = null


func _mat(shape: int, size: Vector2, col: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(LIGHT_SHADER) as Shader
	m.set_shader_parameter(&"shape", shape)
	m.set_shader_parameter(&"size", size)
	m.set_shader_parameter(&"tint", col)
	return m


func _rect(parent: Node2D, at: Vector2, size: Vector2, m: ShaderMaterial) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.position = at
	r.size = size
	r.color = Color.WHITE
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## The shafts, pools and fog are rects with the dither-light shader (game/shaders/dither_light.gdshader): the GPU does the dither, so a
## touch costs a quad, not thousands of draw calls. Every rect sits on whole pixels that are multiples of 4 (the dither never shifts).
func _build_light_rects() -> void:
	var lean: float = num(&"hall_shafts", "lean", 0.42)
	var top: float = num(&"hall_shafts", "top_y", -152.0)
	var w: float = num(&"hall_shafts", "width", 36)
	var h: float = floor_y - top
	var span: float = ceilf(lean * h)
	_shaft_mat = _mat(0, Vector2(w + span, h), Color(str(cfg.get("hall_shafts", {}).get("colour", "#1c1838"))))
	_shaft_mat.set_shader_parameter(&"width", w)
	_shaft_mat.set_shader_parameter(&"lean", lean)
	_shaft_mat.set_shader_parameter(&"dens_top", num(&"hall_shafts", "dens_top", 9))
	_shaft_mat.set_shader_parameter(&"dens_bottom", num(&"hall_shafts", "dens_floor", 3))
	_shaft_mat.set_shader_parameter(&"solid_steps", int(num(&"hall_shafts", "solid_steps", 0)))
	_shaft_mat.set_shader_parameter(&"solid_top", num(&"hall_shafts", "solid_top", 0.5))
	_shaft_mat.set_shader_parameter(&"solid_bottom", num(&"hall_shafts", "solid_bottom", 0.18))
	var cols: Array = cfg.get("hall_pools", {}).get("colours", ["#222b54", "#3b3368", "#4e1030"]) as Array
	var pw: float = num(&"hall_pools", "half_w", 30) * 2.0
	for i: int in shaft_x.size():
		var sx: float = shaft_x[i] - span
		_shaft_rects.append(_rect(_back, Vector2(sx, top), Vector2(w + span, h), _shaft_mat))
		var cx: float = floorf((shaft_x[i] - lean * h + w * 0.5 - pw * 0.5) / 4.0) * 4.0
		var pm: ShaderMaterial = _mat(1, Vector2(pw, 8.0), Color(str(cols[i % cols.size()])))
		pm.set_shader_parameter(&"width", pw)
		pm.set_shader_parameter(&"dens_top", num(&"hall_pools", "dens", 9))
		_pool_mats.append(pm)
		_pool_rects.append(_rect(_floor, Vector2(cx, floor_y), Vector2(pw, 8.0), pm))
	for band: int in 2:
		var fm: ShaderMaterial = _mat(2, Vector2(1152.0, 12.0), Color(str(cfg.get("hall_fog", {}).get("colour", "#1d1b29"))))
		fm.set_shader_parameter(&"phase", float(band) * 2.0)
		_fog_mats.append(fm)
		_fog_rects.append(_rect(_back, Vector2(0.0, floor_y - 12.0 - float(band) * 8.0), Vector2(1152.0, 12.0), fm))


## A warm pool of candle light on the floor under a candle at world `at` (its x; the pool lies on the floor line).
func _warm_pool(at: Vector2, on_y: float = -1.0) -> void:
	var pw: float = num(&"hall_candle_pools", "half_w", 22) * 2.0
	if _warm_mat == null:
		_warm_mat = _mat(1, Vector2(pw, 8.0), Color(str(cfg.get("hall_candle_pools", {}).get("colour", "#3b221f"))))
		_warm_mat.set_shader_parameter(&"width", pw)
		_warm_mat.set_shader_parameter(&"dens_top", num(&"hall_candle_pools", "dens", 8))
	var x: float = floorf((at.x - pw * 0.5) / 4.0) * 4.0
	_warm_rects.append(_rect(_floor, Vector2(x, floor_y if on_y < 0.0 else on_y), Vector2(pw, 8.0), _warm_mat))


func _update_light_rects() -> void:
	var hall: bool = _in_hall()
	var sh: bool = hall and WorldTouches.on(&"hall_shafts")
	var po: bool = hall and WorldTouches.on(&"hall_pools") and not storm
	var fo: bool = hall and WorldTouches.on(&"hall_fog")
	shafts_drawn = _shaft_rects.size() if sh else 0
	pools_drawn = _pool_rects.size() if po else 0
	for r: ColorRect in _shaft_rects:
		r.visible = sh
	for r: ColorRect in _pool_rects:
		r.visible = po
	for r: ColorRect in _fog_rects:
		r.visible = fo
	var wp: bool = WorldTouches.on(&"hall_candle_pools") and WorldTouches.on(&"hall_candles")
	for r: ColorRect in _warm_rects:
		r.visible = wp
	var clo: bool = _in_cloister()
	var mi: bool = clo and WorldTouches.on(&"clo_mist")
	for b: int in _mist_rects.size():
		_mist_rects[b].visible = mi
		if mi:
			_mist_mats[b].set_shader_parameter(&"scroll", float(int(float(t) * num(&"clo_mist", "speed_%d" % b, 0.3 + 0.25 * float(b)))))
	var lan: bool = WorldTouches.on(&"clo_lanterns")
	for i: int in _lanterns.size():
		if not is_instance_valid(_lanterns[i]):
			continue
		_lanterns[i].visible = lan
		if lan and (t + i * 5) % 6 == 0:
			var base: float = num(&"arcade_lanterns", "energy", 0.35) if String(_lanterns[i].name).begins_with("Arcade") else num(&"clo_lanterns", "energy", 0.6)
			_lanterns[i].energy = base * (0.85 + 0.05 * float(_rng.randi_range(0, 3)))
	if clo:
		_step_cloister()
	_step_fall()
	if sh:
		_shaft_mat.set_shader_parameter(&"level", cloud)
		_shaft_mat.set_shader_parameter(&"flash", flash)
	if po:
		for m: ShaderMaterial in _pool_mats:
			m.set_shader_parameter(&"level", cloud)
			m.set_shader_parameter(&"flash", flash)
	if fo:
		for b: int in _fog_mats.size():
			_fog_mats[b].set_shader_parameter(&"scroll", float(int(float(t) * num(&"hall_fog", "speed_%d" % b, 0.25)) * (1 if b == 0 else -1)))


func draw_back(ci: CanvasItem) -> void:
	_draw_shot_pools(ci)
	if not _in_hall() or not WorldTouches.on(&"hall_dust"):
		return
	var dc: Color = Color(str(cfg.get("hall_dust", {}).get("colour", "#3b3368")))
	var lean: float = num(&"hall_shafts", "lean", 0.42)
	var top: float = num(&"hall_shafts", "top_y", -152.0)
	var w: float = num(&"hall_shafts", "width", 36)
	for m: Vector3 in _motes:
		# a mote shows only inside a shaft (the light catches it), and twinkles
		var lit: bool = false
		for sx: float in shaft_x:
			var xl: float = sx - lean * (m.y - top)
			if m.x >= xl and m.x < xl + w and m.y > top:
				lit = true
				break
		if lit and int(float(t) * 0.05 + m.z * 3.0) % 3 != 0:
			ci.draw_rect(Rect2(floorf(m.x), floorf(m.y), 1.0, 1.0), dc * (0.6 + 0.6 * cloud))


func draw_floor(_ci: CanvasItem) -> void:
	pass


func _in_fall() -> bool:
	var cam: Camera2D = get_viewport().get_camera_2d()
	return cam != null and cam.get_screen_center_position().y > 900.0


## The Fall: far lightning lights the cloud layers for 2-3 ticks (the fighters stay ink shapes in front), ash and embers stream up past
## him (he falls through them), and from the dawn stage on a mist band lies under him.
func _step_fall() -> void:
	var f: bool = _in_fall()
	if _fall_wash == null:
		return
	var cam: Camera2D = get_viewport().get_camera_2d()
	var tl: Vector2 = (cam.get_screen_center_position() - Vector2(320.0, 180.0)).floor() if cam != null else Vector2.ZERO
	tl = (tl / 4.0).floor() * 4.0 - Vector2(8.0, 8.0)  # on the 4 px dither grid: the pattern never crawls
	var lit: bool = f and WorldTouches.on(&"fall_lightning") and fall_stage < 2
	_fall_wash.visible = lit
	if lit:
		_fall_next -= 1
		if _fall_next <= 0:
			_fall_flash = 1.0
			# Run 19 C: the stroke also lights the far sky, which shows the dead god while the storm hides it (ArenaStack.Layer.strike)
			var af: Variant = room.get(&"arena_fall")
			if af is ArenaStack:
				(af as ArenaStack).strike(int(num(&"fall_lightning", "god_f", 6)))
			_fall_next = _rng.randi_range(int(num(&"fall_lightning", "min_gap_f", 240)), int(num(&"fall_lightning", "max_gap_f", 480)))
		elif _fall_flash > 0.0:
			_fall_flash = maxf(0.0, _fall_flash - (0.4 if _fall_flash > 0.5 else 0.08))
		_fall_wash.position = tl
		_fall_wash_mat.set_shader_parameter(&"dens_top", 9.0 * _fall_flash)
		_fall_wash_mat.set_shader_parameter(&"dens_bottom", 5.0 * _fall_flash)
		_fall_wash_mat.set_shader_parameter(&"solid_steps", 2)
		_fall_wash_mat.set_shader_parameter(&"solid_top", 0.56 * _fall_flash)
		_fall_wash_mat.set_shader_parameter(&"solid_bottom", 0.31 * _fall_flash)
		_fall_wash_mat.set_shader_parameter(&"level", 1.0)
	_dawn_underlight(f and WorldTouches.on(&"fall_underlight") and fall_stage >= 2)
	_dawn_rise(f, tl)
	var mi: bool = f and WorldTouches.on(&"fall_mist") and fall_stage >= 2
	_fall_mist.visible = mi
	if mi:
		_fall_mist.position = tl + Vector2(0.0, 300.0)
		_fall_mist_mat.set_shader_parameter(&"scroll", float(t / 3))
	if f and WorldTouches.on(&"fall_ash"):
		for i: int in _ash.size():
			var a: Vector3 = _ash[i]
			a.y -= a.z
			a.x += sin(float(t) * 0.03 + float(i)) * 0.3
			if a.y < -4.0:
				a.y = 364.0
				a.x = _rng.randf_range(0.0, 640.0)
			_ash[i] = a
	_front.queue_redraw()


## Run 19 C (brief: "the dawn rising through the Fall"): a warm light rising from the bottom of the screen as he falls: its height follows the
## fall's progress (the depth counter, 3000 m -> 0), in hard bands, added light behind the fighters (never over them), dim at its top edge.
func _dawn_rise(on: bool, tl: Vector2) -> void:
	if _fall_dawn == null:
		return
	var depth: float = float(room.get(&"depth_m")) if room.get(&"depth_m") != null else 3000.0
	# Run 19 C (the B2 critic: 3000 m down to about 1000 m was all night; GG's 576 m spot lost its dawn): it starts at the top (3000 m)
	# and is full by full_at_m (1500 m), so the second half of the fall is in the dawn
	var top_m: float = num(&"fall_dawn_rise", "start_m", 3000.0)
	var p: float = clampf((top_m - depth) / maxf(1.0, top_m - num(&"fall_dawn_rise", "full_at_m", 1500.0)), 0.0, 1.0)
	var h: int = int(floorf(p * num(&"fall_dawn_rise", "max_h", 190.0) / 4.0)) * 4
	dawn_h = h if on else 0
	_fall_dawn.visible = on and h >= 8
	if not _fall_dawn.visible:
		return
	_fall_dawn.size = Vector2(656.0, float(h))
	_fall_dawn.position = tl + Vector2(0.0, 376.0 - float(h))
	_fall_dawn_mat.set_shader_parameter(&"size", Vector2(656.0, float(h)))


## A warm light under Desire at the Fall's dawn, on its own light layer (bit 2) so it lifts it and nothing behind it.
func _dawn_underlight(on: bool) -> void:
	var d: Variant = room.get(&"desire")
	if not (d is Node2D) or not is_instance_valid(d):
		return
	if _under == null or not is_instance_valid(_under):
		_under = PointLight2D.new()
		_under.name = "DawnUnderLight"
		_under.texture = WorldTouches.stepped_light(int(num(&"fall_underlight", "radius", 72)), [1.0, 0.7, 0.45, 0.2])
		_under.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_under.color = Color(str(cfg.get("fall_underlight", {}).get("colour", "#e0b8a0")))
		_under.energy = num(&"fall_underlight", "energy", 0.9)
		_under.position = Vector2(0.0, num(&"fall_underlight", "below", 24))
		_under.blend_mode = Light2D.BLEND_MODE_ADD
		_under.range_item_cull_mask = 2
		(d as Node2D).add_child(_under)
		for ci: Node in (d as Node2D).find_children("*", "CanvasItem", true, false):
			(ci as CanvasItem).light_mask |= 2
		(d as CanvasItem).light_mask |= 2
	_under.visible = on


func _in_cloister() -> bool:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return false
	var p: Vector2 = cam.get_screen_center_position()
	return p.x > 1180.0 and p.x < 3200.0 and p.y < 800.0


## How hard the storm is now: 1 at the Cloister's first stage, more at each (rain splashes, drips, ripples).
func storm_k() -> float:
	return 1.0 + (0.5 * float(clo_stage) if WorldTouches.on(&"clo_storm_steps") else 0.0)


func _step_cloister() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var cx: float = cam.get_screen_center_position().x if cam != null else 2000.0
	var k: float = storm_k()
	if WorldTouches.on(&"clo_splashes"):
		for i: int in roundi(num(&"clo_splashes", "per_tick", 2.0) * k):
			var x: int = int(cx) + _rng.randi_range(-330, 330)
			var on_rail: bool = _rng.randf() < 0.3
			_splash.append(Vector3i(x, int(DECK_Y) - (22 if on_rail else 0), 0))
	var keep: Array[Vector3i] = []
	for sp: Vector3i in _splash:
		if sp.z < 6:
			keep.append(Vector3i(sp.x, sp.y, sp.z + 1))
	_splash = keep
	if WorldTouches.on(&"clo_drips") and t % maxi(1, roundi(num(&"clo_drips", "every_f", 7) / k)) == 0:
		var crown: float = floorf((cx + float(_rng.randi_range(-320, 320)) - 1344.0) / 58.0) * 58.0 + 1344.0 + 29.0  # Run 19 C: the arcade's 58 px bays
		_drip.append(Vector3(crown, DECK_Y + 46.0, DECK_Y + 46.0 + float(_rng.randi_range(40, 90))))
	var kd: Array[Vector3] = []
	for d: Vector3 in _drip:
		if d.y < d.z:
			kd.append(Vector3(d.x, d.y + 3.0, d.z))
	_drip = kd
	if WorldTouches.on(&"clo_puddles") and _rng.randf() < 0.25 * k:
		var pd: Vector2i = _puddles[_rng.randi_range(0, _puddles.size() - 1)]
		_ripple.append(Vector3i(pd.x + _rng.randi_range(-pd.y + 2, pd.y - 2), int(DECK_Y), 0))
	var kr: Array[Vector3i] = []
	for r: Vector3i in _ripple:
		if r.z < 10:
			kr.append(Vector3i(r.x, r.y, r.z + 1))
	_ripple = kr
	# Run 19 C (the lead: lightning that briefly shows the god in the Cloister's storm): before 66% the storm hides the dead god; a far
	# stroke every 5-10 s lights the far sky and shows its silhouette for the stroke's ticks (ArenaStack.Layer.strike)
	if clo_stage == 0:
		_clo_next -= 1
		if _clo_next <= 0:
			var al: Variant = room.get(&"arena_ledge")
			if al is ArenaStack:
				(al as ArenaStack).strike(int(num(&"clo_lightning", "god_f", 6)))
				clo_strikes += 1
			_clo_next = _rng.randi_range(int(num(&"clo_lightning", "min_gap_f", 300)), int(num(&"clo_lightning", "max_gap_f", 600)))
	_front.queue_redraw()


var _clo_next: int = 150
var clo_strikes: int = 0  ## tests: far strokes in the Cloister's storm


## Over the deck: splashes (a dot, then two flying pixels), drips (a 1x2 streak from an arch's crown), puddles (a darker, wet line on the
## deck's top with a lit rim) and their ripples (a ring seen edge-on: two pixels running apart).
func draw_front(ci: CanvasItem) -> void:
	splashes_drawn = 0
	ash_drawn = 0
	_draw_impacts(ci)
	if _in_fall() and WorldTouches.on(&"fall_ash"):
		var cam: Camera2D = get_viewport().get_camera_2d()
		var tl: Vector2 = (cam.get_screen_center_position() - Vector2(320.0, 180.0)).floor() if cam != null else Vector2.ZERO
		var cols: Array = cfg.get("fall_ash", {}).get("colours", ["#4b4357", "#8a4410"]) as Array
		for i: int in _ash.size():
			var a: Vector3 = _ash[i]
			ci.draw_rect(Rect2(tl.x + floorf(a.x), tl.y + floorf(a.y), 1.0, 1.0 if a.z < 2.5 else 2.0), Color(str(cols[0 if i % 5 else 1])))
			ash_drawn += 1
	if not _in_cloister():
		return
	var wet: Color = Color(str(cfg.get("clo_puddles", {}).get("colour", "#131833")))
	var rim: Color = Color(str(cfg.get("clo_puddles", {}).get("rim", "#5e6a90")))
	var sc: Color = Color(str(cfg.get("clo_splashes", {}).get("colour", "#8f8aa0")))
	if WorldTouches.on(&"clo_puddles"):
		for pd: Vector2i in _puddles:
			ci.draw_rect(Rect2(float(pd.x - pd.y), DECK_Y, float(pd.y * 2), 1.0), wet)
			ci.draw_rect(Rect2(float(pd.x - pd.y + 2), DECK_Y, float(pd.y * 2 - 4), 1.0), rim if (t / 30) % 2 == 0 else wet)
		for r: Vector3i in _ripple:
			var d: int = r.z / 2 + 1
			ci.draw_rect(Rect2(float(r.x - d), float(r.y), 1.0, 1.0), rim)
			ci.draw_rect(Rect2(float(r.x + d), float(r.y), 1.0, 1.0), rim)
	for sp: Vector3i in _splash:
		splashes_drawn += 1
		if sp.z < 2:
			ci.draw_rect(Rect2(float(sp.x), float(sp.y - 1), 1.0, 1.0), sc)
		else:
			var dx: float = float(sp.z - 1)
			ci.draw_rect(Rect2(float(sp.x) - dx, float(sp.y - 2 - (sp.z % 2)), 1.0, 1.0), sc)
			ci.draw_rect(Rect2(float(sp.x) + dx, float(sp.y - 2 - ((sp.z + 1) % 2)), 1.0, 1.0), sc)
	var dc: Color = Color(str(cfg.get("clo_drips", {}).get("colour", "#5e6a90")))
	for d: Vector3 in _drip:
		ci.draw_rect(Rect2(d.x, floorf(d.y), 1.0, 2.0), dc)


func _in_hall() -> bool:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return true
	return cam.get_screen_center_position().x < 1180.0 and cam.get_screen_center_position().y < 600.0


class TouchLayer:
	extends Node2D
	var owner_t: WorldTouches = null
	var kind: StringName = &"back"

	func _draw() -> void:
		if owner_t == null:
			return
		if kind == &"back":
			owner_t.draw_back(self)
		elif kind == &"front":
			owner_t.draw_front(self)
		elif kind == &"mid":
			owner_t.draw_mid(self)
		else:
			owner_t.draw_floor(self)



# ------------------------------------------------------------------ Run 19 lane C: light from the fight itself
## SHOT POOLS (brief: "shots lighting the floor under them"): a shot within reach of the floor (the Hall's, the Cloister's deck) lays a small
## pool of its own light on the floor under it, in two hard bands, the nearer the brighter; crimson under crimson, gold under gold, violet under
## the cuttable ones; never brighter than the shot. F2 WORLD > SHOTS LIGHT THE FLOOR, numbers in data/world/touches.json "shot_pools".
## IMPACT DUST (brief: "dust and sparks on impacts"): a landed hit throws a few dust motes and two or three sparks that fly and fall for
## about 20 ticks (1 px, the stone's and the spark's colours). F2 WORLD > IMPACT DUST, numbers in "impact_dust".
var shot_pools_drawn: int = 0  ## tests
var impacts: Array[Vector4] = []  ## x, y, vx, vy (world px); the life rides in _impact_life
var _impact_life: Array[int] = []
var _impact_kind: Array[int] = []  ## 0 dust, 1 spark


func _floor_for(x: float) -> float:
	if _in_hall():
		return floor_y
	if _in_cloister():
		return DECK_Y
	return -1.0


func _draw_shot_pools(ci: CanvasItem) -> void:
	shot_pools_drawn = 0
	var reach: float = num(&"shot_pools", "reach", 72.0)
	var cfgp: Dictionary = cfg.get("shot_pools", {}) as Dictionary
	for sh: Node in get_tree().get_nodes_in_group(&"desire_shots"):
		if not (sh is Node2D):
			continue
		var p: Vector2 = (sh as Node2D).global_position
		var fy: float = _floor_for(p.x)
		if fy < 0.0 or p.y > fy or fy - p.y > reach:
			continue
		var near: float = 1.0 - (fy - p.y) / reach
		var key: String = "gold" if sh.get(&"gold") == true else ("violet" if sh.get(&"cuttable") == true else "crimson")
		var cols: Array = cfgp.get(key, ["#5a1e2e", "#7a2e3a"]) as Array
		var hw: float = floorf(4.0 + 8.0 * near)
		var x0: float = floorf(p.x)
		ci.draw_rect(Rect2(x0 - hw, fy, hw * 2.0, 1.0), Color(str(cols[0])))
		if near > 0.45:
			ci.draw_rect(Rect2(x0 - floorf(hw * 0.5), fy, floorf(hw), 1.0), Color(str(cols[1])))
		shot_pools_drawn += 1


func _on_hit_landed(_attacker: Node, _victim: Node, pos: Vector2, _damage: int) -> void:
	if not is_inside_tree():
		return
	var n_dust: int = int(num(&"impact_dust", "dust", 5))
	var n_spark: int = int(num(&"impact_dust", "sparks", 3))
	for i: int in n_dust + n_spark:
		var spark: bool = i >= n_dust
		var a: float = _rng.randf_range(-PI, 0.0)
		var sp: float = _rng.randf_range(1.2, 2.6) if spark else _rng.randf_range(0.3, 0.9)
		impacts.append(Vector4(pos.x, pos.y, cos(a) * sp, sin(a) * sp))
		_impact_life.append(int(num(&"impact_dust", "life_f", 20)) - (0 if spark else _rng.randi_range(0, 6)))
		_impact_kind.append(1 if spark else 0)
	while impacts.size() > 60:
		impacts.pop_front()
		_impact_life.pop_front()
		_impact_kind.pop_front()


func _step_impacts() -> void:
	for i: int in range(impacts.size() - 1, -1, -1):
		var m: Vector4 = impacts[i]
		m.x += m.z
		m.y += m.w
		m.w += 0.12 if _impact_kind[i] == 1 else 0.03
		impacts[i] = m
		_impact_life[i] -= 1
		if _impact_life[i] <= 0:
			impacts.remove_at(i)
			_impact_life.remove_at(i)
			_impact_kind.remove_at(i)


func _draw_impacts(ci: CanvasItem) -> void:
	if impacts.is_empty():
		return
	var cfgd: Dictionary = cfg.get("impact_dust", {}) as Dictionary
	var dust: Color = Color(str(cfgd.get("dust_colour", "#5f5465")))
	var spark: Color = Color(str(cfgd.get("spark_colour", "#f8f2e0")))
	for i: int in impacts.size():
		var m: Vector4 = impacts[i]
		var c: Color = spark if _impact_kind[i] == 1 else dust
		if _impact_kind[i] == 1 and _impact_life[i] < 6:
			c = dust  # a spark cools to dust
		ci.draw_rect(Rect2(floorf(m.x), floorf(m.y), 1.0, 1.0), c)



## ARCADE LANTERN LIGHT (Run 19 C, GG's 04: "the walkway arches below are flat grey"): each Cloister lantern's light spills over the deck's
## edge onto the arcade under it: added light in hard bands (an arc of three steps, widest and dimmest outside), flickering with the
## lanterns. F2 WORLD > ARCADE LANTERN LIGHT, numbers in data/world/touches.json "arcade_lanterns".
func draw_mid(ci: CanvasItem) -> void:
	arcade_drawn = 0
	if not WorldTouches.on(&"clo_lanterns") or not _in_cloister():
		return
	var cols: Array = cfg.get("arcade_lanterns", {}).get("colours", ["#2a1408", "#3b221f", "#5a3a14"]) as Array
	var r0: float = num(&"arcade_lanterns", "radius", 34.0)
	var y0: float = DECK_Y + num(&"arcade_lanterns", "below", 6.0)
	var fl: float = 0.92 + 0.08 * float((t / 6) % 3) / 2.0
	var secs: Variant = room.get(&"sections")
	for x: float in _arcade_glow:
		if secs is Array:  # Run 19 C (the B3 joins pass): no lantern light on an arcade whose deck has fallen (it hung in the gap)
			var si: int = int(floorf((x - float(FinaleRoom.LEDGE_X0)) / float(FinaleRoom.SECTION_W)))
			if si >= 0 and si < (secs as Array).size():
				var sec: LedgeSection = (secs as Array)[si] as LedgeSection
				if sec != null and (sec.falling or sec.rope):
					continue
		for band: int in 3:
			var r: float = floorf(r0 * (1.0 - 0.3 * float(band)) * fl)
			var col: Color = Color(str(cols[band]))
			for yy: int in int(r):
				var hw: float = floorf(sqrt(maxf(0.0, r * r - float(yy * yy) * 2.2)))
				if hw > 0.0:
					ci.draw_rect(Rect2(floorf(x) - hw, y0 + float(yy), hw * 2.0, 1.0), col)
		arcade_drawn += 1
