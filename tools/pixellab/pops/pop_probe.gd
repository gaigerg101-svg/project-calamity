extends Node
## Run 10 lane A (item 1, "choppy"): records what the body shows on EVERY physics tick through the movement transitions, headless.
## Scenarios = tapes on a small arena (flat floor, a high shelf for the hard landing, a step for the mantle). Per tick it writes the hero's state and
## speed, the clip / drawing on each body layer, and the composite body's centroid, head point and box in hero-local px, facing right
## (normalised, so a turn is not a jump). tools/pixellab/pops/pops.py reads the rows and lists every pop.
## Run: python tools/godot_slot.py --timeout 300 -- --headless --path . res://tools/pixellab/pops/pop_probe.tscn -- --out=proofs/r10/a/pops/before [--only=name]
## (a scene, not a -s script: the autoloads must exist before hero.gd compiles)

const FLOOR_Y: float = 448.0
const HERO_SCENE: String = "res://game/actors/hero.tscn"

var _scen: Array[Dictionary] = []
var _i: int = -1
var _hero: Hero = null
var _rows: Array[Dictionary] = []
var _wait: int = 0
var _out: String = "proofs/r10/a/pops/run"
var _only: String = ""
var _cache: Dictionary = {}  ## "<layer>|<anim>|<frame>" -> {pts: PackedVector2Array, w, h}
var _bridge: Node = null
var _started: bool = false
var _f: int = 0
var _f2: Dictionary = {}
var _preset: String = "crisp"


func _ready() -> void:
	process_physics_priority = 1000  # after the hero (0) and the visual (100): this tick's drawing is final
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		elif a.begins_with("--preset="):
			_preset = a.trim_prefix("--preset=")
		elif a.begins_with("--f2="):  # --f2=r10a_ease:false (a before / after switch)
			var kv: PackedStringArray = a.trim_prefix("--f2=").split(":")
			_f2[StringName(kv[0])] = kv[1] == "true"
	_scen = _scenarios()
	if _only != "":
		_scen = _scen.filter(func(s: Dictionary) -> bool: return String(s["name"]) in _only.split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out))
	print("pop_probe: %d scenarios -> %s" % [_scen.size(), _out])


func _scenarios() -> Array[Dictionary]:
	var s: Array[Dictionary] = []
	# 1 standstill -> run start -> run -> let go (skid) -> stand
	s.append({"name": "start_stop", "length": 150, "holds": {"move_right": [[20, 90]]}})
	# 2 a short walk: let go during the run start
	s.append({"name": "tap_walk", "length": 90, "holds": {"move_right": [[20, 30]]}})
	# 3 turnaround at full run, then let go
	s.append({"name": "turn", "length": 170, "holds": {"move_right": [[10, 70]], "move_left": [[70, 130]]}})
	# 4 standing full jump, land standing
	s.append({"name": "jump_stand", "length": 110, "holds": {"jump": [[20, 45]]}})
	# 5 running jump, land into the run, let go
	s.append({"name": "jump_run", "length": 160, "holds": {"move_right": [[10, 130]], "jump": [[50, 70]]}})
	# 6 short hop while running
	s.append({"name": "hop_run", "length": 120, "holds": {"move_right": [[10, 110]], "jump": [[50, 53]]}})
	# 7 run off the high shelf: long fall, hard landing, stand
	s.append({"name": "hard_land", "length": 170, "arena": "shelf", "spawn": [100.0, FLOOR_Y - 320.0], "holds": {"move_right": [[10, 40]]}})
	# 8 run off the high shelf and keep running through the landing
	s.append({"name": "hard_land_run", "length": 170, "arena": "shelf", "spawn": [100.0, FLOOR_Y - 320.0], "holds": {"move_right": [[10, 160]]}})
	# 9 ground dash from a run, then from a stand
	s.append({"name": "dash", "length": 170, "holds": {"move_right": [[10, 80]], "dash": [[40, 42], [120, 122]]}})
	# 10 air dash from a running jump
	s.append({"name": "air_dash", "length": 140, "holds": {"move_right": [[10, 120]], "jump": [[30, 45]], "dash": [[45, 47]]}})
	# 11 double jump (the hero is given the air jump)
	s.append({"name": "double_jump", "length": 150, "dj": true, "holds": {"move_right": [[10, 120]], "jump": [[30, 45], [60, 75]]}})
	# 12 sword hit while running, back into the run; a standing hit back into idle
	s.append({"name": "attack_run_stand", "length": 190, "holds": {"move_right": [[10, 90]], "attack_a": [[40, 42], [130, 132]]}})
	# 13 fast fall from a jump (down held)
	s.append({"name": "fast_fall", "length": 120, "holds": {"jump": [[20, 40]], "move_down": [[45, 100]]}})
	# 14 jump at the step and mantle onto it
	s.append({"name": "mantle", "length": 160, "arena": "step", "holds": {"move_right": [[10, 120]], "jump": [[38, 60]]}})
	# 15 walk off a low step (a small drop) into the run
	s.append({"name": "step_down", "length": 120, "arena": "low", "spawn": [100.0, FLOOR_Y - 24.0], "holds": {"move_right": [[10, 100]]}})
	# 16 land from a jump and start running on the landing tick
	# 17-18 Run 10 A item 5: the weapon's special (right click) while running at full speed (foot slide of its running version)
	s.append({"name": "special_run_ferrum", "length": 120, "weapon": "ferrum", "holds": {"move_right": [[10, 110]], "attack_b": [[40, 42]]}})
	s.append({"name": "special_run_arcanum", "length": 130, "weapon": "arcanum", "holds": {"move_right": [[10, 120]], "attack_b": [[40, 42]]}})
	for sp: Array in [["spin_slash", "ferrum", 4], ["reaper", "ferrum", 4], ["charged_cleave", "ferrum", 30], ["rune_pillar", "arcanum", 4], ["starfall", "arcanum", 4], ["void_orb", "arcanum", 4]]:
		s.append({"name": "special_%s" % sp[0], "length": 140, "weapon": sp[1], "rmb": sp[0], "holds": {"move_right": [[10, 130]], "attack_b": [[40, 40 + int(sp[2])]]}})
		s.append({"name": "special_%s_air" % sp[0], "length": 120, "weapon": sp[1], "rmb": sp[0], "holds": {"move_right": [[10, 110]], "jump": [[30, 50]], "attack_b": [[44, 44 + int(sp[2])]]}})
	s.append({"name": "land_then_run", "length": 140, "holds": {"jump": [[20, 45]], "move_right": [[66, 120]]}})
	return s


func _physics_process(_d: float) -> void:
	if _step():
		get_tree().quit()


func _step() -> bool:
	sample()
	_f += 1
	if _f < 3:
		return false
	if _bridge == null:
		_bridge = get_tree().root.get_node_or_null(^"Bridge")
	if _i >= _scen.size():
		return true
	if _hero == null:
		_i += 1
		if _i >= _scen.size():
			print("pop_probe: done")
			return true
		_build(_scen[_i])
		_wait = 4
		_started = false
		_rows.clear()
		return false
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_bridge.call(&"play", {"name": String(_scen[_i]["name"]), "preset": _preset, "length": int(_scen[_i]["length"]), "holds": _scen[_i]["holds"]})
			_started = true
		return false
	if _started and _rows.is_empty() and int(_bridge.get(&"frame")) < 3:
		print("pop_probe: tick playing=%s frame=%s" % [str(_bridge.get(&"playing")), str(_bridge.get(&"frame"))])
	if _started and not bool(_bridge.get(&"playing")):
		_save(_scen[_i])
		_drop()
	return false


func _box(parent: Node, rect: Rect2) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = rect.size
	cs.shape = rs
	cs.position = rect.get_center()
	body.add_child(cs)
	parent.add_child(body)


func _build(sc: Dictionary) -> void:
	Hero.default_preset = _preset
	Hero.body_new()  # registers the row
	F2Tunables.set_value(&"hero_body_new", true)  # headless defaults to the rig: the PixelLab body is what GG plays
	for k: Variant in _f2.keys():
		F2Tunables.set_value(k as StringName, _f2[k])
	var root: Window = get_tree().root
	var old: Node = root.get_node_or_null(^"World")
	if old != null:
		root.remove_child(old)
		old.queue_free()
	var world: Node2D = Node2D.new()
	world.name = "World"
	root.add_child(world)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	world.add_child(fx)
	var kind: String = String(sc.get("arena", "flat"))
	_box(world, Rect2(-2000, FLOOR_Y, 6000, 64))
	if kind == "shelf":
		_box(world, Rect2(-2000, FLOOR_Y - 320.0, 2200, 32))  # ends at x 200: a 320 px drop
	elif kind == "low":
		_box(world, Rect2(-2000, FLOOR_Y - 24.0, 2200, 24))  # ends at x 200: a 24 px step down
	elif kind == "step":
		_box(world, Rect2(330, FLOOR_Y - 56.0, 2000, 56))  # a 56 px step to mantle
	var ps: PackedScene = load(HERO_SCENE) as PackedScene
	var node: Node = ps.instantiate() if ps != null else null
	var h: Hero = node as Hero
	if h == null:
		push_error("pop_probe: hero scene %s -> %s (%s)" % [HERO_SCENE, str(ps), str(node)])
		_i = _scen.size()
		return
	var sp: Array = sc.get("spawn", [100.0, FLOOR_Y]) as Array
	h.position = Vector2(float(sp[0]), float(sp[1]))
	world.add_child(h)
	Loadout.test_mode = true
	Loadout.set_value("rmb_alt:ferrum", "")
	Loadout.set_value("rmb_alt:arcanum", "")
	if sc.has("rmb"):
		Loadout.set_value("rmb_alt:%s" % String(sc["weapon"]), String(sc["rmb"]))
	if sc.has("weapon") and h.combat != null:
		h.combat.set(&"weapon", StringName(String(sc["weapon"])))
	if bool(sc.get("dj", false)):
		h.set(&"has_double_jump", true)
		h.air_jumps_left = h.air_jump_max()
	_hero = h


func _drop() -> void:
	var w: Node = get_tree().root.get_node_or_null(^"World")
	if w != null:
		get_tree().root.remove_child(w)
		w.queue_free()
	_hero = null
	if _bridge != null:
		_bridge.call(&"stop")


func _save(sc: Dictionary) -> void:
	var path: String = ProjectSettings.globalize_path("res://%s/%s.json" % [_out, String(sc["name"])])
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": sc["name"], "holds": sc["holds"], "rows": _rows}))
	f.close()
	print("pop_probe: %s %d rows" % [String(sc["name"]), _rows.size()])


func sample() -> void:
	if _hero == null or not is_instance_valid(_hero) or not _started or not bool(_bridge.get(&"playing")):
		return
	var vis: HeroPLVisual = _hero.visual as HeroPLVisual
	if vis == null:
		if _rows.is_empty():
			print("pop_probe: visual is ", _hero.visual, " ", (_hero.visual.get_script() as Script).resource_path)
		return
	var face: float = float(_hero.facing)
	var pts: Dictionary = {}
	var layers: Array = []
	var draw: Array = []
	for ci: CanvasItem in vis.body_sprites():
		var s: AnimatedSprite2D = ci as AnimatedSprite2D
		if s == null or not s.visible or s.sprite_frames == null:
			continue
		var info: Dictionary = _pixels(s)
		var w: float = float(info["w"])
		var hh: float = float(info["h"])
		var ox: float = -s.offset.x if s.flip_h else s.offset.x
		var px0: float = (-s.position.x if s.flip_h else s.position.x) + ox - w * 0.5
		var py0: float = s.position.y + s.offset.y - hh * 0.5
		px0 = floorf(px0 + 0.5)
		py0 = floorf(py0 + 0.5)
		for p: Vector2 in (info["pts"] as PackedVector2Array):
			pts[Vector2i(int(px0 + p.x), int(py0 + p.y))] = true
		layers.append("%s:%s:%d%s" % [s.name, String(s.animation), s.frame, "F" if s.flip_h else ""])
		draw.append([String(s.name), String(s.animation), s.frame, px0, py0])  # top-left of the drawing, hero-local, facing right (for the filmstrip)
	var n: int = pts.size()
	var cx: float = 0.0
	var cy: float = 0.0
	var top: int = 9999
	var bot: int = -9999
	var lft: int = 9999
	var rgt: int = -9999
	for k: Vector2i in pts:
		cx += float(k.x)
		cy += float(k.y)
		top = mini(top, k.y)
		bot = maxi(bot, k.y)
		lft = mini(lft, k.x)
		rgt = maxi(rgt, k.x)
	if n > 0:
		cx /= float(n)
		cy /= float(n)
	var bx: float = 0.0
	var bn: int = 0
	for k: Vector2i in pts:
		if k.y >= bot - 1:
			bx += float(k.x)
			bn += 1
	if bn > 0:
		bx /= float(bn)
	var hx: float = 0.0
	var hn: int = 0
	for k: Vector2i in pts:
		if k.y < top + 8:
			hx += float(k.x)
			hn += 1
	if hn > 0:
		hx /= float(hn)
	var ds: Dictionary = vis.debug_state()
	_rows.append({
		"f": int(_bridge.get(&"frame")), "st": String(_hero.state), "fl": _hero.is_on_floor(), "x": snappedf(_hero.global_position.x, 0.01), "y": snappedf(_hero.global_position.y, 0.01),
		"vx": snappedf(_hero.velocity.x, 0.1), "vy": snappedf(_hero.velocity.y, 0.1), "face": int(face),
		"anim": String(ds.get("anim", "")), "fr": int(ds.get("frame", -1)), "legs": String(ds.get("legs", "")), "lfr": int(ds.get("legs_frame", -1)), "fdx": float(ds.get("foot_dx", 0.0)),
		"layers": layers, "draw": draw, "n": n, "cx": snappedf(cx, 0.01), "cy": snappedf(cy, 0.01), "hx": snappedf(hx, 0.01), "bx": snappedf(bx, 0.01), "top": top, "bot": bot, "l": lft, "r": rgt,
	})


func _pixels(s: AnimatedSprite2D) -> Dictionary:
	var key: String = "%s|%s|%d|%d" % [s.name, String(s.animation), s.frame, s.sprite_frames.get_instance_id()]
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
	var out: Dictionary = {"pts": PackedVector2Array(), "w": 0, "h": 0}
	if tex != null:
		var img: Image = tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var arr: PackedVector2Array = PackedVector2Array()
			for y: int in img.get_height():
				for x: int in img.get_width():
					if img.get_pixel(x, y).a > 0.5:
						arr.append(Vector2(x, y))
			out = {"pts": arr, "w": img.get_width(), "h": img.get_height()}
	_cache[key] = out
	return out
