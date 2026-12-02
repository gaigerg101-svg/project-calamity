class_name SnowLook
extends Node
## Run 37 lane A (docs/goal37/SNOW_LOOK_RULES.md S2, S4-S8): the look of the Snow in ONE node a Snow room adds with one line (SnowLook.build(room, camera, "trail")): it owns
##   - the SKY'S COOLING: the climb-out's warm dusk (the `<scene>_sky_warm` picture) dissolves into the dusk-blue sky (`<scene>_sky_cool`) by the camera's x, a stepped 4x4 Bayer
##     dissolve on whole pixels (game/shaders/snow_dissolve.gdshader, 16 steps, config r37a_look.sky_dissolve), so the grade moves by camera x and nothing swaps (rule S7);
##   - the BAND TINTS: an optional self-grade per band by camera x (config r37a_look.tint: [[x, r, g, b], ...]; identity until tuned, LIGHT_RULES L6);
##   - the SNOWFALL (SnowFall, three depths), and, as they land, the aurora (SnowAurora) and the light sources (SnowLights).
## F2 WORLD > R37 SNOW LOOK (the sky's cooling + the tints), R37 SNOWFALL, R37 AURORA, R37 SNOW LIGHT: ON = new; the Snow itself is reached only through R37 SNOW PASS / JUMP TO.
## Every number is in data/config.json r37a_look / r37a_snow; every F2 row is registered in setup (here), never lazily.

const ROW: StringName = &"r37a_snow_look"
const SECTION: String = "r37a_look"
const DEFAULT_ON: bool = true
const DISSOLVE: Shader = preload("res://game/shaders/snow_dissolve.gdshader")
const STEPS: int = 16
const PLAY_TOP: float = -360.0  ## the play pictures cover world y -360..360 (W's trail / ridge scenes)

var room: Node2D = null
var cam: Camera2D = null
var scene_id: String = "trail"
var cfg: Dictionary = {}
var fall: SnowFall = null
var lights: SnowLights = null
var aurora: SnowAurora = null
var life: SnowLife = null
var sky_level: float = 0.0  ## the cool sky's level now (0 = all warm, 1 = all cool), whole steps (tests, the head message)
var _cool: Sprite2D = null
var _mat: ShaderMaterial = null
var _q: int = -1
var _tint_nodes: Dictionary[String, Node2D] = {}


static func register_f2() -> void:
	if not F2Tunables.has(ROW):
		F2Tunables.add_toggle("WORLD", ROW, "R37 SNOW LOOK",
			"ON (Run 37 A): the Snow's painted sky cools by the camera's x (the climb-out's warm dusk dissolves, in 16 whole-pixel Bayer steps, into dusk-blue) and the bands take their grade tint. Numbers: data/config.json r37a_look. OFF: the warm sky only, no tint", DEFAULT_ON)
	SnowFall.register_f2()
	SnowLights.register_f2()
	SnowAurora.register_f2()


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, DEFAULT_ON)


## The look of `host` (a SnowRoom, or any Node2D that holds the painted bands), for the scene `scene_id` ("trail" | "falls" | "ridge" | "mountain" | "join"). Registers the F2 rows.
static func build(host: Node2D, camera: Camera2D, scene: String) -> SnowLook:
	register_f2()
	if host == null:
		return null
	var l: SnowLook = SnowLook.new()
	l.name = "SnowLook"
	l.room = host
	l.cam = camera
	l.scene_id = scene
	host.add_child(l)
	return l


func _ready() -> void:
	add_to_group(&"snow_look")
	cfg = CombatConfig.section(SECTION)
	process_priority = 25
	if not on():
		return
	lights = SnowLights.build(room, cam, scene_id)
	aurora = SnowAurora.build(room, cam, scene_id)
	_find_bands()
	_play_pictures()
	fall = SnowFall.build(room, cam, scene_id)
	life = SnowLife.build(room, cam, scene_id)  # lane E: moths at the lights, crows over the trail, footprints that fill in (F2 WORLD > R37 SNOW LIFE)


func _find_bands() -> void:
	var cool: Array[Node] = room.find_children("*sky_cool", "Sprite2D", true, false)
	if not cool.is_empty():
		_cool = cool[0] as Sprite2D
		_mat = ShaderMaterial.new()
		_mat.shader = DISSOLVE
		_mat.set_shader_parameter(&"level", 0.0)
		_cool.material = _mat
	if lights != null:
		for sp: Node in room.find_children("*", "Sprite2D", true, false):
			var nm: String = String(sp.name)
			if nm.begins_with(scene_id + "_"):
				var role: String = nm.get_slice("_", 1)
				if ["sky", "far", "mid", "near"].has(role):
					lights.track(sp as CanvasItem, role)
	for kind: String in ["sky", "far", "mid", "near"]:
		for h: Node in room.get_children():
			if String(h.name).begins_with("Band_%s_" % kind) and h is Node2D:
				_tint_nodes[kind] = h as Node2D
				break


## The PLAY BAND: every chunk of the room gets its painted picture (art/arenas/snow/<scene>/play/<chunk file>.png, tools/r37a/snow_play.py: 640 x 720, world y -360..360) as a
## Sprite2D "Play" behind the hero, and the room is told `play_art` is on so W's palette plates stop drawing. A chunk without a picture keeps its plates.
var _play_tex: Dictionary[String, Texture2D] = {}


## Every play picture of the scene is requested on a worker thread at the start (a chunk streaming in must never wait on a PNG: Run 25's 124 ms first frame).
func _preload_play() -> void:
	var rd: Variant = room.get("rd")
	if not (rd is Dictionary):
		return
	for c: Variant in ((rd as Dictionary).get("chunks", []) as Array):
		var p: String = "res://art/arenas/snow/%s/play/%s.png" % [scene_id, String((c as Dictionary).get("id", ""))]
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)


func _play_texture(path: String) -> Texture2D:
	if _play_tex.has(path):
		return _play_tex[path]
	var t: Texture2D = null
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		t = ResourceLoader.load_threaded_get(path) as Texture2D
	if t == null:
		t = load(path) as Texture2D
	_play_tex[path] = t
	return t


func _play_pictures() -> void:
	_preload_play()
	var host: Variant = room.get("chunks_host")
	if not (host is Node2D):
		return
	var rd: Variant = room.get("rd")
	if rd is Dictionary and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://art/arenas/snow/%s/play" % scene_id)):
		(rd as Dictionary)["play_art"] = true
	for c: Node in (host as Node2D).get_children():
		_on_chunk(c)
	(host as Node2D).child_entered_tree.connect(_on_chunk)


func _on_chunk(n: Node) -> void:
	var cn: Node2D = n as Node2D
	if cn == null or cn.get_node_or_null("Play") != null:
		return
	var path: String = "res://art/arenas/snow/%s/play/%s.png" % [scene_id, cn.scene_file_path.get_file().get_basename()]
	if not ResourceLoader.exists(path):
		return
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "Play"
	sp.texture = _play_texture(path)
	sp.centered = false
	var rt: Variant = room.get("room_top")
	sp.position = Vector2(0.0, float(rt) if rt != null else PLAY_TOP)  # the picture covers the scene's whole height: world y room_top .. room_bottom
	sp.z_index = -40
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cn.add_child(sp)
	if lights != null:
		lights.track(sp, "play")
	if aurora != null:
		aurora.add_rim(cn, cn.scene_file_path.get_file().get_basename())


## A keyed value by camera x: keys [[x, v], ...] linear between, clamped at the ends.
static func key_value(keys: Array, x: float) -> float:
	if keys.is_empty():
		return 0.0
	var a0: Array = keys[0] as Array
	if x <= float(a0[0]):
		return float(a0[1])
	for i: int in range(1, keys.size()):
		var a: Array = keys[i - 1] as Array
		var b: Array = keys[i] as Array
		if x < float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (x - float(a[0])) / maxf(1.0, float(b[0]) - float(a[0])))
	return float((keys[keys.size() - 1] as Array)[1])


func _physics_process(_d: float) -> void:
	if not on() or room == null:
		return
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera_2d()
		if cam == null:
			return
	var cp: Vector2 = cam.get_screen_center_position()
	var x: float = cp.x
	if String((cfg.get("sky_axis", {}) as Dictionary).get(scene_id, "x")) == "y":
		x = -cp.y  # a vertical scene (the Falls): the sky cools with ALTITUDE (config keys are px above the foot)
	if _mat != null:
		var keys: Array = (cfg.get("sky_dissolve", {}) as Dictionary).get(scene_id, []) as Array
		var lv: float = key_value(keys, x) if not keys.is_empty() else 1.0
		var q: int = int(roundf(clampf(lv, 0.0, 1.0) * float(STEPS)))
		if q != _q:
			_q = q
			sky_level = float(q) / float(STEPS)
			_mat.set_shader_parameter(&"level", sky_level)
	var tints: Dictionary = (cfg.get("tint", {}) as Dictionary).get(scene_id, {}) as Dictionary
	for kind: String in _tint_nodes.keys():
		var keys2: Array = tints.get(kind, []) as Array
		if keys2.is_empty():
			continue
		var r: float = _chan(keys2, x, 1)
		var g: float = _chan(keys2, x, 2)
		var b: float = _chan(keys2, x, 3)
		_tint_nodes[kind].modulate = Color(r, g, b, 1.0)


static func _chan(keys: Array, x: float, c: int) -> float:
	var ks: Array = []
	for k: Variant in keys:
		var a: Array = k as Array
		ks.append([a[0], a[c]])
	return key_value(ks, x)
