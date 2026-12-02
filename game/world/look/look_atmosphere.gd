class_name LookAtmosphere
extends Node2D
## Run 36 lane L item 3 (docs/goal36/LIGHT_RULES.md L3, L6, L7; GG, 19 Nov: "way more shaders, lighting, compositing and layering"): the shared atmosphere of a place,
## one library for every area (game/world/look/), numbers in data/config.json r36l.atmo.<area>. F2 WORLD > R36 ATMOSPHERE (ON; OFF = Run 35 exactly: nothing is added).
##   FOG BANDS    a few additive, ordered-dithered mist bands at fixed altitudes, each at its own parallax and drift (look_fog.gdshader: whole pixels, 0/1 pixels,
##                the cloud moves under a dither fixed to the screen): depth between the planes that can only add a faint tint (never hides a tell).
##   SPORES       drifting motes (1 px dim, 2 px bright), a few of them CARRY a small banded light that reaches the pictures (DarkGlow's lit pictures), so the
##                dark has things floating in it that light what they pass. Whole pixels, no alpha.
##   SWAY         the front strip's leaves move in 1-2 px steps a few times a second (look_sway.gdshader).
## Build: LookAtmosphere.build(room, camera, "forest" | "deep" | "boss"). The pool is made once; nothing is made per frame.

const ROW: StringName = &"r36l_atmosphere"
const SECTION: String = "r36l"
const FOG_SHADER: Shader = preload("res://game/shaders/look_fog.gdshader")
const PATCH_SHADER: Shader = preload("res://game/shaders/look_fog2.gdshader")
const SWAY_SHADER: Shader = preload("res://game/shaders/look_sway.gdshader")
const ROOM_MASK: int = 8  ## the pictures' light layer (RoomLights / DarkGlow)
const BOX_W: float = 704.0  ## the fog rects and the spore window: the view (640) + 32 px each side
const BOX_H: float = 400.0

var cam: Camera2D = null
var area: String = "forest"
var cfg: Dictionary = {}
var fog_bands: Array[Dictionary] = []  ## {rect, f, speed, y, h, phase} (the old ribbons: only when atmo.fog_style = "ribbon")
var fog_patches: Array[Dictionary] = []  ## {rect, f, x0, len, h, speed, base: Color, near: Color or null}: ground patches (the lead 19:50 take)
var floor_y: float = 320.0
var spores: Array[Dictionary] = []  ## {p: Vector2 world px, v: Vector2 px / tick, big: bool, light: PointLight2D or null}
var lit_count: int = 0
var sway_on: bool = false
var _t: int = 0
var _left: float = 0.0
var _top: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spore_col: Color = Color("a8d0c8")


const DEFAULT_ON: bool = true  ## the lead flips this one line if the mist ribbons do not pass his eye beside Run 35 (Run 25 rule L8)


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R36 ATMOSPHERE",
		"ON (Run 36 L, GG 19 Nov: 'way more shaders and layering, even the Forest'): drifting dithered mist bands at two or three depths, floating spores of which a few carry a small light, and the front leaves swaying in 1-2 px steps (Forest, Deep, the Sapheart's room). Numbers: data/config.json r36l.atmo. OFF: Run 35", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, DEFAULT_ON)


## The atmosphere of `room` (a ForestRoom or the boss room) for `area`, or null while the row is off.
static func build(room: Node2D, camera: Camera2D, area_id: String) -> LookAtmosphere:
	if room == null or not on():
		return null  # a null camera is fine: the atmosphere finds the viewport's own
	var a: LookAtmosphere = LookAtmosphere.new()
	a.name = "Atmosphere"
	a.cam = camera
	a.area = area_id
	room.add_child(a)
	return a


func _ready() -> void:
	add_to_group(&"look_atmosphere")
	cfg = ((CombatConfig.section(SECTION).get("atmo", {}) as Dictionary).get(area, {}) as Dictionary)
	_rng.seed = 3611
	z_index = -4  # over the far strips and the play art, behind the fighters
	var atmo: Dictionary = CombatConfig.section(SECTION).get("atmo", {}) as Dictionary
	if bool(atmo.get("fog_on", false)):  # the lead 19:50: fog ships OFF (this key) until the ground-hugging take beats OFF beside it
		if String(atmo.get("fog_style", "patches")) == "ribbon":
			for v: Variant in (cfg.get("fog", []) as Array):
				_add_fog(v as Dictionary)
		else:
			_make_patches()
	var sp: Dictionary = cfg.get("spores", {}) as Dictionary
	_spore_col = Color(str(sp.get("colour", "a8d0c8")))
	_make_spores(sp)
	_apply_sway()
	process_priority = 20


func _add_fog(d: Dictionary) -> void:
	var r: ColorRect = ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h: float = float(d.get("h", 48.0))
	r.size = Vector2(BOX_W, h)
	r.z_index = int(d.get("z", 0))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = FOG_SHADER
	var tint: Array = d.get("tint", [0.1, 0.17, 0.18]) as Array
	m.set_shader_parameter(&"size", Vector2(BOX_W, h))
	m.set_shader_parameter(&"tint", Vector3(float(tint[0]), float(tint[1]), float(tint[2])))
	m.set_shader_parameter(&"dens", float(d.get("dens", 0.5)))
	var ph: float = _rng.randf_range(0.0, 6.28)
	m.set_shader_parameter(&"phase", ph)
	r.material = m
	add_child(r)
	fog_bands.append({"rect": r, "f": float(d.get("f", 0.6)), "speed": float(d.get("speed", 6.0)), "y": float(d.get("y", 200.0)), "h": h})


## GROUND PATCHES (the lead 19:50): islands of mist hugging the ground at two depths (a back layer at parallax 0.5 between the far trunks, a near one at 1.0), each a different
## length with a 100-300 px gap, an irregular top edge, drifting slowly; a near patch sits on every glow the room draws (glowcap, vein tree) and takes its colour, so the mist shows where the
## light is. Config atmo.<area>.patches: [{f, h, len: [min, max], gap: [min, max], tint, dens, speed, up}] (up = px the patch's bottom is above the walk line).
func _make_patches() -> void:
	var host: Node = get_parent()
	floor_y = float(host.get("floor_y")) if host.get("floor_y") != null else 320.0
	var rw: float = float(host.get("room_w")) if host.get("room_w") != null else 1280.0
	var rd: Variant = host.get("rd")
	var glows: Array[Vector3] = _glow_spots(rd as Dictionary if rd is Dictionary else {})  # x, y, kind index (0 ichor, 1 glowcap)
	var layers: Array = cfg.get("patches", []) as Array
	var gcol: Dictionary = {0: Color(str(cfg.get("glow_ichor", "5a2c08"))), 1: Color(str(cfg.get("glow_cap", "10463a")))}
	for li: int in layers.size():
		var ld: Dictionary = layers[li] as Dictionary
		var f: float = float(ld.get("f", 1.0))
		var lens: Array = ld.get("len", [160, 360]) as Array
		var gaps: Array = ld.get("gap", [100, 300]) as Array
		var tint: Array = ld.get("tint", [0.03, 0.05, 0.055]) as Array
		var base: Color = Color(float(tint[0]), float(tint[1]), float(tint[2]))
		var x: float = -420.0
		var x_end: float = rw * f + 760.0
		while x < x_end:
			var ln: float = _rng.randf_range(float(lens[0]), float(lens[1]))
			_add_patch(x, ln, ld, base, f, null)
			x += ln + _rng.randf_range(float(gaps[0]), float(gaps[1]))
		if f >= 0.99:  # the near layer: a patch on each glow, tinted by it
			for g: Vector3 in glows:
				var c: Color = gcol[int(g.z)] as Color
				_add_patch(g.x - 85.0, 170.0, ld, base, f, c)  # the lead 20:35: only within ~80 px of the glow


func _glow_spots(rd: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var data: Dictionary = DarkGlow.lights_data().get("chunks", {}) as Dictionary
	for c: Variant in (rd.get("chunks", []) as Array):
		var cd: Dictionary = c as Dictionary
		var id: String = String(cd.get("id", ""))
		for s: Variant in (data.get(id, []) as Array):
			var sd: Dictionary = s as Dictionary
			var k: String = String(sd.get("kind", ""))
			if k == "ichor" or k == "glowcap":
				out.append(Vector3(float(cd.get("x0", 0.0)) + float(sd.get("x", 0.0)), float(sd.get("y", 0.0)), 0.0 if k == "ichor" else 1.0))
	return out


func _add_patch(x0: float, ln: float, ld: Dictionary, base: Color, f: float, near: Variant) -> void:
	var h: float = float(ld.get("h", 44.0))
	var r: ColorRect = ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(roundf(ln), h)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = PATCH_SHADER
	m.set_shader_parameter(&"size", Vector2(roundf(ln), h))
	var col: Color = base if near == null else Color(clampf(base.r + (near as Color).r, 0.0, 1.0), clampf(base.g + (near as Color).g, 0.0, 1.0), clampf(base.b + (near as Color).b, 0.0, 1.0))
	m.set_shader_parameter(&"tint", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter(&"dens", float(ld.get("dens", 1.0)))
	m.set_shader_parameter(&"phase", _rng.randf_range(0.0, 6.28))
	m.set_shader_parameter(&"fade_bottom", 1.0 if float(ld.get("up", 0.0)) > 4.0 else 0.0)
	m.set_shader_parameter(&"two_steps", 1.0 if f >= 0.99 else 0.0)
	r.material = m
	r.visible = false
	add_child(r)
	fog_patches.append({"rect": r, "f": f, "x0": x0, "len": ln, "h": h, "speed": float(ld.get("speed", 4.0)), "up": float(ld.get("up", 0.0))})


func _make_spores(sp: Dictionary) -> void:
	var n: int = int(sp.get("n", 18))
	lit_count = int(sp.get("lit", 0))
	var le: float = float(sp.get("light_energy", 0.4))
	var lr: int = int(sp.get("light_radius", 14))
	var col: Color = Color(str(sp.get("light_colour", sp.get("colour", "a8d0c8"))))
	var spd: float = float(sp.get("speed", 0.18))
	for i: int in n:
		var s: Dictionary = {"p": Vector2(_rng.randf_range(0.0, BOX_W), _rng.randf_range(0.0, BOX_H)),
			"v": Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.35, 0.25)) * spd * 2.0, "big": i % 3 == 0, "light": null, "ph": _rng.randf_range(0.0, 6.28)}
		if i < lit_count:
			var l: BandedLight = BandedLight.make(lr, 2, col, le)
			l.name = "SporeLight%d" % i
			l.range_item_cull_mask = ROOM_MASK
			add_child(l)
			s["light"] = l
			s["big"] = true
		spores.append(s)


## The front strip's sway (only while it is the new strip: R36 LAYERS): its leaves hang below the strip's anchor row.
func _apply_sway() -> void:
	var sw: Dictionary = cfg.get("sway", {}) as Dictionary
	if sw.is_empty() or not LookLayers.on():
		return
	var host: Node = get_parent()
	for c: Node in host.get_children():
		if String(c.name) != "Layer_fg":
			continue
		for s: Node in c.get_children():
			var sp: Sprite2D = s as Sprite2D
			if sp != null and sp.material == null and sp.texture != null and sp.texture.resource_path == LookLayers.FG_PATH:
				var m: ShaderMaterial = ShaderMaterial.new()
				m.shader = SWAY_SHADER
				m.set_shader_parameter(&"amp", float(sw.get("amp", 1.6)))
				m.set_shader_parameter(&"steps", float(sw.get("steps", 5.0)))
				m.set_shader_parameter(&"speed", float(sw.get("speed", 1.1)))
				m.set_shader_parameter(&"anchor_row", float(sw.get("anchor_row", 331.0)))
				m.set_shader_parameter(&"reach", float(sw.get("reach", 70.0)))
				sp.material = m
				sway_on = true


func _physics_process(_d: float) -> void:
	_t += 1
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera_2d()
		if cam == null:
			return
	var c: Vector2 = cam.get_screen_center_position()
	_left = roundf(c.x - 320.0)
	_top = roundf(c.y - 180.0)
	for b: Dictionary in fog_bands:
		var r: ColorRect = b["rect"] as ColorRect
		r.global_position = Vector2(_left - 32.0, roundf(float(b["y"]) - float(b["h"]) * 0.5))
		var m: ShaderMaterial = r.material as ShaderMaterial
		m.set_shader_parameter(&"scroll", floorf(_left * float(b["f"]) + float(_t) * float(b["speed"]) / 60.0))
	for pt: Dictionary in fog_patches:
		var f: float = float(pt["f"])
		var px: float = roundf(float(pt["x0"]) + _left * (1.0 - f))
		var r: ColorRect = pt["rect"] as ColorRect
		var vis: bool = px + float(pt["len"]) > _left - 20.0 and px < _left + 660.0
		if r.visible != vis:
			r.visible = vis
		if vis:
			r.global_position = Vector2(px, roundf(floor_y - float(pt["up"]) - float(pt["h"])))
			(r.material as ShaderMaterial).set_shader_parameter(&"scroll", floorf(_left * f * 0.0 + float(_t) * float(pt["speed"]) / 60.0))
	for s: Dictionary in spores:
		var p: Vector2 = s["p"] as Vector2
		p += (s["v"] as Vector2) + Vector2(sin(float(_t) * 0.021 + float(s["ph"])) * 0.06, 0.0)
		s["p"] = p
		var l: BandedLight = s["light"] as BandedLight
		if l != null:
			l.global_position = _world(p).round()
	if _t % 2 == 0:
		queue_redraw()


## A spore's world position: its window position wrapped round the camera (so it scrolls with the world and never leaves the view's box).
func _world(p: Vector2) -> Vector2:
	var x: float = _left - 32.0 + fposmod(p.x - (_left - 32.0), BOX_W)
	var y: float = _top - 20.0 + fposmod(p.y - (_top - 20.0), BOX_H)
	return Vector2(x, y)


func _draw() -> void:
	var dim: Color = Color(_spore_col.r * 0.55, _spore_col.g * 0.55, _spore_col.b * 0.55, 1.0)
	for s: Dictionary in spores:
		var w: Vector2 = _world(s["p"] as Vector2).round()
		if bool(s["big"]):
			draw_rect(Rect2(w - global_position, Vector2(2.0, 1.0)), _spore_col)
			draw_rect(Rect2(w - global_position + Vector2(0.0, 1.0), Vector2(1.0, 1.0)), dim)
		else:
			draw_rect(Rect2(w - global_position, Vector2.ONE), dim)
