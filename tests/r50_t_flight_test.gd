extends GdUnitTestSuite
## Run 50 lane T (GG 25 Nov: "jumps way too fast ... the jump attack are too fast and hard to doge, need to be more telegrphed"): with F2 SNOW BOSS > R50 TELEGRAPHS
## ON every jump attack flies at most 7.5 px a tick at ANY tick of its arc, a bound at most 10, every jump attack tells >= 45 ticks the first time and >= 36 learned,
## claws and slam >= 24 learned; with the row OFF the table is Run 49's (the pounce [32, 18], no flight keys).

const JUMPS: Array[String] = ["line_pounce", "flame_pounce", "wall_launch", "chain_dive", "bounce_ball"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	RimefangR46._r50_cached_key = -1


func after_test() -> void:
	RimefangR46._r50_cached_key = -1
	F2Tunables.end_test()


## The biggest move of any one tick along Rimefang._arc_point's arc over f ticks.
func _max_step(from: Vector2, to: Vector2, apex: float, f: int) -> float:
	var prev: Vector2 = from
	var mx: float = 0.0
	for t: int in range(1, f + 1):
		var k: float = float(t) / float(f)
		var p: Vector2 = from.lerp(to, k)
		p.y -= apex * 4.0 * k * (1.0 - k)
		mx = maxf(mx, p.distance_to(prev))
		prev = p
	return mx


func _moves(den: bool) -> Dictionary:
	return RimefangR46.r50_data(den)["moves"] as Dictionary


func test_pounce_flights_never_over_7_5() -> void:
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	for id: String in ["line_pounce", "flame_pounce"]:
		var r: Dictionary = _moves(true)[id] as Dictionary
		assert_float(float(r.get("flight_px_f", 99.0))).override_failure_message("%s has no flight cap" % id).is_less_equal(7.5)
		for d: float in [110.0, 200.0, 300.0, 440.0, 480.0, 560.0]:
			for dy: float in [-160.0, 0.0, 120.0]:
				var cur: Dictionary = {"from": Vector2(100.0, 500.0), "to": Vector2(100.0 + d, 500.0 + dy)}
				R46Moves.r50_plan_pounce(cur, r)
				var f: int = int(cur.get("flight_f", 0))
				var step: float = _max_step(cur["from"] as Vector2, cur["to"] as Vector2, float(cur.get("apex", 0.0)), f)
				assert_float(step).override_failure_message("%s %d px (dy %d): %.2f px a tick in %d ticks" % [id, d, dy, step, f]).is_less_equal(7.5 + 0.01)
				assert_float(float(cur["apex"])).is_greater_equal(30.0)


func test_tell_table() -> void:
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	var mv: Dictionary = _moves(true)
	for id: String in JUMPS:
		var r: Dictionary = mv[id] as Dictionary
		var tell: Array = r["tell"] as Array
		assert_int(int(tell[0])).override_failure_message("%s first tell %d < 45" % [id, int(tell[0])]).is_greater_equal(45)
		assert_int(int(tell[1])).override_failure_message("%s learned tell %d < 36" % [id, int(tell[1])]).is_greater_equal(36)
		if r.has("lock_f"):
			assert_int(int(r["lock_f"])).override_failure_message("%s lock_f" % id).is_between(10, int(tell[1]) - 10)
	for id2: String in ["claw_string", "ground_slam"]:
		assert_int(int(((mv[id2] as Dictionary)["tell"] as Array)[1])).override_failure_message("%s learned < 24" % id2).is_greater_equal(24)
	for id3: String in ["wall_launch", "chain_dive"]:
		var px: float = float((mv[id3] as Dictionary).get("launch_px_f", (mv[id3] as Dictionary).get("dive_px_f", 99.0)))
		assert_float(px).override_failure_message("%s flies %.1f px a tick" % [id3, px]).is_less_equal(7.5)
	var ball: Dictionary = mv["bounce_ball"] as Dictionary
	assert_float(float(ball.get("hop_cap_px_f", 99.0))).is_less_equal(7.5)
	for s: Variant in (ball["speed"] as Array):
		assert_float(float(s)).is_less_equal(7.5)
	var den: Dictionary = RimefangR46.r50_data(true)["den"] as Dictionary
	assert_float(float(den["launch_max_px"])).is_less_equal(520.0)
	assert_float(float(den["break_leap_px_f"])).is_less_equal(10.0)


func test_row_off_is_run_49() -> void:
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, false)
	var r: Dictionary = (RimefangR46.r49_data()["moves"] as Dictionary)["line_pounce"] as Dictionary
	assert_int(int((r["tell"] as Array)[0])).is_equal(32)
	assert_int(int((r["tell"] as Array)[1])).is_equal(18)
	assert_bool(r.has("flight_px_f")).is_false()
	var cur: Dictionary = {"from": Vector2.ZERO, "to": Vector2(440.0, 0.0)}
	R46Moves.r50_plan_pounce(cur, r)
	assert_bool(cur.has("flight_f") or cur.has("apex")).is_false()


func test_dive_climb_keeps_the_hang() -> void:
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	var r: Dictionary = _moves(true)["chain_dive"] as Dictionary
	var cur: Dictionary = {"from": Vector2(0.0, 0.0), "hang": Vector2(300.0, -220.0), "tell_f": 38}
	R46Moves.r50_plan_dive_climb(cur, r)
	var cf: int = int(cur["climb_f"])
	assert_int(int(cur["tell_f"]) - cf).is_equal(38)
	assert_float(_max_step(Vector2.ZERO, Vector2(300.0, -220.0), 60.0, cf)).is_less_equal(10.0 + 0.01)


func test_bound_planned_at_10() -> void:
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	var a: Vector2 = Vector2(100.0, 400.0)
	for d: float in [120.0, 380.0, 640.0, 900.0]:
		var b2: Vector2 = Vector2(100.0 + d, 340.0)
		var pl: Dictionary = RimefangR46.r50_bound_plan(a, b2, 22, 160.0)
		var f: int = int(pl["lp_f"])
		var step: float = _max_step(a, b2, float(pl["lp_apex"]), f)
		assert_float(step).override_failure_message("bound %d px: %.2f a tick in %d" % [d, step, f]).is_less_equal(10.0 + 0.01)
		assert_int(f).is_greater_equal(22)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, false)
	assert_bool(RimefangR46.r50_bound_plan(a, Vector2(700.0, 400.0), 22, 160.0).is_empty()).override_failure_message("row OFF must leave Run 49's bound").is_true()
