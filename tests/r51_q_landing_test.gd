extends GdUnitTestSuite
## Run 51 lane Q (docs/goal51/AUDIT.md 8, lane T's P2 log t1124-1125; F2 SNOW BOSS > R51 FIXES): PLAN's come_into_view bounded him again on the tick
## after a bound landed while he was still far from the hero (flight d12 -> flight d0 flipped: a 46 px pop with no landing drawing between).
## ON: a bound that lands while he is still far shows the pounce's landing crouch for R51QFixes.LAND_HOLD_F ticks, then the next bound starts.
## OFF: Run 50 exactly (the next bound starts at once).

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


## He has just landed at the den's east end; the hero is far west (beyond the view + plan_near_px): come_into_view is asked tick by tick.
## Returns the tick of the call on which a new bound began (mv has lp_from), -1 = none in `n` calls; and the drawings shown before it.
func _after_landing(n: int) -> Array:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	hero = MoveKit.arena(get_tree(), Vector2(60.0, FLOOR_Y))
	boss.hero = hero
	hero.global_position = Vector2(60.0, FLOOR_Y)
	# the bound's last tick: it lands at x 1240 (the east wall's foot) while the hero is ~1180 px away
	boss.mv["lp_from"] = Vector2(900.0, 950.0)
	boss.mv["lp_to"] = Vector2(1240.0, FLOOR_Y)
	boss.mv["lp_t"] = 999
	boss.mv["lp_f"] = 22
	boss._pos = Vector2(1236.0, 956.0)
	var started: int = -1
	var shown: Array[String] = []
	for t: int in n:
		boss.tick += 1
		hero.global_position = Vector2(60.0, FLOOR_Y)
		var landed_before: bool = not boss.mv.has("lp_from")
		boss.come_into_view()
		if landed_before and boss.mv.has("lp_from") and started < 0:
			started = t
			shown.append("bound facing %d" % boss.facing_f)
			break
		shown.append("%s:%d" % [boss._cur_clip, boss._cur_frame])
	return [started, shown]


func test_on_a_far_landing_shows_its_crouch_before_the_next_bound() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	var r: Array = _after_landing(40)
	var started: int = int(r[0])
	assert_int(started).override_failure_message("no new bound in 40 ticks").is_greater(0)
	assert_int(started).override_failure_message("the next bound began %d tick(s) after the landing (drawings %s)" % [started, str(r[1])]).is_greater_equal(R51QFixes.LAND_HOLD_F)
	# between the landing and the next bound: the landing squash / the turn to the hero (he landed facing away from him) / the pounce's coil, never a flight
	var shown: Array = r[1] as Array
	var held: int = 0
	for s: Variant in shown:
		if String(s).begins_with("pounce:") or String(s).begins_with("turn:"):
			held += 1
	assert_int(held).override_failure_message("no turn / coil before the next bound: %s" % str(shown)).is_greater_equal(R51QFixes.LAND_HOLD_F - 2)
	assert_str(String(shown[shown.size() - 1])).override_failure_message("the next bound started facing away from the hero: %s" % str(shown)).is_equal("bound facing -1")


func test_off_is_run_50_the_next_bound_starts_at_once() -> void:
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	var r: Array = _after_landing(40)
	assert_int(int(r[0])).override_failure_message("OFF must stay Run 50: got %d" % int(r[0])).is_between(0, 2)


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
