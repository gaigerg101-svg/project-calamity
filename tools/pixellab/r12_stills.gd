extends Node
## Run 12 lane B: 3x in-game stills of the new move drawings: the real hero and his real visual on a plain stage (floor, tall wall, plank), windowed so the viewport can be read back.
## The hero's own physics is paused; each scenario puts him where lane A's states would and steps the PixelLab visual, then saves 3x crops around him.
## Run: python tools/godot_slot.py --timeout 120 -- --path . --resolution 1920x1080 res://tools/pixellab/r12_stills.tscn -- --out=proofs/r12/b/stills [--only=name] [--f2=r12b_moves:false]
## F2 / Loadout never touch GG's saved files (persist off).

const HERO_SCENE: String = "res://game/actors/hero.tscn"
const FLOOR_Y: float = 448.0
const WALL_X: float = 900.0  ## the left face of the tall wall
const PLAT_Y: float = 200.0  ## the underside of the plank
const STONE: Color = Color("3a3c58")
const SKY: Color = Color("1b1c2a")

var _out: String = "proofs/r12/b/stills"
var _only: String = ""
var _f2: Dictionary = {}
var _hero: Hero = null
var _cam: Camera2D = null
var _scen: Array[Dictionary] = []
var _i: int = -1
var _t: int = 0
var _shots: Array[Image] = []
var _labels: Array[String] = []


func _ready() -> void:
	process_physics_priority = -10  # before the visual (100)
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		elif a.begins_with("--f2="):
			var kv: PackedStringArray = a.trim_prefix("--f2=").split(":")
			_f2[StringName(kv[0])] = kv[1] == "true"
	Hero.default_preset = "crisp"
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	for k: Variant in _f2.keys():
		F2Tunables.set_value(k as StringName, _f2[k])
	var world: Node2D = Node2D.new()
	world.name = "World"
	get_tree().root.add_child.call_deferred(world)
	await get_tree().process_frame
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	world.add_child(fx)
	var bg: ColorRect = ColorRect.new()
	bg.color = SKY
	bg.position = Vector2(-1000, -600)
	bg.size = Vector2(4000, 2000)
	world.add_child(bg)
	_box(world, Rect2(-1000, FLOOR_Y, 4000, 96))
	_box(world, Rect2(WALL_X, -600, 96, 1048))
	_box(world, Rect2(300, PLAT_Y - 8.0, 400, 8))
	_hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	_hero.position = Vector2(100, FLOOR_Y)
	world.add_child(_hero)
	_cam = Camera2D.new()
	world.add_child(_cam)
	_cam.make_current()
	Loadout.test_mode = true
	_scen = [
		{"name": "wall_slide", "state": &"wall_slide", "pos": Vector2(WALL_X - 6.0, 360.0), "push": true, "ticks": [8, 12, 20, 28]},
		{"name": "wall_cling", "state": &"wall_cling", "pos": Vector2(WALL_X - 6.0, 360.0), "push": true, "ticks": [8, 24]},
		{"name": "wall_jump", "state": &"wall_jump", "pos": Vector2(WALL_X - 6.0, 360.0), "push": true, "ticks": [1, 3, 5, 7, 9, 11]},
		{"name": "hang_wall", "state": &"grapple_hang_wall", "pos": Vector2(WALL_X - 6.0, 330.0), "push": true, "grapple": Vector2(WALL_X, 286.0), "ticks": [8, 30]},
		{"name": "hang_ledge", "state": &"grapple_hang_ledge", "pos": Vector2(500.0, PLAT_Y + 50.0), "grapple": Vector2(500.0, PLAT_Y), "ticks": [8, 24]},
		{"name": "fall_idle", "state": &"fall_idle", "pos": Vector2(500.0, 330.0), "ticks": [2, 5, 8, 11, 14, 17, 20, 23]},
		{"name": "fall_dive", "state": &"fall_dive", "pos": Vector2(500.0, 330.0), "ticks": [1, 3, 6, 10, 13]},
		{"name": "fall_flare", "state": &"fall_flare", "pos": Vector2(500.0, 330.0), "ticks": [1, 3, 6, 11]},
		{"name": "fall_drift", "state": &"fall_drift", "pos": Vector2(500.0, 330.0), "ticks": [1, 3, 7]},
		{"name": "fall_tumble", "state": &"fall_tumble", "pos": Vector2(500.0, 330.0), "ticks": [2, 5, 8, 11, 14, 17, 20, 23]},
		{"name": "fall_reel", "state": &"fall_reel", "pos": Vector2(500.0, 330.0), "ticks": [1, 3, 6]},
		{"name": "clash", "state": &"clash", "pos": Vector2(500.0, 330.0), "ticks": [1, 3, 8, 20]},
		{"name": "reach_out", "state": &"reach_out", "pos": Vector2(500.0, 330.0), "ticks": [2, 6, 12, 40, 70]},
		{"name": "final_blow", "state": &"final_blow", "pos": Vector2(500.0, 330.0), "ticks": [2, 12, 28, 30, 50]},
		{"name": "push_flail", "state": &"push_flail", "pos": Vector2(500.0, 330.0), "ticks": [2, 5, 12, 20, 25, 32, 40, 48]},
		{"name": "hard_land", "state": &"hard_land", "pos": Vector2(500.0, 330.0), "ticks": [4, 50, 66, 74]},
		{"name": "float", "state": &"float", "pos": Vector2(500.0, 330.0), "ticks": [8, 20, 36]},
		{"name": "sprint", "state": &"sprint", "run": 300.0, "ticks": [20, 22, 24, 26, 28, 30, 32, 34]},
		{"name": "bow_fwd", "state": &"", "run": 240.0, "draw": [&"bow_draw", 2], "ticks": [10, 13, 16, 19, 22, 25, 28, 31]},
		{"name": "bow_back", "state": &"", "run": -240.0, "draw": [&"bow_draw", 2], "ticks": [10, 13, 16, 19, 22, 25, 28, 31]},
		{"name": "mag_fwd", "state": &"", "run": 240.0, "draw": [&"magic_cast_r", 3], "ticks": [10, 13, 16, 19, 22, 25, 28, 31]},
		{"name": "mag_back", "state": &"", "run": -240.0, "draw": [&"magic_cast_r", 3], "ticks": [10, 13, 16, 19, 22, 25, 28, 31]},
		{"name": "bow_parry", "state": &"", "run": 0.0, "parry": true, "ticks": [10, 16, 22, 28, 34, 40, 46]},
		{"name": "dash_slash", "state": &"", "run": 300.0, "slash": true, "ticks": [10, 16, 22, 28, 34, 40]},
		{"name": "real_sprint", "state": &"", "real": true, "pos": Vector2(-900.0, FLOOR_Y - 2.0), "ticks": [40, 60, 90, 94, 98, 102, 106, 110, 114, 118, 122, 126]},
	]
	if _only != "":
		_scen = _scen.filter(func(s: Dictionary) -> bool: return _only.split(",").has(String(s["name"])))
	_hero.set_physics_process(false)
	_next()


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
	var v: ColorRect = ColorRect.new()
	v.color = STONE
	v.position = rect.position
	v.size = rect.size
	parent.add_child(v)


func _next() -> void:
	_i += 1
	_t = 0
	if _i >= _scen.size():
		_save()
		get_tree().quit()
		return
	var s: Dictionary = _scen[_i]
	var run: float = float(s.get("run", 0.0))
	_hero.global_position = s.get("pos", Vector2(200.0 if run >= 0.0 else 700.0, FLOOR_Y - 2.0)) as Vector2
	_hero.velocity = Vector2.ZERO
	_hero.state = &"idle"
	_hero.grapple.phase = &"none"
	_hero.facing = 1
	Events.hero_move_state.emit(s["state"] as StringName)


func _physics_process(_delta: float) -> void:
	if _i < 0 or _i >= _scen.size():
		return
	var s: Dictionary = _scen[_i]
	_t += 1
	if s.has("real"):  # the hero's own physics and the real input: what the player gets
		if _t == 1:
			_hero.set_physics_process(true)
			Input.action_press(&"move_right")
	elif s.has("run"):
		_step_ground(s)
	else:
		_step_air(s)
	_cam.global_position = _hero.global_position + Vector2(0.0, -30.0)
	var due: bool = (s["ticks"] as Array).has(_t)
	var last: bool = _t >= int((s["ticks"] as Array).max())
	if due:
		var tag: String = String(s["name"]) + " t%02d" % _t
		await RenderingServer.frame_post_draw
		_grab(tag)
	if last:
		_next()


func _step_ground(s: Dictionary) -> void:
	var run: float = float(s.get("run", 0.0))
	_hero.velocity = Vector2(run, 300.0)
	_hero.move_and_slide()
	_hero.velocity.x = run
	_hero.facing = 1
	if "move_state" in _hero:
		_hero.set(&"move_state", s["state"])
	if _t < 7 or not (s.has("draw") or s.has("parry") or s.has("slash")):
		_hero.state = &"run"  # on the floor first: the version of a move is latched when it starts
		_hero.visual.update_locomotion()
	elif s.has("draw"):
		_hero.state = &"attack"
		_hero.visual.call(&"show_drawing", (s["draw"] as Array)[0], (s["draw"] as Array)[1])
	elif s.has("parry"):
		_hero.state = &"attack"
		_hero.visual.call(&"show_drawing", &"bow_parry", mini((_t - 7) / 6, 6))
	else:
		_hero.state = &"attack"
		_hero.visual.call(&"show_drawing", &"dash_slash", mini((_t - 7) / 6, 5))


func _step_air(s: Dictionary) -> void:
	_hero.global_position = s["pos"] as Vector2
	if s.has("push"):
		_hero.velocity = Vector2(60.0, 0.0)  # into the wall on his right
		_hero.move_and_slide()
		_hero.global_position = s["pos"] as Vector2
	else:
		_hero.velocity = Vector2(0.0, 30.0)
	if "move_state" in _hero:  # lane A's sub-state and facing (the hero's own physics is paused here)
		_hero.set(&"move_state", s["state"])
		_hero.facing = 1 if s["state"] == &"grapple_hang_wall" or not s.has("push") else -1
	if s.has("grapple"):
		_hero.state = &"grapple"
		_hero.grapple.phase = &"hold"
		_hero.grapple.swinging = false
		_hero.grapple.anchor = s["grapple"] as Vector2
	_hero.visual.update_locomotion()


func _grab(label: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var spr: AnimatedSprite2D = _hero.get_node("Sprite") as AnimatedSprite2D
	print("%s anim=%s frame=%d offset=%s flip=%s x=%s vx=%s move_state=%s legs=%s" % [label, spr.animation, spr.frame, spr.offset, spr.flip_h, _hero.global_position.x, _hero.velocity.x, _hero.get(&"move_state"), (_hero.visual as HeroPLVisual).legs.animation])
	var k: int = maxi(1, img.get_width() / 640)
	var sp: Vector2 = _hero.get_global_transform_with_canvas().origin
	var r: Rect2i = Rect2i(int(sp.x * float(k)) - 72 * k, int(sp.y * float(k)) - 72 * k, 144 * k, 84 * k)
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	var crop: Image = img.get_region(r)
	# the project renders 2D in HDR: the viewport texture is linear, so a raw save comes out nearly black
	var out: Image = Image.create(crop.get_width(), crop.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in crop.get_height():
		for x: int in crop.get_width():
			var c: Color = crop.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	crop = out
	crop.resize(crop.get_width() * 3 / k, crop.get_height() * 3 / k, Image.INTERPOLATE_NEAREST)
	_shots.append(crop)
	_labels.append(label)


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out))
	for j: int in _shots.size():
		_shots[j].save_png("res://%s/%02d_%s.png" % [_out, j, _labels[j].replace(" ", "_")])
	print("r12_stills: %d stills -> %s" % [_shots.size(), _out])
