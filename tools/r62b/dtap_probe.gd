extends Node
## Run 62 B (the lead's item 2, 17:5x): THE DOUBLE-TAP HOP PROBE. R35 DASH (ON since Run 35) dashes on ANY two fresh presses of one direction within
## data/config.json r35m double_tap_ticks (16) when a dash charge is ready, a press that turns him counting too (double_tap_turn_counts true). The walk
## bots met it as an 840 px/s dash under a ledge (tools/r62b/op_probe.gd); this asks whether a PERSON's small correction meets it.
## A person-paced hop, seeded, the same plan for every run:
##   --mode=air     the small hop: at a ledge, a straight jump (held 10 ticks), from its 4th tick a tap of RIGHT for L1 (2-5) ticks, let go, and a second
##                  tap G (6-14) ticks after the first press for L2 (3-8) ticks: the correction onto a 32 px block 16-40 px across
##   --mode=ground  standing 24-56 px before a ledge with a drop: a tap of RIGHT for L1 ticks, let go, and a second tap G ticks after the first (a shuffle)
## --dtap=shipped (today: 16 ticks) | off (2 ticks: no gap of 6-14 pairs; the dash button unchanged)  --gg=<abs folder>: his saved settings (a COPY):
## f2_tunables.cfg and loadout.cfg read from that folder (accessories, dash mode, every saved F2 value; never written back).
## Counts per hop: dashed (the hero's state turned &"dash"), the R35 pair, the result (air: on / over / short; ground: stayed / off the ledge).
## Prints "R62B DTAP <i> {...}" per hop and "R62B DTAPS {...}".

const FLOOR_Y: float = 448.0
const BLOCK_W: float = 32.0

var mode: String = "air"
var dtap: String = "shipped"
var gg: String = ""
var n: int = 20
var seed0: int = 1
var cap: String = ""  ## --cap=<abs dir>: a windowed run saves every tick of each hop as <dir>/<hop>_<tick>.png (sRGB, 1x) for a strip
var dash_key: String = ""  ## --dash_key=on|off: FEEL > R62 DASH KEY ONLY pinned (empty: the row's default / his saved value)
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var pads_dropped: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--dtap="):
			dtap = a.substr(7)
		elif a.begins_with("--gg="):
			gg = a.substr(5)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a.begins_with("--cap="):
			cap = a.substr(6)
		elif a.begins_with("--dash_key="):
			dash_key = a.substr(11)
	F2Tunables.persist = false
	Loadout.persist = false
	if gg != "":
		F2Tunables.disk_in_headless = true
		F2Tunables.save_path = gg.path_join("f2_tunables.cfg")
		F2Tunables._loaded = false  # an autoload may have read the (empty) tool folder already: read HIS file now (values from the file win; never written: persist false)
		F2Tunables._load()
		Loadout.save_path = gg.path_join("loadout.cfg")
		Loadout.load_saved()
	else:
		Loadout.save_path = ""
	for act: StringName in InputMap.get_actions():  # a real gamepad's stick drift releases scripted keys (Run 59 lesson 3)
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
				pads_dropped += 1
	HeroHud.enabled = false
	Engine.max_fps = 0
	await get_tree().process_frame
	R61Scope.register_f2()
	R35Move.register_f2()
	R62Scope.register_f2()
	if dash_key != "":
		F2Tunables.set_value(R62Scope.ROW_DASH_KEY, dash_key == "on")
	if dtap == "off":
		CombatConfig.section("r35m")["double_tap_ticks"] = 2
	rng.seed = seed0
	var plan: Array[Dictionary] = []
	for i: int in n:
		plan.append({"gap": float(rng.randi_range(2, 5) * 8), "start": -float(rng.randi_range(3, 7) * 8), "l1": rng.randi_range(2, 5), "g": rng.randi_range(6, 14), "l2": rng.randi_range(3, 8)})
	if gg != "":
		print("R62B DTAP GG file=%s version=%d r35m_dash=%s r61_feel=%s r61b_air_accel_mult=%s dash_mode=%s test_mode=%s" % [F2Tunables.save_path, F2Tunables.loaded_version,
			str(F2Tunables.get_b(R35Move.DASH_ROW, true)), str(F2Tunables.get_b(R61Scope.ROW_FEEL, true)), str(F2Tunables.get_f(R61BFeel.AIR_ROW, 0.85)), String(Loadout.dash_mode()), str(Loadout.test_mode)])
	print("R62B DTAP START dash_key_only=%s mode=%s dtap=%s(%d ticks) gg=%s r35_dash=%s turn_counts=%s air_mult=%.2f feel=%s accessories=%s n=%d seed=%d pads_dropped=%d" % [str(R62Scope.dash_key()), mode, dtap,
		R35Move.double_tap_ticks(), gg != "", str(R35Move.dash_on()), str(R35Move.turn_counts()), R61BFeel.air_accel_mult(), str(R61Scope.feel()), str(Loadout.accessories()), n, seed0, pads_dropped])
	var dashed: int = 0
	var counts: Dictionary = {}
	for i: int in n:
		var r: Dictionary = {}
		if mode == "air":
			r = await _air_hop(plan[i])
		else:
			r = await _ground_tap(plan[i])
		r["i"] = i + 1
		print("R62B DTAP %d %s" % [i + 1, JSON.stringify(r)])
		if bool(r["dashed"]):
			dashed += 1
		counts[String(r["result"])] = int(counts.get(String(r["result"]), 0)) + 1
	print("R62B DTAPS %s" % JSON.stringify({"dash_key_only": R62Scope.dash_key(), "mode": mode, "dtap": dtap, "dtap_ticks": R35Move.double_tap_ticks(), "gg": gg != "", "n": n, "dashed": dashed, "results": counts, "seed": seed0}))
	get_tree().quit(0)


func _hero(at_x: float, block_gap: float) -> Hero:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(at_x, FLOOR_Y), "crisp", false)
	var world: Node = hero.get_parent()
	for c: Node in world.get_children():
		if c is StaticBody2D:
			c.free()
	MoveKit.box(world, Rect2(-600.0, FLOOR_Y, 600.0, 64.0))  # the ledge ends at x 0
	if block_gap > 0.0:
		MoveKit.box(world, Rect2(block_gap, FLOOR_Y, BLOCK_W, 16.0))
	MoveKit.box(world, Rect2(-600.0, FLOOR_Y + 200.0, 2000.0, 64.0))  # a catch floor 200 px below
	hero.facing = 1
	if cap != "":
		var cam: Camera2D = Camera2D.new()
		cam.position = Vector2(40.0, FLOOR_Y - 60.0)
		world.add_child(cam)
		cam.make_current()
		var bg: Polygon2D = Polygon2D.new()  # the ledge and the block drawn as plain shapes (the bodies have no drawing)
		bg.z_index = -1
		bg.color = Color(0.32, 0.30, 0.36)
		bg.polygon = PackedVector2Array([Vector2(-600, FLOOR_Y), Vector2(0, FLOOR_Y), Vector2(0, FLOOR_Y + 64), Vector2(-600, FLOOR_Y + 64)])
		world.add_child(bg)
		if block_gap > 0.0:
			var bl: Polygon2D = Polygon2D.new()
			bl.z_index = -1
			bl.color = Color(0.32, 0.30, 0.36)
			bl.polygon = PackedVector2Array([Vector2(block_gap, FLOOR_Y), Vector2(block_gap + BLOCK_W, FLOOR_Y), Vector2(block_gap + BLOCK_W, FLOOR_Y + 16), Vector2(block_gap, FLOOR_Y + 16)])
			world.add_child(bl)
	return hero


func _snap(hop: int, t: int) -> void:
	if cap == "":
		return
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (the walk's stills do the same)
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(cap)
	img.save_png(cap.path_join("%02d_%03d.png" % [hop, t]))


## The small hop with a two-tap correction.
var _hop_i: int = 0


func _air_hop(p: Dictionary) -> Dictionary:
	_hop_i += 1
	var gap: float = float(p["gap"])
	var hero: Hero = _hero(-10.0, gap)
	for _k: int in 70:  # a dash charge is back after 1.0 s
		await get_tree().physics_frame
	var pairs0: int = hero.r35.pairs
	var l1: int = int(p["l1"])
	var g: int = int(p["g"])
	var l2: int = int(p["l2"])
	Input.action_press(&"jump")
	var t: int = 0
	var left_ground: bool = false
	var dashed: bool = false
	var result: String = "short"
	var land_x: float = hero.global_position.x
	while t < 220:
		await get_tree().physics_frame
		t += 1
		if t == 10:
			Input.action_release(&"jump")
		if t == 4:
			Input.action_press(&"move_right")
		if t == 4 + l1:
			Input.action_release(&"move_right")
		if t == 4 + g:
			Input.action_press(&"move_right")
		if t == 4 + g + l2:
			Input.action_release(&"move_right")
		if hero.state == &"dash":
			dashed = true
		_snap(_hop_i, t)
		if not hero.is_on_floor():
			left_ground = true
		if left_ground and hero.is_on_floor():
			land_x = hero.global_position.x
			if absf(hero.global_position.y - FLOOR_Y) < 4.0 and land_x >= gap - 6.0 and land_x <= gap + BLOCK_W + 6.0:
				result = "on"
			elif absf(hero.global_position.y - FLOOR_Y) < 4.0 and land_x < 0.0:
				result = "back"  # on the ledge he jumped from
			elif land_x > gap + BLOCK_W * 0.5:
				result = "over"
			else:
				result = "short"
			break
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	var r: Dictionary = {"gap": gap, "l1": l1, "g": g, "l2": l2, "dashed": dashed, "pair": hero.r35.pairs - pairs0, "result": result, "land_x": snappedf(land_x, 0.1)}
	MoveKit.drop(hero)
	await get_tree().process_frame
	return r


## Two taps of RIGHT on the ground before a ledge (a shuffle toward the edge).
func _ground_tap(p: Dictionary) -> Dictionary:
	var hero: Hero = _hero(float(p["start"]), 0.0)
	for _k: int in 70:
		await get_tree().physics_frame
	var pairs0: int = hero.r35.pairs
	var l1: int = int(p["l1"])
	var g: int = int(p["g"])
	var l2: int = int(p["l2"])
	var t: int = 0
	var dashed: bool = false
	while t < 90:
		await get_tree().physics_frame
		t += 1
		if t == 1:
			Input.action_press(&"move_right")
		if t == 1 + l1:
			Input.action_release(&"move_right")
		if t == 1 + g:
			Input.action_press(&"move_right")
		if t == 1 + g + l2:
			Input.action_release(&"move_right")
		if hero.state == &"dash":
			dashed = true
	Input.action_release(&"move_right")
	var fell: bool = hero.global_position.y > FLOOR_Y + 20.0
	var r: Dictionary = {"start": float(p["start"]), "l1": l1, "g": g, "l2": l2, "dashed": dashed, "pair": hero.r35.pairs - pairs0, "result": "off_ledge" if fell else "stayed", "end_x": snappedf(hero.global_position.x, 0.1)}
	MoveKit.drop(hero)
	await get_tree().process_frame
	return r
