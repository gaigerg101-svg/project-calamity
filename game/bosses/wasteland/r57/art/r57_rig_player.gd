class_name R57RigPlayer
extends Node2D
## Run 57 lane D: the Iron Procession DRAWN. Implements lane W's ART API (docs/goal57/BOSS_DESIGN.md section 8.4, v2 2c71f92d1): W's boss adds this
## node as its child "Art" at the boss's origin (the floor under the hull's centre) and calls, each tick, only the functions below.
##
## How it draws (the pinned method, docs/goal55/ANIM_BAKEOFF.md): every pose is a row of baked drawings (tools/r57d/rig57.py: PixelLab-drawn RIGID
## parts posed offline by the rig, RotSprite, alpha 0/255), one CELL per drawing (data "cell", the origin at data "origin"), in two depth groups:
##   * Back  (far legs, z_back): drawn BEHIND the hero (he can stand under the belly);
##   * Front (the hull, the near legs, the roof, the plate, the blade; z_front): drawn IN FRONT of him.
## The OVERLAYS (the turret head on 32 baked angles x 3 barrel states, the stump, the pod on 4 baked tilts + broken, the plate's and the vents' glow,
## the lower dozer blade) are sprites placed on each drawing's ANCHORS (data poses.<pose>.anchors[i]), pre-rotated offline for the hull's tilt
## (tools/r57d/overlays57.py: the row = the nearest of data "rot_steps"). Never scaled or rotated in Godot: flip_h only (every cell is mirrored
## about its pivot column), whole-pixel positions only (CLAUDE.md zero-mixel rules).
## A pose the data does not have plays `stand`, and drawn_pose() then says `stand` (the reader reads what is ON SCREEN, never what was asked).

const DATA_PATH: String = "res://data/bosses/r57_boss_rig.json"
const FLASH_F: int = 2  ## hit_flash: ticks of the outline-keeping white fill (HitReaction's shader)
const BREAK_FLASH_F: int = 6  ## a part's break: its drawing flashes this long
## the break effects: data/fx_picks.json row 65 (Debris throw, explosions/dirt-explosion) recoloured to the machine's ramp (data "fx")
const GLOW_COLS: Dictionary = {&"plate": [&"off", &"red", &"gold"], &"barrel": [&"off", &"red", &"gold"], &"vents": [&"off", &"red", &"amber"]}

static var data_path: String = DATA_PATH  ## tests may point at their own copy

var data: Dictionary = {}
var cell: Vector2i = Vector2i(240, 176)
var origin: Vector2i = Vector2i(120, 172)
var facing: int = 1
var pose_asked: StringName = &"stand"
var pose_shown: StringName = &"stand"
var frame_shown: int = 0
var aim_angle: float = 0.0  ## world radians (0 = right, y down)
var aim_index: int = 0  ## the baked angle shown (0..31, in the drawing's own facing)
var pod_step: int = 0
var broken: Dictionary = {}  ## &"turret" / &"pod" / &"armour" -> true
var glow: Dictionary = {&"plate": &"off", &"vents": &"off", &"barrel": &"off", &"eye": &"amber"}
var blade_target: bool = false  ## set_blade(down)
var blade_k: float = 0.0  ## 0 raised .. 1 down (slides over the data's slide_ticks)
var dim: float = 0.0
var flash_left: Dictionary = {}  ## part -> ticks left
var anchors: Dictionary = {}  ## the drawing on screen's anchors (origin coords) + "rot"
var pose_t: int = 0  ## the t of the last set_pose
var _shed_burst: bool = false

var back: Node2D = null
var front: Node2D = null
var body_back: Sprite2D = null
var body_front: Sprite2D = null
var blade: Sprite2D = null
var plate: Sprite2D = null
var vents: Sprite2D = null
var eye: Sprite2D = null
var pod: Sprite2D = null
var turret_base: Sprite2D = null
var turret_head: Sprite2D = null
var shed_plates: Array[Sprite2D] = []  ## the shed's flying armour plates (data "shed_plates", batch X3)
var _tex: Dictionary = {}


static var last_ready_us: int = 0  ## perf: the last _ready's cost (tools/r57d/perf57.gd reads it)


func _ready() -> void:
	var t0: int = Time.get_ticks_usec()
	load_data()
	for k: Variant in (data.get("sheets", {}) as Dictionary).keys():
		_texture(String(k))  # every sheet loaded with the boss, never on the tick a part breaks or the armour sheds (a load there is a frame spike)
	_build()
	_show()
	_warm()
	var b: Node = get_parent()
	if b != null and b.has_signal(&"phase_changed"):
		b.connect(&"phase_changed", _on_phase_changed)
	last_ready_us = Time.get_ticks_usec() - t0


## The ARMOUR WORN (the lead 03:13: visible progress between the 60 % and the 25 % lines without a new body): from phase 2 the hull is the worn
## variant (batch X7: scorch, pocks, the front plate torn open; body_front_worn, baked into every pose); the shed (armour broken) still wins.
## The boss's own phase_changed(2) switches it, on the tick its part breaks (under that flash), so lane W changes nothing; set_wear() for tools.
var wear: int = 0


func set_wear(level: int) -> void:
	if level == wear:
		return
	wear = level
	_show()


func _on_phase_changed(to: int) -> void:
	set_wear(1 if to >= 2 else 0)


## W 03:20: the arena's remaining spikes were FIRST DRAWS (a texture's or a material's first use on the GPU: 52-188 ms on the tick a new sheet or
## the hit flash first shows). So every sheet and both flash materials are drawn once in the first frames: one Sprite2D per sheet showing ONE
## transparent pixel of it at the origin, under the floor line (nothing visible), freed after WARM_F ticks.
const WARM_F: int = 3
var _warm_left: int = 0
var _warm_node: Node2D = null


func _warm() -> void:
	_warm_node = Node2D.new()
	_warm_node.name = "Warm"
	add_child(_warm_node)
	var i: int = 0
	for k: Variant in (data.get("sheets", {}) as Dictionary).keys():
		var t: Texture2D = _texture(String(k))
		if t == null:
			continue
		var px: Vector2i = Vector2i(t.get_width() - 1, t.get_height() - 1)  # the bottom-right pixel: empty in every sheet (cells centre their drawing; the atlases end in a part-filled shelf)
		var s: Sprite2D = Sprite2D.new()
		s.texture = t
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(Vector2(px), Vector2.ONE)
		s.position = Vector2(float(i % 8), 2.0)
		if i < 2:
			s.material = HitReaction.material_for(i == 1)  # the white and the gold flash: their shader compiled now, not on the first hit
		# R58B begin: the local hit flash's shader compiled now too (its own material, never shared)
		elif i == 2 and r58b_shader() != null:
			var wm: ShaderMaterial = ShaderMaterial.new()
			wm.shader = r58b_shader()
			s.material = wm
		# R58B end
		_warm_node.add_child(s)
		i += 1
	_warm_left = WARM_F


# R58B begin: the parsed rig data and the sheets are kept in statics (F's 10:19 probe: 73.8 ms inside this node's _ready on every arena build and every
# retry's reload: the JSON parse and the sheets' loads); a test that points data_path elsewhere gets its own entry
static var _r58b_data_cache: Dictionary = {}  ## data_path -> the parsed dict
static var _r58b_tex_cache: Dictionary = {}  ## res path -> Texture2D (held: never freed and re-read between two fights)


## Lane F's warm list (R58Warm) calls this ahead of the arena: the rig's JSON parsed and its sheets loaded into the statics above, off the arena's frame.
static func warm() -> void:
	if not _r58b_data_cache.has(data_path) and FileAccess.file_exists(data_path):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
		if v is Dictionary:
			_r58b_data_cache[data_path] = v
	var d: Dictionary = _r58b_data_cache.get(data_path, {}) as Dictionary
	for k: Variant in (d.get("sheets", {}) as Dictionary).values():
		var p: String = String(k)
		if p != "" and not _r58b_tex_cache.has(p) and ResourceLoader.exists(p):
			_r58b_tex_cache[p] = load(p) as Texture2D
# R58B end


func load_data() -> void:
	data = {}
	# R58B begin
	if _r58b_data_cache.has(data_path):
		data = _r58b_data_cache[data_path] as Dictionary
	# R58B end
	elif FileAccess.file_exists(data_path):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
		if v is Dictionary:
			data = v as Dictionary
			_r58b_data_cache[data_path] = data  # R58B
	var c: Array = data.get("cell", [240, 176]) as Array
	cell = Vector2i(int(c[0]), int(c[1]))
	var o: Array = data.get("origin", [120, 172]) as Array
	origin = Vector2i(int(o[0]), int(o[1]))


func _texture(key: String) -> Texture2D:
	if _tex.has(key):
		return _tex[key] as Texture2D
	var p: String = String((data.get("sheets", {}) as Dictionary).get(key, ""))
	# R63H begin
	var r63s: Dictionary = data.get("r63_sheets", {}) as Dictionary
	if R63Scope.boss_wh() and r63s.has(key) and ResourceLoader.exists(String(r63s[key])):
		p = String(r63s[key])  # B3 (A's film: the ram's blade refilled flat magenta / gold): lane A's hot blade and rim-only plate, the same cells and columns
	# R63H end
	var t: Texture2D = null
	if _r58b_tex_cache.has(p):  # R58B
		t = _r58b_tex_cache[p] as Texture2D
	elif p != "" and ResourceLoader.exists(p):
		t = load(p) as Texture2D
		_r58b_tex_cache[p] = t  # R58B
	_tex[key] = t
	return t


func _sprite(parent: Node, n: String, tex_key: String) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.name = n
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_enabled = true
	s.texture = _texture(tex_key)
	s.visible = false
	parent.add_child(s)
	return s


func _build() -> void:
	back = Node2D.new()
	back.name = "Back"
	back.z_index = int(data.get("z_back", -1))
	add_child(back)
	front = Node2D.new()
	front.name = "Front"
	front.z_index = int(data.get("z_front", 1))
	add_child(front)
	body_back = _sprite(back, "BodyBack", "body_back")
	body_front = _sprite(front, "BodyFront", "body_front")
	blade = _sprite(front, "Blade", "blade")
	plate = _sprite(front, "Plate", "plate")
	vents = _sprite(front, "Vents", "vents")
	eye = _sprite(front, "EyeOff", "eye")
	pod = _sprite(front, "Pod", "pod")
	turret_base = _sprite(front, "TurretBase", "turret_base")
	turret_head = _sprite(front, "TurretHead", "turret")
	var sp: Dictionary = data.get("shed_plates", {}) as Dictionary
	for i: int in int(sp.get("count", 0)):
		shed_plates.append(_sprite(front, "ShedPlate%d" % i, "plates"))


# ---------------------------------------------------------------- the API (BOSS_DESIGN.md 8.4)

## t: ticks since the pose began; for a pose with "by_px" (walk, ram) t is the px walked (signed: < 0 plays it backwards).
func set_pose(p: StringName, t: int) -> void:
	pose_asked = p
	var poses: Dictionary = data.get("poses", {}) as Dictionary
	var key: String = String(p)
	if not poses.has(key):
		key = "stand"
	pose_shown = StringName(key)
	pose_t = t
	frame_shown = frame_at(key, t)
	var pd: Dictionary = poses.get(key, {}) as Dictionary
	if pd.has("blade"):
		blade_target = float(pd["blade"]) > 0.5
	_show()


func set_facing(dir: int) -> void:
	facing = -1 if dir < 0 else 1
	_show()


func aim_turret(angle: float) -> void:
	aim_angle = angle
	_show()


func tilt_pod(step: int) -> void:
	pod_step = clampi(step, 0, 3)
	_show()


func break_part(id: StringName) -> void:
	if id == &"":
		broken.clear()
	else:
		var fresh: bool = not broken.has(id)
		broken[id] = true
		if fresh and (id == &"turret" or id == &"pod"):
			_break_burst(id)
	_show()


## The part-break flash: the broken part's drawing flashes (the outline-keeping white, BREAK_FLASH_F ticks) and the kept debris effect
## (data/fx_picks.json row 65 "Debris throw": explosions/dirt-explosion, game id finale_debris_throw) bursts from it. Effects are pixelfx only.
func _break_burst(id: StringName) -> void:
	flash_left[id] = BREAK_FLASH_F
	var at: Vector2 = _anchor("ring" if id == &"turret" else "pod_hinge") + (Vector2(0.0, -8.0) if id == &"turret" else Vector2(18.0, -14.0))
	burst(&"break", at)


## One of the machine's own break effects (data "fx": the kept pick row 65 recoloured to its ramp by tools/r57d/fx57.py) at a local point:
## an AnimatedSprite2D under the boss's parent (world-locked), whole pixels, flip_h only, freed when it ends.
func burst(kind: StringName, local_at: Vector2) -> AnimatedSprite2D:
	var fd: Dictionary = (data.get("fx", {}) as Dictionary).get(String(kind), {}) as Dictionary
	var tex: Texture2D = _texture("fx_" + String(kind))
	if fd.is_empty() or tex == null or not is_inside_tree() or get_parent() == null or get_parent().get_parent() == null:
		return null
	var c: Array = fd.get("cell", [96, 96]) as Array
	var pv: Array = fd.get("pivot", [48, 48]) as Array
	var ms: Array = fd.get("ms", []) as Array
	var sf: SpriteFrames = SpriteFrames.new()
	sf.set_animation_loop(&"default", false)
	sf.set_animation_speed(&"default", 15.0)
	for i: int in int(fd.get("frames", 0)):
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(float(i * int(c[0])), 0.0, float(c[0]), float(c[1]))
		sf.add_frame(&"default", at, (float(ms[i]) / 66.7) if i < ms.size() else 1.0)
	var s: AnimatedSprite2D = AnimatedSprite2D.new()
	s.name = "R57Burst_" + String(kind)
	s.sprite_frames = sf
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.flip_h = facing < 0
	s.z_index = 2
	var w: float = float(c[0])
	var tl: Vector2 = Vector2(local_at.x - float(pv[0]), local_at.y - float(pv[1])) if facing > 0 else Vector2(-local_at.x - (w - float(pv[0])), local_at.y - float(pv[1]))
	get_parent().get_parent().add_child(s)
	s.global_position = (global_position + tl).round()
	s.animation_finished.connect(s.queue_free)
	s.play(&"default")
	return s


## The blade lowers to the floor (down) or rises into its slot, over the data's slide_ticks (8); the ram poses lower it themselves.
func set_blade(down: bool) -> void:
	blade_target = down


func hit_flash(part: StringName) -> void:
	flash_left[part] = FLASH_F + 1  # this node ticks after the boss on the same tick: +1 keeps 2 drawn ticks
	_r58b_at.erase(part)  # R58B: a whole-part flash (the turret, the pod, a break)
	_apply_flash()


# R58B begin: Run 58 lane B (item 1c): a hull blow flashes ONLY round the blow's contact (r58b_local_flash.gdshader: radius R58B_FLASH_R, the outline
# kept), never the whole machine (the full-body white read as a cut-out: ITER_D weak 3, the baseline film's tick ~540). The turret and the pod are small
# parts: hit_flash() still fills the struck part; a part's break and the shed keep their whole-part flash.
const R58B_FLASH_R: float = 18.0
const R58B_FLASH_SHADER: String = "res://game/bosses/wasteland/r57/art/r58b_local_flash.gdshader"
static var _r58b_shader: Shader = null
var _r58b_at: Dictionary = {}  ## part -> the blow's world contact (a local flash); absent = a whole-part flash
var _r58b_mats: Dictionary = {}  ## sprite instance id -> its own local-flash material (each sprite has its own centre)


static func r58b_shader() -> Shader:
	if _r58b_shader == null and ResourceLoader.exists(R58B_FLASH_SHADER):
		_r58b_shader = load(R58B_FLASH_SHADER) as Shader
	return _r58b_shader


func hit_flash_at(part: StringName, world: Vector2) -> void:
	flash_left[part] = FLASH_F + 1
	_r58b_at[part] = world
	_apply_flash()


## The local flash's material for one sprite, its centre = the contact in that sprite's TEXTURE pixels (region and flip_h applied).
func _r58b_mat(ci: CanvasItem, world: Vector2) -> Material:
	var s: Sprite2D = ci as Sprite2D
	if s == null or s.texture == null or r58b_shader() == null:
		return HitReaction.material_for(false)
	var m: ShaderMaterial = _r58b_mats.get(s.get_instance_id()) as ShaderMaterial
	if m == null:
		m = ShaderMaterial.new()
		m.shader = r58b_shader()
		m.set_shader_parameter(&"flash_color", HitReaction.WHITE)
		m.set_shader_parameter(&"radius_px", R58B_FLASH_R)
		_r58b_mats[s.get_instance_id()] = m
	var lp: Vector2 = s.to_local(world)
	var lx: float = lp.x
	if s.flip_h:
		lx = s.region_rect.size.x - 1.0 - lx
	m.set_shader_parameter(&"center_px", s.region_rect.position + Vector2(floorf(lx), floorf(lp.y)))
	return m
# R58B end


func set_glow(id: StringName, kind: StringName) -> void:
	glow[id] = kind
	_show()


## 0 lit .. 1 dead. The dead machine stays DRAWN (the lead 02:41: "dark but drawn", never a flat black cut-out): at 1 its drawing keeps 60 % of its
## value (the burnt wreck is already dark), a cool cast.
func set_dim(k: float) -> void:
	dim = clampf(k, 0.0, 1.0)
	var v: float = 1.0 - 0.4 * dim
	modulate = Color(v, v, minf(1.0, v * 1.06), 1.0)


func drawn_pose() -> StringName:
	return pose_shown


## Local px of a muzzle, facing applied: &"turret" = the barrel's tip at the shown angle; &"pod" = the tube mouths at the shown tilt;
## &"vents" = the vents' middle (also &"vents_a" / &"vents_b", its two mouths); &"lamp" = the searchlight's glass; &"blade" = the blade's foot.
func muzzle(id: StringName) -> Vector2:
	var out: Vector2 = Vector2.ZERO
	if id == &"turret":
		var td: Dictionary = data.get("turret", {}) as Dictionary
		var n: int = maxi(1, int(td.get("angles", 32)))
		var a: float = TAU * float(aim_index) / float(n) + deg_to_rad(float(td.get("muzzle_deg", 0.0)))
		out = _anchor("ring") + Vector2(cos(a), sin(a)) * float(td.get("muzzle_r", 36.0))
	elif id == &"pod":
		var steps: Array = (data.get("pod", {}) as Dictionary).get("mouth_by_step", [[16, -32]]) as Array
		var d: Array = steps[clampi(pod_step, 0, steps.size() - 1)] as Array
		out = _anchor("pod_hinge") + Vector2(float(d[0]), float(d[1]))
	elif id == &"lamp":
		out = _anchor("lamp")
	elif id == &"blade":
		var bd: Dictionary = data.get("blade", {}) as Dictionary
		out = _anchor("blade_slot") + Vector2(0.0, float(int(bd.get("length", 66)) * blade_k))
	else:
		var m: Dictionary = data.get("muzzles", {}) as Dictionary
		if m.has(String(id)):
			var arr: Array = m[String(id)] as Array
			var rest: Vector2 = Vector2(float(arr[0]), float(arr[1]))
			out = rest + (_anchor("vents") - _rest_anchor("vents"))
	return Vector2(out.x * float(facing), out.y)


## The drawing index of `pose` at `t`: by the pose's holds (each <= 12 ticks); a loop pose wraps, a one-off stops on its last drawing; a pose with
## "loop_from" plays its head once, then loops its tail (brace: the wind-up, then the tremble); a "by_px" pose steps one drawing per by_px / n px.
func frame_at(pose: String, t: int) -> int:
	var pd: Dictionary = (data.get("poses", {}) as Dictionary).get(pose, {}) as Dictionary
	var holds: Array = pd.get("holds", [10]) as Array
	var n: int = holds.size()
	if n == 0:
		return 0
	var px: float = float(pd.get("by_px", 0))
	if px > 0.0:
		var k: int = int(floor(float(absi(t)) * float(n) / px))
		k = posmod(k, n)
		return k if (t >= 0 or bool(pd.get("no_reverse", false))) else posmod(n - k, n)
	var total: int = 0
	for h: Variant in holds:
		total += maxi(1, int(h))
	var loop_from: int = int(pd.get("loop_from", 0 if bool(pd.get("loop", false)) else -1))
	var tt: int = maxi(0, t)
	if tt >= total:
		if loop_from < 0:
			return n - 1
		var head: int = 0
		for i: int in loop_from:
			head += maxi(1, int(holds[i]))
		tt = head + ((tt - head) % maxi(1, total - head))
	var acc: int = 0
	for i: int in n:
		acc += maxi(1, int(holds[i]))
		if tt < acc:
			return i
	return n - 1


# ---------------------------------------------------------------- drawing

func _rest_anchor(nm: String) -> Vector2:
	var st: Dictionary = (data.get("poses", {}) as Dictionary).get("stand", {}) as Dictionary
	var arr: Array = st.get("anchors", []) as Array
	if arr.is_empty():
		return Vector2.ZERO
	var a: Array = (arr[0] as Dictionary).get(nm, [0, 0]) as Array
	return Vector2(float(a[0]), float(a[1]))


func _anchor(nm: String) -> Vector2:
	var a: Array = anchors.get(nm, [0, 0]) as Array
	return Vector2(float(a[0]), float(a[1]))


func _rot_row() -> int:
	var steps: Array = data.get("rot_steps", [0]) as Array
	var rot: float = float(anchors.get("rot", 0.0))
	var best: int = 0
	for i: int in steps.size():
		if absf(float(steps[i]) - rot) < absf(float(steps[best]) - rot):
			best = i
	return best


func _place(s: Sprite2D, local_tl: Vector2i, w: int) -> void:
	## s's top-left at local_tl when facing right; mirrored about the origin when facing left (flip_h only, whole pixels).
	s.flip_h = facing < 0
	s.position = Vector2(local_tl) if facing > 0 else Vector2(float(-local_tl.x - w), float(local_tl.y))


func _show_overlay(s: Sprite2D, key: String, row: int, col: int, on: bool) -> void:
	if s == null or s.texture == null or not data.has(key) or not on or col < 0:
		if s != null:
			s.visible = false
		return
	var od: Dictionary = data[key] as Dictionary
	var c: Array = od.get("cell", [64, 64]) as Array
	var pv: Array = od.get("pivot", [32, 32]) as Array
	var w: int = int(c[0])
	var h: int = int(c[1])
	s.visible = true
	s.region_rect = Rect2(float(col * w), float(row * h), float(w), float(h))
	var at: Vector2 = _anchor(String(od.get("anchor", "ring")))
	_place(s, Vector2i(roundi(at.x) - int(pv[0]), roundi(at.y) - int(pv[1])), w)


func _show() -> void:
	if body_front == null:
		return
	var pd: Dictionary = (data.get("poses", {}) as Dictionary).get(String(pose_shown), {}) as Dictionary
	var row: int = int(pd.get("row", 0))
	var an: Array = pd.get("anchors", []) as Array
	anchors = (an[frame_shown] as Dictionary) if frame_shown < an.size() else {}
	# the shed's first two drawings (brace, shudder) still wear the armour: it blows off at the blast (SHED_BLAST_T), never before it (the
	# 04:45 phase film: the hull went bare 20 ticks early and the pod floated over the bare hull)
	var bare: bool = broken.has(&"armour") and not (pose_shown == &"shed" and pose_t < SHED_BLAST_T)
	var fkey: String = "body_front_bare" if bare and _texture("body_front_bare") != null else "body_front"
	if not bare and wear > 0 and _texture("body_front_worn") != null:
		fkey = "body_front_worn"
	var bkey: String = "body_back_bare" if bare and _texture("body_back_bare") != null else "body_back"
	body_front.texture = _texture(fkey)
	body_back.texture = _texture(bkey)
	var packed: Dictionary = data.get("packed", {}) as Dictionary
	for pair: Array in [[body_front, fkey], [body_back, bkey]]:
		var s: Sprite2D = pair[0] as Sprite2D
		var key: String = String(pair[1])
		s.visible = s.texture != null
		if packed.has(key):  # tools/r57d/pack57.py: each drawing cropped to its opaque box in an atlas, [x, y, w, h, ox, oy]
			var rects: Dictionary = packed[key] as Dictionary
			var rk: String = "%d_%d" % [row, frame_shown]
			if not rects.has(rk):
				s.visible = false
				continue
			var r: Array = rects[rk] as Array
			s.region_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
			_place(s, Vector2i(int(r[4]) - origin.x, int(r[5]) - origin.y), int(r[2]))
		else:
			s.region_rect = Rect2(float(frame_shown * cell.x), float(row * cell.y), float(cell.x), float(cell.y))
			_place(s, -origin, cell.x)
	var rr: int = _rot_row()
	_show_overlay(plate, "plate", rr, (GLOW_COLS[&"plate"] as Array).find(glow.get(&"plate", &"off")), not bare and glow.get(&"plate", &"off") != &"off")
	_show_overlay(vents, "vents", rr, (GLOW_COLS[&"vents"] as Array).find(glow.get(&"vents", &"off")), not bare and glow.get(&"vents", &"off") != &"off")
	_show_overlay(eye, "eye", rr, 0, not bare and glow.get(&"eye", &"amber") == &"off")  # the entrance: the cab slit dark until it comes on
	_show_overlay(pod, "pod", rr, 4 if broken.has(&"pod") else pod_step, not bare and not _thrown())
	_show_overlay(turret_base, "turret_base", rr, 1, not bare and broken.has(&"turret"))
	_show_turret(bare)
	_show_blade(bare, rr)
	for s2: Sprite2D in shed_plates:
		s2.visible = false
	if pose_shown == &"shed":
		_show_shed()
	else:
		_shed_burst = false


## P3's line: from the blast (the shed's drawing 2, tick SHED_BLAST_T) the turret head and the pod fly up and back off the hull on arcs (rigid,
## the turret spinning through its baked angles, the pod tumbling through its tilts) and drop out of sight behind it; three debris bursts
## (fx_picks row 65) at the turret, the pod and the plate on the blast tick.
const SHED_BLAST_T: int = 20


## WORLD > R57 MOONSHOT: the arena throws the turret and the pod as wreck pieces on the armour's break (the shed's first tick), so from then
## on they are off the machine (no overlay on the roof, no flight of ours at the blast: one of each, never two).
func _thrown() -> bool:
	return broken.has(&"armour") and R57Scope.moonshot()


func _show_shed() -> void:
	var tt: int = pose_t - SHED_BLAST_T
	if tt < 0:
		return
	if not _shed_burst:
		_shed_burst = true
		burst(&"shed", Vector2(0.0, -96.0))  # the armour's blast round the hull
	var f: float = float(tt)
	var ring: Vector2 = _rest_anchor("ring") + Vector2(-1.2 * f, -3.2 * f + 0.11 * f * f)
	var hinge: Vector2 = _rest_anchor("pod_hinge") + Vector2(-1.8 * f, -2.6 * f + 0.10 * f * f)
	var td: Dictionary = data.get("turret", {}) as Dictionary
	if turret_head.texture != null and not td.is_empty() and ring.y < -8.0 and tt < 60 and not broken.has(&"turret") and not _thrown():  # a head broken before the shed is gone already
		var c: Array = td.get("cell", [96, 96]) as Array
		var pv: Array = td.get("pivot", [48, 48]) as Array
		turret_head.visible = true
		turret_head.region_rect = Rect2(float(posmod(tt / 2, 32) * int(c[0])), 0.0, float(c[0]), float(c[1]))
		_place(turret_head, Vector2i(roundi(ring.x) - int(pv[0]), roundi(ring.y) - int(pv[1])), int(c[0]))
	var sd: Dictionary = data.get("shed_plates", {}) as Dictionary
	if not sd.is_empty():
		var sc: Array = sd.get("cell", [48, 48]) as Array
		var spv: Array = sd.get("pivot", [24, 24]) as Array
		var starts: Array = sd.get("start", []) as Array
		var n_ang: int = maxi(1, int(sd.get("angles", 8)))
		for i: int in shed_plates.size():
			if i >= starts.size():
				break
			var st: Array = starts[i] as Array
			var vx: float = [-1.6, -0.6, 0.7, 1.7][i % 4]  # the plates fan out from the blast: the outer ones further
			var vy: float = [-3.0, -3.8, -3.6, -2.8][i % 4]
			var at: Vector2 = Vector2(float(st[0]) + vx * f, float(st[1]) + vy * f + 0.12 * f * f)
			var s3: Sprite2D = shed_plates[i]
			if s3.texture == null or at.y > -6.0 or tt >= 70:
				continue
			s3.visible = true
			s3.region_rect = Rect2(float(posmod(tt / 3 + i * 2, n_ang) * int(sc[0])), float(i * int(sc[1])), float(sc[0]), float(sc[1]))
			_place(s3, Vector2i(roundi(at.x) - int(spv[0]), roundi(at.y) - int(spv[1])), int(sc[0]))
	var pd: Dictionary = data.get("pod", {}) as Dictionary
	if pod.texture != null and not pd.is_empty() and hinge.y < -8.0 and tt < 60 and not broken.has(&"pod") and not _thrown():
		var pc: Array = pd.get("cell", [112, 112]) as Array
		var pp: Array = pd.get("pivot", [56, 56]) as Array
		var steps: int = maxi(1, (data.get("rot_steps", [0]) as Array).size())
		pod.visible = true
		pod.region_rect = Rect2(float(posmod(tt / 4, 4) * int(pc[0])), float(posmod(tt / 3, steps) * int(pc[1])), float(pc[0]), float(pc[1]))
		_place(pod, Vector2i(roundi(hinge.x) - int(pp[0]), roundi(hinge.y) - int(pp[1])), int(pc[0]))


func _show_turret(bare: bool) -> void:
	var td: Dictionary = data.get("turret", {}) as Dictionary
	var n: int = maxi(1, int(td.get("angles", 32)))
	var local: float = aim_angle if facing > 0 else PI - aim_angle
	aim_index = posmod(roundi(local / TAU * float(n)), n)
	var state: int = maxi(0, (GLOW_COLS[&"barrel"] as Array).find(glow.get(&"barrel", &"off")))
	if state == 0 and glow.get(&"eye", &"amber") == &"off" and (td.get("states", []) as Array).size() > 3:
		state = 3  # the entrance: the lamp dark (row 3) until the machine wakes
	# the turret sheet: rows = barrel states, cols = angles
	_show_overlay(turret_head, "turret", state, aim_index, not bare and not broken.has(&"turret") and not _thrown())


func _show_blade(bare: bool, rr: int) -> void:
	var bd: Dictionary = data.get("blade", {}) as Dictionary
	if blade.texture == null or bd.is_empty() or bare:
		blade.visible = false
		return
	var L: int = int(bd.get("length", 66))
	var shown: int = roundi(float(L) * blade_k)
	if shown <= 0:
		blade.visible = false
		return
	var c: Array = bd.get("cell", [48, 96]) as Array
	var pv: Array = bd.get("pivot", [24, 4]) as Array
	var w: int = int(c[0])
	var h: int = int(c[1])
	var col: int = maxi(0, (GLOW_COLS[&"plate"] as Array).find(glow.get(&"plate", &"off")))
	# the blade slides down out of its slot: only its LOWER `shown` rows show, their top at the slot
	blade.visible = true
	blade.region_rect = Rect2(float(col * w), float(rr * h + int(pv[1]) + L - shown), float(w), float(shown))
	var at: Vector2 = _anchor("blade_slot")
	_place(blade, Vector2i(roundi(at.x) - int(pv[0]), roundi(at.y)), w)


func _targets(part: StringName) -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	if part == &"turret":
		out.append(turret_head)
		out.append(turret_base)
	elif part == &"pod":
		out.append(pod)
	else:
		out.append(body_front)
		out.append(body_back)
		out.append(blade)
	return out


func _apply_flash() -> void:
	for part: StringName in [&"hull", &"turret", &"pod"]:
		var on: bool = int(flash_left.get(part, 0)) > 0
		for ci: CanvasItem in _targets(part):
			if ci != null:
				# R58B begin: a hull blow's flash is local to its contact (hit_flash_at)
				if on and _r58b_at.has(part):
					ci.material = _r58b_mat(ci, _r58b_at[part] as Vector2)
					continue
				# R58B end
				ci.material = HitReaction.material_for(false) if on else null


func _physics_process(_delta: float) -> void:
	if _warm_left > 0:
		_warm_left -= 1
		if _warm_left == 0 and _warm_node != null and is_instance_valid(_warm_node):
			_warm_node.queue_free()
			_warm_node = null
	var bd: Dictionary = data.get("blade", {}) as Dictionary
	var step: float = 1.0 / float(maxi(1, int(bd.get("slide_ticks", 8))))
	var was: float = blade_k
	blade_k = clampf(blade_k + (step if blade_target else -step), 0.0, 1.0)
	if blade_k != was:
		_show()
	if flash_left.is_empty():
		return
	for k: Variant in flash_left.keys():
		var left: int = int(flash_left[k]) - 1
		if left <= 0:
			flash_left.erase(k)
		else:
			flash_left[k] = left
	_apply_flash()
