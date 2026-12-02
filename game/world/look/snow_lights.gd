class_name SnowLights
extends Node2D
## Run 37 lane A item 4 (docs/goal37/SNOW_LOOK_RULES.md S6; LIGHT_RULES L1-L3, L7): the Snow's light with SOURCES. Every light is a drawn host + a banded light + a reason:
##   lantern  a rest lantern (W draws the lamp): a warm banded pool on the snow round it                     (cold blue world, warm lamp)
##   fire     the waystation's fire: a small drawn fire (3-frame flicker, logs) + a big flickering warm pool
##   window   the hut's lit window: a warm pool spilling on the snow under it
##   ichor    amber seeping under ice / in a pit floor: a drawn crack strip (`w` px) + a flat low pool (a capsule light: wide, never a disc), a two-step pulse
##   brazier  (S6) a lit brazier: a warm pool
## Positions come from the room's data (`rd["lights"]`: [{kind, x, y, w?}], world px, y = the glow's centre). Lights reach the PICTURES only (ROOM_MASK 8: never the hero, an enemy or a danger
## mark; crimson stays the brightest thing), through glow_surface.gdshader (a light adds its colour x the picture's own texel, so the painting returns in the glow). The hero's own key
## (the rim from the low sun / the aurora) is the room's LightRig, built here when the room has none (the Wasteland does the same). <= max_on_screen lights on at once, no occluders.
## Numbers: data/config.json r37a_light. F2 WORLD > R37 SNOW LIGHT. Whole pixels everywhere; no smooth ramp; nothing scaled.

const ROW: StringName = &"r37a_snow_light"
const SECTION: String = "r37a_light"
const DEFAULT_ON: bool = true
const ROOM_MASK: int = 8
const SURFACE_SHADER: String = "res://game/shaders/glow_surface.gdshader"

var room: Node2D = null
var cam: Camera2D = null
var scene_id: String = "trail"
var cfg: Dictionary = {}
var lights: Array[PointLight2D] = []  ## every light made (tests)
var on_screen: int = 0
var rig: LightRig = null
var _surfaces: Dictionary[String, ShaderMaterial] = {}
var _items: Array[Dictionary] = []  ## {node, role, last}: the pictures this node dims / lights
var _seen: Dictionary[int, bool] = {}
var _t: int = 0
var _fires: Array[Dictionary] = []  ## {draw: Node2D, light: PointLight2D}


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R37 SNOW LIGHT",
		"ON (Run 37 A, GG 19 Nov: 'really good glows, lighting'): the Snow's light with sources: warm pools at the rest lanterns, the waystation's fire and window, amber seeping from under ice (a drawn crack + a flat low pool), braziers in the mountain; the hero's rim from the low sun. They light the pictures only (never him or the danger marks). Numbers: data/config.json r37a_light. OFF: the pictures as painted, no pools", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, DEFAULT_ON)


static func build(host: Node2D, camera: Camera2D, scene: String) -> SnowLights:
	if host == null or not on():
		return null
	var l: SnowLights = SnowLights.new()
	l.name = "SnowLights"
	l.room = host
	l.cam = camera
	l.scene_id = scene
	host.add_child(l)
	return l


func _ready() -> void:
	add_to_group(&"snow_lights")
	cfg = CombatConfig.section(SECTION)
	_make_rig()
	var rd: Variant = room.get("rd")
	if rd is Dictionary:
		for v: Variant in ((rd as Dictionary).get("lights", []) as Array):
			_add_source(v as Dictionary)
	if scene_id == "boss":
		_boss_sources()
	process_priority = 24


## Rimefang's Shaft (E's arena has no `rd`): the braziers come from data/bosses/rimefang_arena.json, their glow centre ~20 px over the bowl; the arena's painted layers (Art_arena_*) are tracked
## (the play layer is lit by the braziers, the back and mid layers only take the ambient).
func _boss_sources() -> void:
	var path: String = "res://data/bosses/rimefang_arena.json"
	if FileAccess.file_exists(path):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if j is Dictionary:
			for b: Variant in ((j as Dictionary).get("braziers", []) as Array):
				var a: Array = b as Array
				_add_source({"kind": "brazier", "x": float(a[0]), "y": float(a[1]) - 22.0})
	var roles: Dictionary = {"arena_back": "far", "arena_mid": "mid", "arena_play": "play"}
	for n: String in roles.keys():
		var sp: Node = room.get_node_or_null(NodePath("Art_" + n))
		if sp is CanvasItem:
			track(sp as CanvasItem, String(roles[n]))


func _kind(k: String) -> Dictionary:
	return (cfg.get("kinds", {}) as Dictionary).get(k, {}) as Dictionary


## The hero's key: a LightRig with the area's rim (the low sun's rose on the left in the Trail, cold violet under the aurora), unless the room already has one.
func _make_rig() -> void:
	for c: Node in room.get_children():
		if c is LightRig:
			rig = c as LightRig
			var kc0: Dictionary = (cfg.get("rig", {}) as Dictionary).get(scene_id, {}) as Dictionary
			if float(kc0.get("key_energy", 0.0)) > 0.0:  # a dark room (the shaft): the hero's own key light (LightRig's HeroKey) so he is never lost in it (Run 36 lesson 5)
				rig.hero_key_energy = float(kc0["key_energy"])
				rig.hero_key_color = Color(str(kc0.get("key_colour", "c8d4ff")))
			return
	var rc: Dictionary = (cfg.get("rig", {}) as Dictionary).get(scene_id, {}) as Dictionary
	if rc.is_empty():
		return
	rig = LightRig.new()
	rig.name = "Lighting"
	rig.ambient = Color.WHITE
	rig.no_back_wall = true
	rig.hero_fill = 1.0
	var rim: Color = Color(str(rc.get("rim", "d4b496")))
	rig.hero_rim = rim
	rig.rim_color = rim
	rig.hero_rim_strength = float(rc.get("strength", 1.0))
	var kd: Array = rc.get("key_dir", [-1.0, -0.35]) as Array
	rig.key_dir = Vector2(float(kd[0]), float(kd[1]))
	room.add_child(rig)


func _add_source(d: Dictionary) -> void:
	var kind: String = String(d.get("kind", "lantern"))
	var kd: Dictionary = _kind(kind)
	if kd.is_empty():
		return
	var at: Vector2 = Vector2(roundf(float(d.get("x", 0.0))), roundf(float(d.get("y", 0.0))))
	var col: Color = Color(str(kd.get("colour", "cf9d68")))
	var e: float = float(kd.get("energy", 1.0))
	var bands: int = int(kd.get("bands", 3))
	var l: PointLight2D = null
	var reach: float = float(kd.get("radius", 80))
	if kind == "ichor":
		var w: int = int(d.get("w", kd.get("w", 280)))
		var rad: int = int(kd.get("pool_r", 14))
		l = PointLight2D.new()
		l.texture = BandedLight.capsule_texture(w, rad, bands)
		l.color = col
		l.energy = e
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.shadow_enabled = false
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.set_meta(&"w", w)
		reach = float(w) * 0.5 + float(rad)
		_add_crack(at, w)
	else:
		l = BandedLight.make(int(kd.get("radius", 80)), bands, col, e)
		if kind == "fire":
			_add_fire(at, l)
	l.name = "Light_%s_%d" % [kind, lights.size()]
	l.range_item_cull_mask = ROOM_MASK
	l.position = at + Vector2(float(kd.get("dx", 0.0)), float(kd.get("dy", 0.0)))
	l.set_meta(&"kind", kind)
	l.set_meta(&"reach", reach)
	l.set_meta(&"energy", e)
	add_child(l)
	lights.append(l)


## The Ichor's cracks in a floor: 3-7 separate clusters (never one line across), each a main crack 24-70 px long that wanders and forks, a hot core pixel here and there, drawn once into an
## image (alpha 0/255) and set on the floor's FACE (a few px under the walk line, where cracks are seen from the side). The pool above is the light; this is its host.
func _add_crack(at: Vector2, w: int) -> void:
	var h: int = 14
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(at.x) * 31 + int(at.y)
	var dark: Color = Color("3b221f")
	var mid: Color = Color("8a4410")
	var core: Color = Color("e08a14")
	var x: int = rng.randi_range(6, 30)
	while x < w - 20:
		var ln: int = rng.randi_range(24, 70)
		var y: int = rng.randi_range(4, h - 5)
		for k: int in ln:
			var xx: int = x + k
			if xx >= w - 2:
				break
			if rng.randf() < 0.22:
				y = clampi(y + rng.randi_range(-1, 1), 1, h - 2)
			img.set_pixel(xx, y, mid)
			if rng.randf() < 0.5:
				img.set_pixel(xx, clampi(y + 1, 0, h - 1), dark)
			if k % 11 == 5 and rng.randf() < 0.65:  # a fork: a short twig down or up
				var dir: int = 1 if rng.randf() < 0.5 else -1
				for j: int in rng.randi_range(2, 5):
					img.set_pixel(clampi(xx + j, 0, w - 1), clampi(y + dir * (j + 1), 0, h - 1), mid if j < 3 else dark)
			if k % 17 == 8:
				img.set_pixel(xx, y, core)  # the hot core: a pixel, never a line
		x += ln + rng.randi_range(22, 70)
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(img)
	sp.centered = false
	sp.position = at + Vector2(-float(w) * 0.5, 8.0)  # on the floor's face, a few px under the walk line (the glow's centre is above it)
	sp.z_index = -39
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.light_mask = 0
	add_child(sp)


## The waystation's fire: two logs and a 3-frame flame (palette ichor_1 / ichor_2 / belltower_13), a flat flicker of the pool with it. Drawn by a tiny node (whole pixels).
func _add_fire(at: Vector2, light: PointLight2D) -> void:
	var n: Node2D = Node2D.new()
	n.name = "Fire"
	n.position = at + Vector2(0.0, 6.0)
	n.z_index = -38
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	n.draw.connect(_draw_fire.bind(n))
	_fires.append({"draw": n, "light": light})


func _draw_fire(n: Node2D) -> void:
	var f: int = (_t / int(cfg.get("flicker_ticks", 7))) % 3
	n.draw_rect(Rect2(-9, -2, 18, 3), Color("3b221f"))  # the logs
	n.draw_rect(Rect2(-8, -4, 16, 2), Color("6b4230"))
	var h: int = [11, 9, 12][f]
	n.draw_rect(Rect2(-4, -4 - h, 8, h), Color("8a4410"))
	n.draw_rect(Rect2(-3, -4 - h + 2, 6, h - 2), Color("e08a14"))
	n.draw_rect(Rect2(-1 + (f - 1), -4 - h + 4, 3, h - 5), Color("cf9d68"))  # the pale core (a belltower warm step, never the parry gold)


## A picture the room draws: dim it by the scene's ambient (identity where the scene is not dark) and, for the lit roles, let the glows light it.
func track(ci: CanvasItem, role: String) -> void:
	if ci == null or _seen.has(ci.get_instance_id()):
		return
	_seen[ci.get_instance_id()] = true
	var lit: Array = cfg.get("lit_roles", ["play", "near"]) as Array
	if lit.has(role):
		ci.light_mask = ci.light_mask | ROOM_MASK
		if ci.material == null:
			ci.material = _surface(role)
	_items.append({"node": ci, "role": role, "last": Color(-1.0, 0.0, 0.0)})


func _surface(role: String) -> ShaderMaterial:
	if _surfaces.has(role):
		return _surfaces[role]
	var gains: Dictionary = cfg.get("role_gain", {}) as Dictionary
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(SURFACE_SHADER) as Shader
	m.set_shader_parameter(&"gain", float(gains.get(role, 1.0)))
	_surfaces[role] = m
	return m


func _ambient(role: String, x: float) -> Color:
	var sc: Dictionary = (cfg.get("dark", {}) as Dictionary).get(scene_id, {}) as Dictionary
	if sc.is_empty():
		return Color.WHITE
	var rc: Array = (sc.get("roles", {}) as Dictionary).get(role, [1.0, 1.0, 1.0]) as Array
	var k: float = SnowLook.key_value(sc.get("keys", [[0, 1.0]]) as Array, x)
	return Color(float(rc[0]) * k, float(rc[1]) * k, float(rc[2]) * k, 1.0)


func _process(_d: float) -> void:
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera_2d()
		if cam == null:
			return
	var x: float = cam.get_screen_center_position().x
	var cache: Dictionary = {}
	var i: int = _items.size() - 1
	while i >= 0:
		var it: Dictionary = _items[i]
		if not is_instance_valid(it["node"]):
			_items.remove_at(i)
			i -= 1
			continue
		var role: String = String(it["role"])
		if not cache.has(role):
			cache[role] = _ambient(role, x)
		var want: Color = cache[role] as Color
		if not (it["last"] as Color).is_equal_approx(want):
			(it["node"] as CanvasItem).self_modulate = want
			it["last"] = want
		i -= 1


func _physics_process(_d: float) -> void:
	_t += 1
	if cam == null or not is_instance_valid(cam):
		return
	var pulse: Array = cfg.get("pulse_steps", [1.0, 0.8]) as Array
	var pt: int = int(cfg.get("pulse_ticks", 180))
	var flick: Array = cfg.get("flicker_steps", [1.0, 0.82, 0.92]) as Array
	var ft: int = int(cfg.get("flicker_ticks", 7))
	var view: Rect2 = Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	var cap: int = int(cfg.get("max_on_screen", 12))
	on_screen = 0
	for l: PointLight2D in lights:
		var reach: float = float(l.get_meta(&"reach", 80.0))
		var near: bool = view.grow(reach).has_point(l.global_position)
		var want: bool = near and on_screen < cap
		if want:
			on_screen += 1
		if l.enabled != want:
			l.enabled = want
		if not want:
			continue
		var kind: String = String(l.get_meta(&"kind", ""))
		var e: float = float(l.get_meta(&"energy", 1.0))
		if kind == "ichor":
			l.energy = e * float(pulse[(_t / maxi(1, pt)) % 2])
		elif kind == "fire":
			l.energy = e * float(flick[(_t / maxi(1, ft)) % flick.size()])
	for f: Dictionary in _fires:
		(f["draw"] as Node2D).queue_redraw()
