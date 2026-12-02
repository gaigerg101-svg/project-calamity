extends GdUnitTestSuite
## Run 51 lane Q (docs/goal51/AUDIT.md 2; T agreed by id; F2 SNOW BOSS > R51 FIXES): the chain dive's hit box (a dive run tick by tick, any drawing). Its head-down drawing leads his middle by
## ~96 px; Run 50's box (48 x 44 on his middle) reached a standing hero only when the drawn head was ~60 px into the floor. ON: a second box sits inside the
## drawn head (along the dive's line, never under the floor), so the head that touches him hits him; OFF: Run 50 exactly (the head passes through him).

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null
var hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(&"r49_den", true)
	F2Tunables.set_value(&"r49_rig_anim", true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	RimefangClips.clear_cache()
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	R51QFixes.clear_cache()


func after_test() -> void:
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	if arena != null and is_instance_valid(arena):
		arena.free()
	arena = null
	if hero != null and is_instance_valid(hero):
		MoveKit.drop(hero)
	hero = null
	RimefangR46._den_active = false
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	R51QFixes.clear_cache()
	F2Tunables.end_test()


## A dive straight down onto a hero standing under him, from his middle 230 px over the floor, tick by tick as the game runs it (strike tick, then
## _place): returns [the first tick the drawing reaches 12 px into the hero (its lowest drawn row), the first tick he loses hp, head boxes made].
## Any dive drawing (Run 45's head-down leap, or lane R's angled flight that levels and reaches with its forelegs before the floor).
func _dive() -> Array:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	hero = MoveKit.arena(get_tree(), Vector2(300.0, FLOOR_Y))
	hero.global_position = Vector2(300.0, FLOOR_Y)
	boss.hero = hero
	var r: Dictionary = (RimefangR46.r46_data()["moves"] as Dictionary)["chain_dive"] as Dictionary
	boss.cur = {"id": &"chain_dive", "row": r, "dir": Vector2(0.0, 1.0), "start": 0, "sight": 0, "tell_f": 48}
	boss.on_wall = false
	boss._pos = Vector2(300.0, FLOOR_Y - 230.0)
	boss.clear_marked()
	var hp0: int = hero.hp
	var touch: int = -1
	var hit: int = -1
	var boxes: int = 0
	for t: int in range(1, 40):
		R51QFixes.last_dive_box = Rect2()
		var done: bool = boss.moves_k.strike_tick(boss.cur, t)
		boss._place()
		if R51QFixes.last_dive_box.has_area():
			boxes += 1
		var low: float = R51QFixes.drawn_bottom(boss.body)
		if touch < 0 and not is_nan(low) and low >= FLOOR_Y - 36.0:
			touch = t
		if hit < 0 and hero.hp < hp0:
			hit = t
		if (touch >= 0 and hit >= 0) or done:
			break
	return [touch, hit, boxes]


func test_on_the_drawn_body_that_reaches_him_hits_him() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var res: Array = _dive()
	assert_int(int(res[0])).override_failure_message("the dive never drew into him").is_greater(0)
	assert_int(int(res[1])).override_failure_message("the drawing reached him at tick %d and he was never hit" % int(res[0])).is_greater(0)
	assert_int(int(res[1])).override_failure_message("the drawing was %d ticks into him before the hit (touch t%d, hit t%d)" % [int(res[1]) - int(res[0]), int(res[0]), int(res[1])]).is_less_equal(int(res[0]))
	assert_float(R51QFixes.last_dive_box.end.y if R51QFixes.last_dive_box.has_area() else 0.0).override_failure_message("a head box under the floor").is_less_equal(FLOOR_Y)


func test_off_is_run_50_no_head_box() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	var res: Array = _dive()
	assert_int(int(res[2])).override_failure_message("OFF must stay Run 50 (only his middle's box)").is_equal(0)


func test_off_run_50_drawing_the_head_passes_through_him() -> void:
	# the fault itself on Run 50's head-down leap drawing (R51 TRANSITIONS OFF): the drawn head is in him ticks before his middle's box hits
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)
	var res: Array = _dive()
	assert_int(int(res[0])).is_greater(0)
	assert_bool(int(res[1]) < 0 or int(res[1]) > int(res[0])).override_failure_message("OFF: hit t%d, touch t%d" % [int(res[1]), int(res[0])]).is_true()


class StubDen:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(640, 900)
		add_child(cam)

	func is_den() -> bool:
		return true

	func set_phase(_n: int) -> void:
		pass

	func collapse(_id: String) -> void:
		pass

	func segment_rect(_n: int) -> Rect2:
		return Rect2(0, 0, 1280, 1080)

	func boss_spawn(_n: int) -> Vector2:
		return Vector2(1100, 1000)

	func anchors_for_phase(_n: int) -> Array:
		return []

	func perches(_n: int) -> Array:
		return [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
			{"pos": [1248, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]
