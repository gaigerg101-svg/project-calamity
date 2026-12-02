extends GdUnitTestSuite
## Run 51 lane Q (docs/goal51/AUDIT.md P2-7 c; T agreed by id; F2 SNOW BOSS > R51 FIXES): a hit in PLAN draws Run 50's flinch, and Run 50's next move cut it
## on any drawing (flinch d7 -> flight d0, 45 px). ON: PLAN begins no move until the flinch reached its recoil peak (R51QFixes.FLINCH_PEAK_F ticks after it
## began), once per PLAN visit from its FIRST flinch: a second hit in the same PLAN never stretches the wait. OFF: Run 50 exactly (the move starts at once).

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null
var hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(&"r49_den", false)
	F2Tunables.set_value(&"r49_rig_anim", true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)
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


## A new PLAN with no wait, a hit (the flinch) on its first tick and, when `second_at` >= 0, another hit that many ticks later.
## Returns the tick (from the first hit) on which PLAN began a move, -1 = none in 60 ticks.
func _plan_after_a_hit(second_at: int, next_move: StringName = &"claw_string") -> int:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	hero = MoveKit.arena(get_tree(), Vector2(700.0, FLOOR_Y))
	boss.hero = hero
	boss.settle_on(Vector2(1000.0, FLOOR_Y))
	boss._brain_start()
	boss.plan_wait_next = 0
	boss.force_next = next_move
	boss.fsm.change_state(&"plan")
	assert_bool(boss.look.a_clip("flinch").is_empty()).override_failure_message("no flinch clip (R50 FRAMES)").is_false()
	boss.r50_flinch_mark()
	var t0: int = boss.r50_flinch_t
	assert_int(t0).override_failure_message("the hit did not mark a flinch").is_equal(boss.tick)
	for i: int in 60:
		if i == second_at:
			boss.r50_flinch_mark()
		boss.tick += 1
		hero.global_position = Vector2(700.0, FLOOR_Y)
		boss._tick()
		if not boss.fsm.is_in(&"plan"):
			return boss.tick - t0
	return -1


func test_on_the_flinch_reaches_its_peak_before_the_next_move() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var at: int = _plan_after_a_hit(-1)
	assert_int(at).override_failure_message("no move began").is_greater(0)
	assert_int(at).override_failure_message("the next move began %d tick(s) after the hit" % at).is_greater_equal(R51QFixes.FLINCH_PEAK_F)
	assert_int(at).override_failure_message("PLAN waited %d ticks after the hit" % at).is_less_equal(R51QFixes.FLINCH_PEAK_F + 2)


func test_on_a_second_hit_never_stretches_the_wait() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var at: int = _plan_after_a_hit(5)
	assert_int(at).override_failure_message("a second hit stretched the wait to %d ticks" % at).is_less_equal(R51QFixes.FLINCH_PEAK_F + 2)


func test_on_no_wait_before_the_anti_hug_back_leap() -> void:
	# the back leap is still Run 45's upright leap strip: from the flinch's recoil drawing that is a 125 px cut (the lead, 02:17), so it cuts the flinch at once
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var at: int = _plan_after_a_hit(-1, &"back_leap")
	assert_int(at).override_failure_message("PLAN waited %d ticks before the back leap" % at).is_between(1, 3)


func test_off_is_run_50_the_move_cuts_the_flinch() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	var at: int = _plan_after_a_hit(-1)
	assert_int(at).override_failure_message("OFF must stay Run 50: got %d" % at).is_between(1, 3)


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
