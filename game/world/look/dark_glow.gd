class_name DarkGlow
extends Node2D
## Run 36 lane L (docs/goal36/LIGHT_RULES.md L1-L4, L7; GG, 19 Nov: "darker areas where the glow actually illuminates things"): the Forest and the
## Deep Forest dark, and every glow they DRAW a real light.
##   F2 WORLD > R36 DARK GLOW (ON): the painted pictures (the sky, the far / mid / near strips, each screen's play art and its props) take the area's
##     ambient on their self_modulate (data/config.json r36l.dark, a multiplier by camera x), and the glows they draw (the Ichor veins, the glowcaps,
##     the bleeding roots: the `_emit` masks, found by tools/r36/l_find_glows.py into data/world/r36_lights.json) each get a BandedLight in their own
##     ramp colour that lights the pictures round them (glow_surface.gdshader: the light's own colour x energy x the picture's flat brightness steps). The lights carry ROOM_MASK: they reach the pictures only, never the hero, an enemy or a danger mark (those stay as drawn, so crimson
##     stays the brightest thing, and he is the clearest thing on screen: the Run 25 room-light design). The painted shafts (additive) and the
##     glow hosts (the `_emit` sprites, the caps) are left as painted: they are the light.
##   OFF = Run 35 exactly: nothing is added or touched.
## No smooth gradient anywhere (BandedLight is stepped and dithered), whole-pixel positions, the pulse is two flat steps.

const ROW: StringName = &"r36l_dark_glow"
const SECTION: String = "r36l"
const LIGHTS_PATH: String = "res://data/world/r36_lights.json"
const SURFACE_SHADER: String = "res://game/shaders/glow_surface.gdshader"
const ROOM_MASK: int = 8  ## RoomLights.ROOM_MASK: the pictures carry it, these lights reach only it

static var _lights_data: Dictionary = {}

var room: ForestRoom = null
var area: String = "forest"
var cfg: Dictionary = {}
var surface: ShaderMaterial = null
var lights: Array[PointLight2D] = []  ## every glow light made (tests, the cap)
var on_screen: int = 0  ## lights touching the view this tick (tests)
var dark_k: float = 1.0  ## the area's darkness multiplier at the camera now (1 = the config's colour)
var _surfaces: Dictionary[String, ShaderMaterial] = {}
var _items: Array[Dictionary] = []  ## {node, role, last}: the pictures this node dims
var _seen: Dictionary[int, bool] = {}
var _pulse_hi: bool = true
var lit_roles: Array = ["play", "prop", "l5"]  ## the pictures a glow lights (the near ones: a light never paints the far sky)


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R36 DARK GLOW",
		"ON (Run 36 L, GG 19 Nov: 'darker areas where the glow really lights things'): the Forest and the Deep take a dark ambient on their pictures and every glow they draw (Ichor veins, glowcaps, bleeding roots) is a real banded light on the bark, the floor and the stone round it; the hero, enemies and danger marks stay as drawn (crimson the brightest). Numbers: data/config.json r36l (dark, light, kinds). OFF: Run 35 (the Forest as GG played it)", true)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true)


static func section() -> Dictionary:
	return CombatConfig.section(SECTION)


static func lights_data() -> Dictionary:
	if _lights_data.is_empty() and FileAccess.file_exists(LIGHTS_PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIGHTS_PATH))
		if v is Dictionary:
			_lights_data = v
	return _lights_data


## A colour from a config array [r, g, b].
static func col3(v: Variant, fallback: Color) -> Color:
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v as Array
		return Color(float(a[0]), float(a[1]), float(a[2]), 1.0)
	return fallback


func _ready() -> void:
	add_to_group(&"dark_glow")
	if room == null:
		return
	area = "deep" if room.data_path == DeepForest.DATA_PATH else "forest"
	cfg = section()
	var lc: Dictionary = cfg.get("light", {}) as Dictionary
	lit_roles = lc.get("lit_roles", lit_roles) as Array
	surface = _surface_for("")
	for holder: Node2D in room.far_layers:
		if not String(holder.name).begins_with("Layer_"):
			continue
		var sp: Sprite2D = null
		for c: Node in holder.get_children():
			if c is Sprite2D:
				sp = c as Sprite2D
				break
		if sp == null:
			continue
		var id: String = String(holder.name).trim_prefix("Layer_")
		_track(sp, id, lit_roles.has(id))  # the front strip dims but is never lit (it passes in front of the hero)
	for c: Node in room.chunks_host.get_children():
		_on_chunk(c)
	room.chunks_host.child_entered_tree.connect(_on_chunk)
	process_priority = 10


## A chunk (a screen) came into the stream: dim its art, light its glows. Later children (a shrine, a prop) are caught too.
func _on_chunk(n: Node) -> void:
	if n == null or _seen.has(n.get_instance_id()):
		return
	_seen[n.get_instance_id()] = true
	for c: Node in n.get_children():
		_mark_child(c)
	if not n.child_entered_tree.is_connected(_mark_child):
		n.child_entered_tree.connect(_mark_child)
	var stem: String = n.scene_file_path.get_file().get_basename()
	var data: Dictionary = lights_data()
	var chunks: Dictionary = data.get("chunks", {}) as Dictionary
	var extra: Dictionary = data.get("extra", {}) as Dictionary
	for src: Variant in (chunks.get(stem, []) as Array) + (extra.get(stem, []) as Array):
		_add_light(n as Node2D, src as Dictionary)


func _mark_child(c: Node) -> void:
	var sp: Sprite2D = c as Sprite2D
	if sp == null or sp.material != null:
		return  # a shaft or a glow (additive material): it is the light
	var nm: String = String(sp.name)
	var path: String = sp.texture.resource_path if sp.texture != null else ""
	if nm.contains("Emit") or nm.begins_with("Shaft") or nm.begins_with("Cap") or path.contains("_emit") or path.contains("glowcap") or path.contains("bleeding_root"):
		return  # a glow host: left as painted (it is what the light is for)
	var role: String = "play" if nm == "Play" else "prop"
	_track(sp, role, lit_roles.has(role))


## The glow_surface material of a picture role: a glow lights the near pictures hard and the far ones less (config light.roles.<role>.gain).
func _surface_for(role: String) -> ShaderMaterial:
	if _surfaces.has(role):
		return _surfaces[role]
	var lc: Dictionary = cfg.get("light", {}) as Dictionary
	var rc: Dictionary = (lc.get("roles", {}) as Dictionary).get(role, {}) as Dictionary
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(SURFACE_SHADER) as Shader
	m.set_shader_parameter(&"gain", float(rc.get("gain", lc.get("gain", 1.0))))
	_surfaces[role] = m
	return m


func _track(ci: CanvasItem, role: String, lit_by_glow: bool) -> void:
	if lit_by_glow:
		ci.light_mask = ci.light_mask | ROOM_MASK
		if ci.material == null:
			ci.material = _surface_for(role)  # glow_surface: the light adds the picture's own undimmed colour, so a glow REVEALS the painting
	_items.append({"node": ci, "role": role, "last": Color(-1.0, 0.0, 0.0)})


func _kind(k: String) -> Dictionary:
	var kinds: Dictionary = cfg.get("kinds", {}) as Dictionary
	return kinds.get(k, kinds.get("ichor", {})) as Dictionary


## One light at a glow. A source with a "tex" is shaped by its own pixels (tools/r36/l_find_glows.py: a banded, dithered distance field round the
## drawn vein or cap, so the light hugs the thing that makes it); one with an "r" is a round banded light (hand-made `extra` anchors).
func _add_light(parent: Node2D, src: Dictionary) -> void:
	if parent == null:
		return
	var kind: String = String(src.get("kind", "ichor"))
	var kd: Dictionary = _kind(kind)
	var e: float = float(src.get("e", kd.get("energy", 0.8)))
	var col: Color = Color(str(kd.get("colour", "e08a14")))
	var l: PointLight2D = null
	var reach: float = 60.0
	if src.has("tex") and ResourceLoader.exists(String(src["tex"])):
		l = PointLight2D.new()
		l.texture = load(String(src["tex"])) as Texture2D
		l.color = col
		l.energy = e
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.shadow_enabled = false
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		reach = maxf(float(src.get("w", 120)), float(src.get("h", 120))) * 0.5
	else:
		var rad: int = int(src.get("r", kd.get("radius", 60)))
		l = BandedLight.make(rad, int(kd.get("bands", 3)), col, e)
		reach = float(rad)
	l.name = "Glow_%s_%d" % [kind, parent.get_child_count()]
	l.range_item_cull_mask = ROOM_MASK
	l.position = Vector2(roundf(float(src.get("x", 0.0))), roundf(float(src.get("y", 0.0))))
	l.set_meta(&"kind", kind)
	l.set_meta(&"reach", reach)
	l.set_meta(&"energy", e)
	parent.add_child(l)
	lights.append(l)


## The picture's colour: the area's ambient for its role x the darkness at the camera (keys: [[x, k], ...], smoothstep between).
func _role_color(role: String) -> Color:
	var dark: Dictionary = (cfg.get("dark", {}) as Dictionary).get(area, {}) as Dictionary
	var c: Color = col3(dark.get(role, dark.get("play", [1.0, 1.0, 1.0])), Color.WHITE)
	return Color(c.r * dark_k, c.g * dark_k, c.b * dark_k, 1.0)


func _k_at(x: float) -> float:
	var keys: Array = ((cfg.get("dark", {}) as Dictionary).get("keys", {}) as Dictionary).get(area, []) as Array
	if keys.is_empty():
		return 1.0
	if x <= float((keys[0] as Array)[0]):
		return float((keys[0] as Array)[1])
	for i: int in range(1, keys.size()):
		var a: Array = keys[i - 1] as Array
		var b: Array = keys[i] as Array
		if x < float(b[0]):
			return lerpf(float(a[1]), float(b[1]), smoothstep(float(a[0]), float(b[0]), x))
	return float((keys[keys.size() - 1] as Array)[1])


func _process(_d: float) -> void:
	if room == null or room.cam == null:
		return
	var c: Vector2 = room.cam.get_screen_center_position()
	dark_k = _k_at(c.x)
	var cache: Dictionary = {}
	var i: int = _items.size() - 1
	while i >= 0:
		var it: Dictionary = _items[i]
		if not is_instance_valid(it["node"]):  # a chunk that streamed out took its pictures with it (check before any cast: a freed cast is an error)
			_items.remove_at(i)
			i -= 1
			continue
		var ci: CanvasItem = it["node"] as CanvasItem
		var role: String = String(it["role"])
		if not cache.has(role):
			cache[role] = _role_color(role)
		var want: Color = cache[role] as Color
		if not (it["last"] as Color).is_equal_approx(want):
			ci.self_modulate = want
			it["last"] = want
		i -= 1


func _physics_process(_d: float) -> void:
	if room == null or room.cam == null:
		return
	var lc: Dictionary = cfg.get("light", {}) as Dictionary
	var steps: Array = lc.get("pulse_steps", [1.0, 0.82]) as Array
	var ticks_per: int = int(lc.get("pulse_ticks", 180))
	_pulse_hi = (room.ticks / maxi(1, ticks_per)) % 2 == 0
	var k: float = float(steps[0 if _pulse_hi else 1])
	var view: Rect2 = Rect2(room.cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	var cap: int = int(lc.get("max_on_screen", 12))
	on_screen = 0
	var i: int = lights.size() - 1
	while i >= 0:
		if not is_instance_valid(lights[i]):
			lights.remove_at(i)
			i -= 1
			continue
		var l: PointLight2D = lights[i]
		var reach: float = float(l.get_meta(&"reach", 60.0))
		var near: bool = view.grow(reach).has_point(l.global_position)
		var want_on: bool = near and on_screen < cap
		if want_on:
			on_screen += 1
		if l.enabled != want_on:
			l.enabled = want_on
		if want_on and String(l.get_meta(&"kind", "")) == "ichor":
			l.energy = float(l.get_meta(&"energy", 0.8)) * k  # the vein's two flat steps (room.VEIN_PULSE_F)
		i -= 1
