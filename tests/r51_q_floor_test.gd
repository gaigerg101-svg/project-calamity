extends GdUnitTestSuite
## Run 51 lane Q (docs/goal51/AUDIT.md 2, 3; F2 SNOW BOSS > R51 FIXES): the per-tick audit saw the dive's drawing (Run 45's head-down leap_red,
## centred on his middle) 96 px under the den's floor and the back leap's 51 px. The floor guard (R51QFixes.floor_guard, run in RimefangR46._place
## after every tick's drawing) lifts the drawing so its lowest opaque row is never under the footing he stands on (in the air: the den floor).
## ON: never under; OFF: Run 50 exactly (the drawing sinks). Standing drawings are never moved.

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(&"r49_den", false)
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


## Draw one flight tick in the air with its middle at `mid` going `dir` (no k: the path the dive, the hop and the wall launch take), then place him.
func _flight_bottom(b: RimefangR46, mid: Vector2, dir: Vector2, red: bool) -> float:
	b.mv.clear()
	b.on_wall = false
	b._pos = mid
	b.draw_flight(dir, red)
	b._place()
	return R51QFixes.drawn_bottom(b.body)


func test_on_a_dive_and_a_hop_never_draw_under_the_floor() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var b: RimefangR46 = _den()
	assert_float(b.floor_y).is_equal(FLOOR_Y)
	# the audit's ticks: the dive's middle 31-69 px over the floor going down (chain_dive k 173-186), the hop's middle 44-52 px over it (back_leap k 55-70)
	for c: Array in [[Vector2(300.0, 969.0), Vector2(0.56, 0.83), true], [Vector2(300.0, 931.0), Vector2(0.56, 0.83), true], [Vector2(640.0, 948.0), Vector2(0.0, -1.0), false],
			[Vector2(640.0, 956.0), Vector2(0.0, 1.0), false]]:
		var low: float = _flight_bottom(b, c[0] as Vector2, c[1] as Vector2, bool(c[2]))
		assert_bool(is_nan(low)).override_failure_message("nothing drawn at %s" % str(c[0])).is_false()
		assert_float(low).override_failure_message("at %s going %s: the drawing's lowest row at %.0f, under the floor %.0f" % [str(c[0]), str(c[1]), low, FLOOR_Y]).is_less_equal(FLOOR_Y)


func test_off_is_run_50_the_dive_sinks() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)  # Run 50's dive drawing (lane R's angled flight levels before the floor and never sinks)
	var b: RimefangR46 = _den()
	var low: float = _flight_bottom(b, Vector2(300.0, 969.0), Vector2(0.56, 0.83), true)
	assert_float(low).override_failure_message("OFF must stay Run 50 (the dive's drawing under the floor), got %.0f" % low).is_greater(FLOOR_Y + 40.0)
	assert_int(R51QFixes.lifted_ticks).is_equal(0)


func test_on_standing_drawings_are_never_moved() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var b: RimefangR46 = _den()
	b.settle_on(Vector2(640.0, FLOOR_Y))
	for clip: String in ["idle", "walk", "gallop", "rake1", "slam", "pounce"]:
		for k: float in [0.0, 0.3, 0.7, 1.0]:
			b.draw_seg(clip, &"strike", k, "", "stalk")
			var y0: float = b.body.position.y
			b._place()
			assert_float(b.body.position.y).override_failure_message("%s at %.1f was moved %.0f px" % [clip, k, y0 - b.body.position.y]).is_equal(y0)
	assert_int(R51QFixes.lifted_ticks).is_equal(0)


func test_on_a_wall_the_guard_leaves_him_alone() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var b: RimefangR46 = _den()
	b.on_wall = true
	b.wall_side = 1
	b._pos = Vector2(1248.0, 990.0)
	b.draw_cling(false)
	var y0: float = b.body.position.y
	b._place()
	assert_float(b.body.position.y).is_equal(y0)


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
