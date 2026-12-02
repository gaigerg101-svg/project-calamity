extends GdUnitTestSuite
## Run 51 lane Q (docs/goal51/AUDIT.md 4; F2 SNOW BOSS > R51 FIXES): a phase break or the plea starts on ANY hit at its threshold (RimefangR46._on_hit),
## also while he is in the air (mid-pounce, mid-bound). The per-tick audit saw a break started in the air roar ~70 ticks floating, then drop 86 px in
## one tick, and a plea snap his feet to the floor while the last flight drawing stayed up 55 px for the plea's freeze. ON: a break in the air bounds
## him down first and roars only on the ground; a plea in the air draws him standing on the spot at once. OFF: Run 50 exactly.

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null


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
	RimefangR46._den_active = false
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	R51QFixes.clear_cache()
	F2Tunables.end_test()


func _den() -> RimefangR46:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	return boss


## Mid-air as the audit caught him: the middle of a bound 60 px over the floor, the bound's own scratch in mv.
func _in_the_air(b: RimefangR46) -> void:
	b.settle_on(Vector2(700.0, FLOOR_Y))
	b._pos = Vector2(737.0, 940.0)
	b.mv["lp_from"] = Vector2(1100.0, 956.0)
	b.mv["lp_t"] = 20
	b.draw_flight(Vector2(-1.0, 0.1), false)
	b._place()


## Runs the den's break for `n` ticks; returns [roar ticks in the air, the biggest per-tick jump of the drawing's lowest row, ticks to the roar on the ground].
## (the drawing, not _pos: _pos is his middle in a bound and his feet on the ground, so it jumps BODY_CY at every landing while the drawing does not)
func _break(b: RimefangR46, n: int) -> Array:
	b.begin_break()
	var air_roar: int = 0
	var worst: float = 0.0
	var ground_roar: int = -1
	var roar_x: float = NAN
	var prev: float = R51QFixes.drawn_bottom(b.body)
	var at: String = ""
	var pc: String = "%s:%d" % [b._cur_clip, b._cur_frame]
	for t: int in range(1, n + 1):
		b._den_break_tick(t)
		b._place()
		var grounded: bool = absf(b._pos.y - b.stand_y()) < 1.0
		var roaring: bool = b.pose.begins_with("howl")
		if roaring and not grounded:
			air_roar += 1
		if roaring and grounded and ground_roar < 0:
			ground_roar = t
			roar_x = b._pos.x
		var low: float = R51QFixes.drawn_bottom(b.body)
		var cc: String = "%s:%d" % [b._cur_clip, b._cur_frame]
		# from t2: t1 is the cut from whatever he drew in the air into the bound's first flight drawing (a drawing cut: lane R's bridges)
		if t >= 2 and not is_nan(low) and not is_nan(prev) and absf(low - prev) > worst:
			worst = absf(low - prev)
			at = "t%d %s->%s y %.0f->%.0f pos %s" % [t, pc, cc, prev, low, str(b._pos)]
		prev = low
		pc = cc
	return [air_roar, worst, ground_roar, at, roar_x]


func test_on_a_break_in_the_air_lands_first_and_roars_on_the_ground() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var b: RimefangR46 = _den()
	_in_the_air(b)
	var r: Array = _break(b, 480)
	assert_int(int(r[0])).override_failure_message("he roared %d ticks in the air" % int(r[0])).is_equal(0)
	assert_int(int(r[2])).override_failure_message("he never roared on the ground").is_greater(0)
	# he roars on the footing under where he was hit (in the hero's view), not at the far wing's edge (the first fix sent him off-screen to roar)
	assert_float(absf(float(r[4]) - 737.0)).override_failure_message("he roared at x %.0f, %.0f px from where the break began" % [float(r[4]), absf(float(r[4]) - 737.0)]).is_less(120.0)
	assert_float(float(r[1])).override_failure_message("his drawing's lowest row jumped %.0f px in one tick (%s)" % [float(r[1]), String(r[3])]).is_less_equal(48.0)  # the lead's POP_BAR (a clip's own leg reach moves the lowest row ~30 px)


func test_off_is_run_50_the_break_roars_in_the_air() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	var b: RimefangR46 = _den()
	_in_the_air(b)
	var r: Array = _break(b, 480)
	assert_int(int(r[0])).override_failure_message("OFF must stay Run 50 (the roar in the air)").is_greater(30)


func test_on_a_plea_in_the_air_draws_him_on_the_floor_at_once() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)  # (R, agreed with Q: ON, a plea in the air is drawn falling: tests/r51_r_plea_drop_test.gd)
	var b: RimefangR46 = _den()
	_in_the_air(b)
	b._end_brain()
	var low: float = R51QFixes.drawn_bottom(b.body)
	assert_float(b._pos.y).is_equal(FLOOR_Y)
	assert_float(low).override_failure_message("the plea's first drawing floats: lowest row %.0f over the floor %.0f" % [low, FLOOR_Y]).is_between(FLOOR_Y - 2.0, FLOOR_Y)


func test_off_is_run_50_the_plea_floats() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	var b: RimefangR46 = _den()
	_in_the_air(b)
	b._end_brain()
	b._place()
	var low: float = R51QFixes.drawn_bottom(b.body)
	# Run 50: the last flight drawing (centred on his middle) stays on the snapped feet: its lowest row is far off the floor line (the capture: 63 px
	# over it; here, drawn from this mid-air middle, 54 px under it)
	assert_float(absf(low - FLOOR_Y)).override_failure_message("OFF must stay Run 50 (the stale flight drawing off the floor), got %.0f" % low).is_greater(20.0)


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
