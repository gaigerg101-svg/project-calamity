extends Node
## Run 13 lane B: 3x stills of the real hero under real physics and real input on a plain stage (floor, tall wall, plank). Unlike r12_stills, nothing is posed: each scenario presses actions on chosen ticks.
## Run: python tools/godot_slot.py --timeout 120 -- --path . --resolution 1920x1080 res://tools/pixellab/r13_stills.tscn -- --out=proofs/r13/b/x [--only=a,b]
## F2 / Loadout never touch GG's saved files (persist off). A scenario's "trace" prints x, vx, state and the clip every tick.

const HERO_SCENE: String = "res://game/actors/hero.tscn"
const FLOOR_Y: float = 448.0
const WALL_X: float = 900.0
const STONE: Color = Color("3a3c58")
const SKY: Color = Color("1b1c2a")
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"attack_b", &"grapple", &"skill"]

var _out: String = "proofs/r13/b/stills"
var _only: PackedStringArray = []
var _hero: Hero = null
var _cam: Camera2D = null
var _scen: Array[Dictionary] = []
var _i: int = -1
var _t: int = 0
var _shots: Array[Image] = []
var _labels: Array[String] = []


func _ready() -> void:
	process_physics_priority = -10
	F2Tunables.persist = false  # before anything else: a windowed run must never write GG's user:// files
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	Hero.default_preset = "crisp"
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	Loadout.test_mode = true
	var world: Node2D = Node2D.new()
	world.name = "World"
	get_tree().root.add_child.call_deferred(world)
	await get_tree().process_frame
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	world.add_child(fx)
	var bg: ColorRect = ColorRect.new()
	bg.color = SKY
	bg.position = Vector2(-3000, -900)
	bg.size = Vector2(8000, 2400)
	bg.z_index = -100  # behind effects drawn at z -1 (the skill vortex sits behind the hero)
	world.add_child(bg)
	_box(world, Rect2(-3000, FLOOR_Y, 3900, 96))
	_box(world, Rect2(WALL_X, -900, 96, 1348))
	_hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	_hero.position = Vector2(100, FLOOR_Y - 2.0)
	world.add_child(_hero)
	_hero.relics.set_on(&"line", true)
	_cam = Camera2D.new()
	world.add_child(_cam)
	_cam.make_current()
	var evens: Array[int] = []
	for k: int in range(34, 66, 2):
		evens.append(k)
	_scen = [
		{"name": "hang_wall", "pos": Vector2(WALL_X - 70.0, 340.0), "aim": Vector2(WALL_X + 2.0, 290.0), "acts": [[2, &"grapple", true], [5, &"grapple", false]], "ticks": [16, 24, 32, 44, 60, 80, 100, 120]},
		{"name": "bow_back", "pos": Vector2(500.0, FLOOR_Y - 2.0), "weapon": &"sagitta", "aim_rel": Vector2(400.0, -30.0), "acts": [[2, &"move_left", true], [22, &"attack_a", true]], "ticks": evens, "trace": true},
		{"name": "mag_back", "pos": Vector2(500.0, FLOOR_Y - 2.0), "weapon": &"arcanum", "aim_rel": Vector2(400.0, -30.0), "acts": [[2, &"move_left", true], [22, &"attack_a", true]], "ticks": evens, "trace": true},
		{"name": "bow_upfwd", "pos": Vector2(0.0, FLOOR_Y - 2.0), "weapon": &"sagitta", "aim_rel": Vector2(300.0, -260.0), "acts": [[2, &"move_right", true], [22, &"attack_a", true]], "ticks": [30, 32, 34, 36, 38, 40, 42, 44], "trace": true},
		{"name": "bow_downfwd", "pos": Vector2(0.0, FLOOR_Y - 2.0), "weapon": &"sagitta", "aim_rel": Vector2(300.0, 200.0), "acts": [[2, &"move_right", true], [22, &"attack_a", true]], "ticks": [30, 32, 34, 36, 38, 40, 42, 44], "trace": true},
		{"name": "skill_ground", "pos": Vector2(200.0, FLOOR_Y - 2.0), "weapon": &"arcanum", "aim_rel": Vector2(300.0, -10.0), "acts": [[16, &"skill", true], [18, &"skill", false]], "ticks": [30, 42, 54, 66], "crop_dx": 60},
		{"name": "skill_air", "pos": Vector2(200.0, FLOOR_Y - 2.0), "weapon": &"arcanum", "aim_rel": Vector2(300.0, -10.0), "acts": [[12, &"jump", true], [22, &"jump", false], [22, &"skill", true], [24, &"skill", false]], "ticks": [36, 48, 60, 72], "crop_dx": 60},
		{"name": "sword_base", "pos": Vector2(200.0, FLOOR_Y - 2.0), "weapon": &"ferrum", "aim_rel": Vector2(300.0, -10.0), "acts": [[16, &"attack_a", true], [18, &"attack_a", false]], "ticks": [21, 22, 23, 24, 26], "crop_dx": 30},
		{"name": "sword_rapier", "pos": Vector2(200.0, FLOOR_Y - 2.0), "weapon": &"ferrum", "gear": [&"whisper_rapier"], "aim_rel": Vector2(300.0, -10.0), "acts": [[16, &"attack_a", true], [18, &"attack_a", false]], "ticks": [21, 22, 23, 24, 26], "crop_dx": 30},
		{"name": "turn", "pos": Vector2(0.0, FLOOR_Y - 2.0), "acts": [[2, &"move_right", true], [40, &"move_right", false], [40, &"move_left", true]], "ticks": [39, 40, 41, 42, 43, 44, 46, 48, 50, 54], "trace": true},
		{"name": "dash_slash", "pos": Vector2(0.0, FLOOR_Y - 2.0), "weapon": &"ferrum", "skill": &"sword_dash_slash", "aim_rel": Vector2(400.0, -10.0), "acts": [[2, &"move_right", true], [30, &"attack_b", true], [32, &"attack_b", false]], "ticks": [24, 26, 28, 30, 32, 34, 36, 38, 40, 42, 44, 46, 48, 50, 52, 54], "trace": true},
		{"name": "wings", "pos": Vector2(300.0, FLOOR_Y - 2.0), "gear": [&"seraph_wings"], "acts": [[20, &"jump", true]], "ticks": [12, 30, 40, 50, 60, 70, 80, 90, 100, 110, 130, 150]},
		{"name": "wings_fall", "pos": Vector2(300.0, FLOOR_Y - 2.0), "gear": [&"seraph_wings"], "acts": [[20, &"jump", true], [30, &"jump", false]], "ticks": [34, 40, 46, 52, 58, 64]},
	]
	if not _only.is_empty():
		_scen = _scen.filter(func(s: Dictionary) -> bool: return _only.has(String(s["name"])))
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
	v.z_index = -90
	parent.add_child(v)


func _next() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	_i += 1
	_t = 0
	if _i >= _scen.size():
		_save()
		get_tree().quit()
		return
	var s: Dictionary = _scen[_i]
	print("SCENARIO %s boots at start: '%s'" % [s["name"], Inventory.equipped_in(&"boots")])
	Inventory.unequip(&"boots")  # a stage run is about the drawings: no greaves speed or dye unless the scenario asks
	for g: Variant in s.get("gear", []) as Array:
		Inventory.buy(g as StringName)
		Inventory.equip(g as StringName)
	_hero.global_position = s["pos"] as Vector2
	_hero.velocity = Vector2.ZERO
	_hero.grapple.phase = &"none"
	_hero.set_state(&"idle")
	_hero.facing = 1
	if s.has("weapon"):
		_hero.combat.select_weapon(s["weapon"] as StringName)
		_hero.combat.set_slot(&"a", s["weapon"] as StringName)  # the skill key reads slot a (tests/r12c_skill_test.gd)
	if s.has("skill"):
		SkillNodes.equip(s["skill"] as StringName)


func _physics_process(_delta: float) -> void:
	if _i < 0 or _i >= _scen.size():
		return
	var s: Dictionary = _scen[_i]
	_t += 1
	for a: Variant in s.get("acts", []) as Array:
		var row: Array = a as Array
		if int(row[0]) == _t:
			if bool(row[2]):
				Input.action_press(row[1] as StringName)
			else:
				Input.action_release(row[1] as StringName)
	if s.has("aim"):
		_hero.input.mouse_override = s["aim"] as Vector2
	elif s.has("aim_rel"):
		_hero.input.mouse_override = _hero.global_position + (s["aim_rel"] as Vector2)
	else:
		_hero.input.mouse_override = null
	_cam.global_position = _hero.global_position + Vector2(0.0, -30.0)
	if s.has("trace"):
		var spr: AnimatedSprite2D = _hero.get_node("Sprite") as AnimatedSprite2D
		print("TRACE %s t%03d x=%.1f vx=%.1f state=%s anim=%s fr=%d face=%d" % [s["name"], _t, _hero.global_position.x, _hero.velocity.x, _hero.state, spr.animation, spr.frame, _hero.facing])
	var due: bool = (s["ticks"] as Array).has(_t)
	var last: bool = _t >= int((s["ticks"] as Array).max())
	if due:
		var tag: String = String(s["name"]) + " t%03d" % _t
		await RenderingServer.frame_post_draw
		_grab(tag)
	if last:
		_next()


func _grab(label: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var spr: AnimatedSprite2D = _hero.get_node("Sprite") as AnimatedSprite2D
	print("%s anim=%s frame=%d x=%s y=%s vx=%s state=%s move_state=%s phase=%s" % [label, spr.animation, spr.frame, _hero.global_position.x, _hero.global_position.y, _hero.velocity.x, _hero.state, _hero.get(&"move_state"), _hero.grapple.phase])
	for n: Node in get_tree().get_nodes_in_group(&"skill_entities"):
		print("  skill entity %s at %s" % [n.name, (n as Node2D).global_position])
		for ch: Node in n.get_children():
			print("    child %s %s vis=%s %s" % [ch.name, ch.get_class(), (ch as CanvasItem).visible if ch is CanvasItem else "-", (ch as AnimatedSprite2D).animation if ch is AnimatedSprite2D else ""])
	var k: int = maxi(1, img.get_width() / 640)
	var sp: Vector2 = _hero.get_global_transform_with_canvas().origin + Vector2(float(_scen[_i].get("crop_dx", 0)), 0.0)
	var r: Rect2i = Rect2i(int(sp.x * float(k)) - 72 * k, int(sp.y * float(k)) - 84 * k, 144 * k, 100 * k)
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	var crop: Image = img.get_region(r)
	var out: Image = Image.create(crop.get_width(), crop.get_height(), false, Image.FORMAT_RGBA8)  # the project renders 2D in HDR: the viewport texture is linear
	for y: int in crop.get_height():
		for x: int in crop.get_width():
			var c: Color = crop.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	out.resize(out.get_width() * 3 / k, out.get_height() * 3 / k, Image.INTERPOLATE_NEAREST)
	_shots.append(out)
	_labels.append(label)


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out))
	for j: int in _shots.size():
		_shots[j].save_png("res://%s/%03d_%s.png" % [_out, j, _labels[j].replace(" ", "_")])
	print("r13_stills: %d stills -> %s" % [_shots.size(), _out])
