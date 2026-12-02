extends GdUnitTestSuite
## Run 51 lane Q (docs/goal51/AUDIT.md 17; F2 SNOW BOSS > R51 FIXES): the wall swipe whose wall stands on ANOTHER footing (a gap between him and it).
## Run 50: run_to clamped the wall's spot to his own footing's end and said "arrived", so the tell's cling_on put him on the wall 496 px away in ONE tick
## (the audit's capture wall_swipe_w k 52 -> 53). ON: he bounds onto the wall's footing, runs to the spot, then clings: no tick moves him more than a
## bound's cap; or the move gives up (PLAN) - never a teleport. OFF: Run 50 exactly.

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
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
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


## The wall swipe forced with him on the east footing (x 600-1248) and the hero by the west wall (its footing x 32-400): returns
## [the biggest one-tick move of his _pos, the tick it happened, whether he ever clung to the wall, the states seen].
func _swipe(n: int, start_x: float = 470.0, seam: bool = false) -> Array:
	arena = GapDen.new()
	(arena as GapDen).seam = seam
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	hero = MoveKit.arena(get_tree(), Vector2(120.0, FLOOR_Y))
	boss.hero = hero
	boss.settle_on(Vector2(start_x, FLOOR_Y))
	boss._brain_start()
	boss.begin_move(&"wall_swipe")
	boss.fsm.change_state(&"position")
	var worst: float = 0.0
	var at: int = -1
	var clung: bool = false
	var bounded: bool = false
	var seen: Array[String] = []
	var prev: Vector2 = boss._pos
	for t: int in n:
		hero.global_position = Vector2(120.0, FLOOR_Y)
		boss.tick += 1
		boss._tick()
		var bs: String = String(boss.brain_state())
		if seen.is_empty() or seen[seen.size() - 1] != bs:
			seen.append(bs)
		var d: float = absf(boss._pos.x - prev.x)
		if d > worst:
			worst = d
			at = t
		prev = boss._pos
		clung = clung or boss.on_wall
		bounded = bounded or (boss.mv.has("lp_from") and String(boss.brain_state()) == "position")
		if bs == "plan" and t > 2:
			break
	return [worst, at, clung, seen, boss.log_ev.has("wall_swipe_void"), bounded]


func test_on_the_swipe_never_teleports_to_a_wall_on_another_footing() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var r: Array = _swipe(400)
	# (<= the lead's POP_BAR: Run 50's own spring from the spot onto the face is 40 px in one tick, a drawn cut lane R owns)
	assert_float(float(r[0])).override_failure_message("he moved %.0f px in one tick (t%d), states %s" % [float(r[0]), int(r[1]), str(r[3])]).is_less_equal(48.0)
	# and the swipe still plays: he bounds over the gap, runs to the spot and clings (the give-up is only for a POSITION that runs out short of the face)
	assert_bool(bool(r[2])).override_failure_message("he never reached the wall: states %s" % str(r[3])).is_true()


func test_on_the_dens_floor_he_runs_to_the_wall_and_clings() -> void:
	# the den's own floor is two pieces touching at x 640 (one footing for him); Run 50's stale spot made the run "arrive" far from the wall
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var r: Array = _swipe(400, 300.0, true)
	assert_float(float(r[0])).override_failure_message("he moved %.0f px in one tick (t%d), states %s" % [float(r[0]), int(r[1]), str(r[3])]).is_less_equal(48.0)
	assert_bool(bool(r[5])).override_failure_message("he bounded over a seam he can run across").is_false()
	assert_bool(bool(r[2])).override_failure_message("he never reached the wall: states %s" % str(r[3])).is_true()


func test_on_a_wall_too_far_to_run_in_position_gives_the_swipe_up_at_once() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var r: Array = _swipe(400, 1100.0, true)
	assert_bool(bool(r[2])).override_failure_message("he clung to a wall he could not run to").is_false()
	assert_bool(bool(r[4])).override_failure_message("the swipe did not give up: states %s" % str(r[3])).is_true()
	assert_bool(bool(r[5])).override_failure_message("he bounded over a seam").is_false()


func test_on_a_wall_too_far_for_position_gives_the_swipe_up() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var r: Array = _swipe(400, 1100.0)
	assert_float(float(r[0])).override_failure_message("he moved %.0f px in one tick (t%d), states %s" % [float(r[0]), int(r[1]), str(r[3])]).is_less_equal(16.0)
	assert_bool(bool(r[2])).override_failure_message("he clung to a wall ~1000 px away").is_false()
	assert_bool(bool(r[4])).override_failure_message("the swipe did not give up: states %s" % str(r[3])).is_true()


func test_off_is_run_50_the_cling_teleport() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	var r: Array = _swipe(400, 640.0)
	assert_bool(bool(r[2])).override_failure_message("OFF: he never reached the wall (states %s)" % str(r[3])).is_true()
	assert_float(float(r[0])).override_failure_message("OFF must stay Run 50 (the cling teleport), got %.0f" % float(r[0])).is_greater(200.0)


class GapDen:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null
	var seam: bool = false  ## true: the den's floor (two pieces touching at x 640, one height); false: a 80 px gap between them

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(300, 900)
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
		if seam:
			return [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 640}, {"pos": [944, 1000], "kind": "floor", "x0": 640, "x1": 1248, "breaks": "crown"},
				{"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000}, {"pos": [1248, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]
		return [{"pos": [200, 1000], "kind": "floor", "x0": 32, "x1": 360}, {"pos": [900, 1000], "kind": "floor", "x0": 440, "x1": 1248},
			{"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000}, {"pos": [1248, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]
