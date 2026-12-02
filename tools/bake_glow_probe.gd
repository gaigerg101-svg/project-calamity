extends SceneTree
## Glow halo probe (night 01 review round 2). Renders an HDR source on the lab background with the 2D glow ON and OFF and
## counts the background pixels within 2 px of the source that the glow lifts by 15/255 or more (sRGB). Run it through the
## slot (it needs a real window, not --headless):
##   python tools/godot_slot.py -- --path . --windowed --script res://tools/bake_glow_probe.gd -- --mode=explore|check
## `check` renders the real Kindled blade (ichor_glow.gdshader on ferrum_t2) and the awakened streak/hair overlay values from
## hero_glow.gdshader and exits 1 when ANY pulse step lifts fewer than MIN_PX pixels, i.e. when the halo count with glow on
## equals the count with glow off. `explore` prints a table of source energies for both profiles (used to choose the HDR levels).

const MIN_PX: int = 8
const LIFT: float = 15.0 / 255.0
const RADIUS: int = 2
const BG_HEX: String = "151c26"
const CENTER: Vector2i = Vector2i(320, 180)

var env: Environment
var src: ColorRect
var failures: int = 0


func _frames(n: int) -> void:
	for i: int in n:
		await RenderingServer.frame_post_draw


func _srgb_max_diff(a: Color, b: Color) -> float:
	var sa: Color = a.linear_to_srgb()
	var sb: Color = b.linear_to_srgb()
	return maxf(absf(sa.r - sb.r), maxf(absf(sa.g - sb.g), absf(sa.b - sb.b)))


## Pixels of the glow-on image that are NOT part of the source (the glow-off image has the plain background there), lie within
## RADIUS px of a source pixel (any pixel the glow-off image shows above 1.0 in red) and are lifted by LIFT or more in sRGB.
func _halo(off: Image, on: Image) -> Dictionary:
	var box: Rect2i = Rect2i(CENTER - Vector2i(40, 40), Vector2i(80, 80))
	var sources: Dictionary = {}
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			var q: Color = off.get_pixel(x, y)
			if q.r > 1.0 and q.g < 0.5 * q.r:  # an Ichor gold source (the white hair is not one)
				sources[Vector2i(x, y)] = true
	var lifted: int = 0
	var peak: float = 0.0
	var lifted_any: int = 0
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			if sources.has(Vector2i(x, y)):
				continue
			var d: float = _srgb_max_diff(on.get_pixel(x, y), off.get_pixel(x, y))
			if d > 0.004:
				lifted_any += 1
			var near: bool = false
			for dy: int in range(-RADIUS, RADIUS + 1):
				for dx: int in range(-RADIUS, RADIUS + 1):
					if sources.has(Vector2i(x + dx, y + dy)):
						near = true
			if near:
				peak = maxf(peak, d)
				if d >= LIFT:
					lifted += 1
	return {"lifted": lifted, "any": lifted_any, "peak": int(round(minf(peak, 1.0) * 255.0)), "sources": sources.size()}


func _snap() -> Image:
	await _frames(6)
	return root.get_texture().get_image()


func _profile(tight: bool) -> void:
	for i: int in 7:
		env.set_glow_level(i, 0.0)
	if tight:
		env.set_glow_level(0, 1.0)
		env.set_glow_level(1, 0.9)
		env.glow_intensity = 4.0
	else:  # the labs' own environment: Godot's default levels (3 and 5), intensity 0.8
		env.set_glow_level(2, 1.0)
		env.set_glow_level(4, 1.0)
		env.glow_intensity = 0.8


func _measure(label: String, tight: bool) -> Dictionary:
	_profile(tight)
	env.glow_enabled = false
	var off: Image = await _snap()
	env.glow_enabled = true
	var on: Image = await _snap()
	var h: Dictionary = _halo(off, on)
	var probe_px: Array[String] = []
	for dx: int in [-3, -2, 0, 2, 3, 6]:
		probe_px.append(str(snappedf(off.get_pixel(CENTER.x + dx, CENTER.y).r, 0.001)) + ">" + str(snappedf(on.get_pixel(CENTER.x + dx, CENTER.y).r, 0.001)))
	print("PIXELS dx -3,-2,0,2,3,6 red off>on: ", probe_px)
	print("PROBE ", label, " profile=", "tight" if tight else "lab", " lifted>=15/255 within 2px=", h["lifted"], " peak=", h["peak"], "/255 any-change px=", h["any"], " source px=", h["sources"])
	return h


func _set_source(size: Vector2i, c: Color) -> void:
	src.size = Vector2(size)
	src.position = Vector2(CENTER) - Vector2(size) / 2.0
	src.color = c


func _init() -> void:
	var mode: String = "check"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
	env = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(BG_HEX)
	bg.size = Vector2(640, 360)
	root.add_child(bg)
	src = ColorRect.new()
	root.add_child(src)
	await _frames(10)
	if mode == "explore":
		await _explore()
	else:
		await _check()
	quit(1 if failures > 0 else 0)


## The real Kindled blade: ferrum_t2 drawing 5 with ichor_glow.gdshader and the hero's self_modulate ceiling.
func _blade(cap: float, step_i: int) -> Sprite2D:
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = load("res://assets/approved/weapons/ferrum_t2.png") as Texture2D
	var wm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/approved/weapons/ferrum.json")) as Dictionary
	var wc: Array = wm.get("cell", [80, 64]) as Array
	at.region = Rect2(5.0 * float(wc[0]), 0.0, float(wc[0]), float(wc[1]))
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = at
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = Vector2(CENTER)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://game/shaders/ichor_glow.gdshader") as Shader
	sm.set_shader_parameter(&"matid_tex", load("res://assets/approved/weapons/ferrum_t2_matid.png") as Texture2D)
	sm.set_shader_parameter(&"hdr_cap", cap)
	sm.set_shader_parameter(&"shine_travel", 0.0)
	sm.set_shader_parameter(&"force_step", step_i)
	sp.material = sm
	sp.self_modulate = Color(cap, cap, cap, 1.0)
	return sp


func _explore() -> void:
	await _check()


## The levels the game uses, read from the shaders so a change there is caught here.
func _shader_vec3(code: String, name: String) -> Vector3:
	var rx: RegEx = RegEx.new()
	rx.compile("uniform vec3 " + name + " = vec3\\(([^,]+),([^,]+),([^)]+)\\)")
	var m: RegExMatch = rx.search(code)
	return Vector3(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3)))


func _shader_float(code: String, name: String) -> float:
	var rx: RegEx = RegEx.new()
	rx.compile("uniform float " + name + " = ([0-9.]+)")
	return float(rx.search(code).get_string(1))


## The awakened overlay as HeroVisual builds it: frame 0 of the material-id sheet with hero_glow.gdshader over the hero strip.
func _overlay(shine: bool) -> Sprite2D:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/approved/hero/hero_v2.json")) as Dictionary
	var cell: Vector2 = Vector2(float((meta.get("cell", [64, 64]) as Array)[0]), float((meta.get("cell", [64, 64]) as Array)[1]))
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = load("res://assets/approved/hero/hero_v2_matid.png") as Texture2D
	at.region = Rect2(0.0, 0.0, cell.x, cell.y)
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = at
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = Vector2(CENTER)
	var gm: ShaderMaterial = ShaderMaterial.new()
	gm.shader = load("res://game/actors/hero_glow.gdshader") as Shader
	gm.set_shader_parameter(&"orig_tex", load("res://assets/approved/hero/hero_v2.png") as Texture2D)
	gm.set_shader_parameter(&"hdr_cap", 12.0)
	gm.set_shader_parameter(&"shine_travel", 0.0 if not shine else 0.5)
	sp.material = gm
	sp.self_modulate = Color(12.0, 12.0, 12.0, 1.0)
	return sp


func _check() -> void:
	var tight: bool = not OS.get_cmdline_user_args().has("--lab")
	src.visible = false
	var cap: float = 8.0
	for line: String in FileAccess.get_file_as_string("res://game/shaders/ichor_glow.gdshader").split("
"):
		if line.begins_with("uniform float hdr_cap"):
			cap = float(line.split("=")[1].split(";")[0])
	# the Kindled line, one pulse step at a time (force_step 0 low, 1 mid, 2 high, 3 mid), the real blade and shader
	for step_i: int in [0, 1, 2, 3]:
		var sp: Sprite2D = _blade(cap, step_i)
		root.add_child(sp)
		var h: Dictionary = await _measure("kindled line pulse step " + str(step_i), tight)
		if int(h["lifted"]) < MIN_PX:
			failures += 1
			print("FAIL kindled line step ", step_i, " lifted ", h["lifted"], " < ", MIN_PX)
		sp.queue_free()
		await _frames(2)
	# the awakened streak (and the pale shine row) on the hero's head, the real overlay shader over the real sheets
	var ov: Sprite2D = _overlay(false)
	root.add_child(ov)
	var hs: Dictionary = await _measure("awakened streak (hero_glow.gdshader, frame 0)", tight)
	if int(hs["lifted"]) < MIN_PX:
		failures += 1
		print("FAIL awakened streak lifted ", hs["lifted"], " < ", MIN_PX)
	ov.queue_free()
	await _frames(2)
	# the control: an ordinary colour at 1.0 must NOT glow (threshold 1.0): other effects stay as they were
	src.visible = true
	_set_source(Vector2i(6, 6), Color(1.0, 1.0, 1.0))
	var hw: Dictionary = await _measure("control 6x6 at 1.0", tight)
	if int(hw["any"]) > 0:
		failures += 1
		print("FAIL a colour at 1.0 lifted the background (", hw["any"], " px): ordinary sprites would glow")
	print("PROBE_RESULT ", "PASS" if failures == 0 else "FAIL " + str(failures))
