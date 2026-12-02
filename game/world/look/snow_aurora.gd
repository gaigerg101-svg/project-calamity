class_name SnowAurora
extends Node2D
## Run 37 lane A item 3 (docs/goal37/SNOW_LOOK_RULES.md S5; GG 19 Nov: "northern-light colours in some backgrounds"): the AURORA, in two parts that share one set of folds:
##   the SKY    a full-screen additive rect behind the far wall (z -94, between the sky and the mountains) running game/shaders/snow_aurora.gdshader: three curtains with a hard lower
##              edge, a soft upper fade, ray columns, four flat colour bands (violet fringe, green, teal, blue), dither only at the band edges; slow drift (a step counter at 12 Hz).
##   the LIGHT  it lights the snow's top planes: every play picture has a rim picture (art/arenas/snow/<scene>/play_rim/<chunk>.png: the 1-3 px lip along each top edge, written by
##              tools/r37a/snow_play.py) tinted green-violet by the aurora's intensity at that world x (snow_aurora_rim.gdshader, flat steps): a light on the picture, never a recolour.
##   SnowAurora.lit_at(world_pos) -> 0..1: how much aurora light reaches that point (the Rime Wisp is seen only inside it): the curtain's intensity at that x, 0 where the scene has none.
## `level` by camera x from config r37a_aurora.level.<scene> (faint behind the Trail's clear windows, full on the ridge). F2 WORLD > R37 AURORA. Numbers: data/config.json r37a_aurora.

const ROW: StringName = &"r37a_snow_aurora"
const SECTION: String = "r37a_aurora"
const DEFAULT_ON: bool = true
const SKY_SHADER: Shader = preload("res://game/shaders/snow_aurora.gdshader")
const RIM_SHADER: Shader = preload("res://game/shaders/snow_aurora_rim.gdshader")
const Z_SKY: int = -94

static var instance: SnowAurora = null

var room: Node2D = null
var cam: Camera2D = null
var scene_id: String = "ridge"
var cfg: Dictionary = {}
var level: float = 0.0  ## the aurora's strength at the camera now
var rect: ColorRect = null
var _mat: ShaderMaterial = null
var _rims: Array[ShaderMaterial] = []
var _t: int = 0
var _step: int = 0


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R37 AURORA",
		"ON (Run 37 A, GG 19 Nov: 'northern-light colours'): the Snow's night sky has aurora curtains (a hard lower edge, a soft top, green / teal / violet / blue bands, dither only at the band edges, a slow drift) and they LIGHT the snow's top planes green-violet; faint behind the Trail's clear windows, full on the ridge. Numbers: data/config.json r37a_aurora. OFF: the plain sky", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, DEFAULT_ON)


static func build(host: Node2D, camera: Camera2D, scene: String) -> SnowAurora:
	if host == null or not on():
		return null
	var a: SnowAurora = SnowAurora.new()
	a.name = "SnowAurora"
	a.room = host
	a.cam = camera
	a.scene_id = scene
	host.add_child(a)
	return a


## How much aurora light reaches `world_pos` (0..1): the curtain's intensity at that x (the same folds as the sky and the rims), in 3 flat steps; 0 when the scene has no aurora.
static func lit_at(world_pos: Vector2) -> float:
	var a: SnowAurora = instance
	if a == null or not is_instance_valid(a) or a.level < 0.05:
		return 0.0
	var tt: float = float(a._step)
	var ray: float = 0.5 + 0.5 * sin(world_pos.x * 0.0105 + tt * 0.045)
	var s: float = (0.35 + 0.65 * ray) * (0.82 + 0.18 * (1.0 if sin(tt * 0.07) >= 0.0 else 0.0)) * a.level
	return floorf(clampf(s, 0.0, 1.0) * 3.0) / 3.0


func _ready() -> void:
	add_to_group(&"snow_aurora")
	instance = self
	cfg = CombatConfig.section(SECTION)
	rect = ColorRect.new()
	rect.name = "AuroraSky"
	rect.size = Vector2(640.0, 360.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = Z_SKY
	rect.z_as_relative = false
	_mat = ShaderMaterial.new()
	_mat.shader = SKY_SHADER
	# R58Y begin
	_mat.shader = R58Ridge.aurora_shader(scene_id, SKY_SHADER)  # Run 58 Y: the ridge's soft lower edge with WORLD > R58 RIDGE ON (the same uniforms; lit_at untouched)
	# R58Y end
	var cols: Dictionary = cfg.get("colours", {}) as Dictionary
	for k: String in ["c_low", "c_a", "c_b", "c_hi"]:
		if cols.has(k):
			var c: Array = cols[k] as Array
			_mat.set_shader_parameter(StringName(k), Color(float(c[0]), float(c[1]), float(c[2])))
	_mat.set_shader_parameter(&"base_y", float((cfg.get("base_y", {}) as Dictionary).get(scene_id, 150.0)))
	_mat.set_shader_parameter(&"drapes", 1.0 if scene_id == "ridge" else 0.0)  # Run 40 B (one-line hook): the drapes on the ridge only (S4/S5, lane B); every other piece keeps Run 37's sheet
	rect.material = _mat
	add_child(rect)
	process_priority = 22


func _exit_tree() -> void:
	if instance == self:
		instance = null


## A chunk's rim picture (the lit lip): called by SnowLook for every chunk that has its play picture.
func add_rim(chunk: Node2D, stem: String) -> void:
	var path: String = "res://art/arenas/snow/%s/play_rim/%s.png" % [scene_id, stem]
	if not ResourceLoader.exists(path) or chunk.get_node_or_null("AuroraRim") != null:
		return
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "AuroraRim"
	sp.texture = load(path) as Texture2D
	sp.centered = false
	var rt: Variant = room.get("room_top")
	sp.position = Vector2(0.0, float(rt) if rt != null else -360.0)
	sp.z_index = -39
	sp.light_mask = 0
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = RIM_SHADER
	m.set_shader_parameter(&"x0", chunk.global_position.x)
	m.set_shader_parameter(&"level", level)
	sp.material = m
	chunk.add_child(sp)
	_rims.append(m)
	if _rims.size() > 48:
		_rims.remove_at(0)  # a streamed-out chunk took its picture with it; the oldest materials are not updated any more


func _physics_process(_d: float) -> void:
	_t += 1
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera_2d()
		if cam == null:
			return
	var c: Vector2 = cam.get_screen_center_position()
	var left: float = roundf(c.x - 320.0)
	var top: float = roundf(c.y - 180.0)
	var keys: Array = (cfg.get("level", {}) as Dictionary).get(scene_id, []) as Array
	level = clampf(SnowLook.key_value(keys, c.x) if not keys.is_empty() else 0.0, 0.0, 1.0)
	rect.global_position = Vector2(left, top)
	rect.visible = level > 0.01
	if _t % int(cfg.get("step_ticks", 5)) == 0:
		_step += 1
	_mat.set_shader_parameter(&"t", float(_step))
	_mat.set_shader_parameter(&"x_off", floorf(left * float(cfg.get("drift", 0.03))))
	_mat.set_shader_parameter(&"level", level)
	var i: int = _rims.size() - 1
	while i >= 0:
		_rims[i].set_shader_parameter(&"t", float(_step))
		_rims[i].set_shader_parameter(&"level", level)
		i -= 1
