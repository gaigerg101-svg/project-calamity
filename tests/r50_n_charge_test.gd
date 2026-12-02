extends GdUnitTestSuite
## Run 50 lane N: the charge rake (R50Moves kind "charge", row charge_rake in data/bosses/rimefang_r50_moves.json, clip n_charge + lane R's gallop + rake1).
## Only with F2 SNOW BOSS > R50 NEW ATTACKS ON, from phase 2; a 40-tick tell every time; a crimson streak on the floor along his line from the FIRST tell
## tick; the run never passes 7 px a tick, ends before the line's end and ends in one rake; the gallop is drawn by distance (planted paws).

var boss: RimefangR46 = null
var arena: N50Den = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, false)
	RimefangR46._r50_cached_key = -1
	RimefangR46._den_active = false
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()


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
	F2Tunables.end_test()


func _on(v: bool) -> void:
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, v)
	RimefangClips.clear_cache()


func _row() -> Dictionary:
	return (RimefangR46.r46_data()["moves"] as Dictionary)["charge_rake"] as Dictionary


func test_the_row_exists_only_with_the_row_on_from_phase_2_with_a_40_tick_tell_every_time() -> void:
	assert_bool((RimefangR46.r46_data()["moves"] as Dictionary).has("charge_rake")).override_failure_message("OFF: Run 49's move list").is_false()
	_on(true)
	var r: Dictionary = _row()
	var tell: Array = r["tell"] as Array
	assert_int(int(tell[0])).is_greater_equal(36)
	assert_int(int(tell[1])).override_failure_message("never shortened by learning").is_equal(int(tell[0]))
	assert_float(float((r["weight"] as Array)[0])).override_failure_message("from phase 2 on").is_equal(0.0)
	assert_float(float(r["speed"])).override_failure_message("the run is 7 px a tick, under the 7.5 cap").is_less_equal(7.5)
	assert_bool(R50Moves.graded("charge")).is_true()
	assert_bool(RimefangClips.clip(&"n_charge").is_empty()).override_failure_message("the tell clip").is_false()


func test_the_line_ends_past_the_hero_at_least_a_min_run_away_inside_the_footing() -> void:
	_on(true)
	var b: RimefangR46 = _den()
	var r: Dictionary = _row()
	var ov: float = float(r["overshoot_px"])
	assert_float(ov).override_failure_message("the run passes the hero: the rake lands beyond a jumping hero").is_greater(float(r["rake_at_px"]) + 100.0)
	assert_float(R50Moves.charge_end(b, r, 600.0, 1, 800.0)).override_failure_message("past the hero by the overshoot").is_equal(800.0 + ov)
	assert_float(R50Moves.charge_end(b, r, 700.0, -1, 500.0)).is_equal(500.0 - ov)
	assert_float(R50Moves.charge_end(b, r, 600.0, 1, 620.0)).override_failure_message("a hero at his nose: still a real run").is_equal(600.0 + float(r["min_run_px"]))
	assert_float(R50Moves.charge_end(b, r, 400.0, 1, 2000.0)).override_failure_message("never past the far end of the line he can run").is_equal(400.0 + float(r["max_run_px"]))
	assert_float(R50Moves.charge_end(b, r, 1100.0, 1, 1240.0)).override_failure_message("inside his footing").is_less_equal(b.foot_x1() - 40.0)


func test_a_whole_charge_streak_from_tick_1_run_at_most_7_then_one_rake() -> void:
	_on(true)
	var b: RimefangR46 = _den()
	b._pos = Vector2(400.0, b.stand_y())
	b.facing_f = 1
	var r: Dictionary = _row()
	var cur: Dictionary = {"id": &"charge_rake", "row": r, "start": 0, "sight": 0, "tell_f": 40}
	b.cur = cur
	b.moves_k.tell_begin(cur)
	cur["dir"] = 1
	cur["x0"] = 400.0
	b._rects.clear()
	b._lines.clear()
	b.moves_k.tell_tick(cur, 1, 40)
	var bar: bool = false
	for rr: Dictionary in b._rects:
		var rc: Rect2 = rr["r"] as Rect2
		var c: Color = rr["c"] as Color
		if c.r > 0.6 and c.g < 0.45 and rc.size.y == 3.0 and rc.size.x >= 100.0 and absf(rc.end.y - b.stand_y()) < 1.0:
			bar = true
	assert_bool(bar).override_failure_message("the streak lies on the floor from the first tell tick").is_true()
	assert_int(b._lines.size()).override_failure_message("chevrons point the way").is_greater(0)
	assert_str(b._cur_clip).is_equal("n_charge")
	for t: int in range(2, 41):
		b.moves_k.tell_tick(cur, t, 40)
	var end_x: float = float(cur["end_x"])
	b.moves_k.strike_begin(cur)
	var n: int = 0
	var done: bool = false
	var prev: float = b._pos.x
	var top: float = 0.0
	var raked: bool = false
	while not done and n < 300:
		n += 1
		done = b.moves_k.strike_tick(cur, n)
		if int(cur.get("rake_t", -1)) < 0:
			top = maxf(top, b._pos.x - prev)
		else:
			raked = true
		prev = b._pos.x
	assert_bool(done).is_true()
	assert_bool(raked).override_failure_message("it ends in the rake").is_true()
	assert_float(top).override_failure_message("never faster than 7 px a tick").is_less_equal(7.0)
	assert_float(b._pos.x).override_failure_message("he stops before the line's end (the rake reaches it)").is_less_equal(end_x)
	var cb: Rect2 = b.claw_box(r)
	assert_float(cb.end.x).override_failure_message("the rake never reaches past the drawn streak").is_less_equal(end_x + R50Moves.rake_tail(r) + 0.5)
	assert_float(b._pos.x).is_greater(400.0 + 250.0)


func test_the_gallop_is_drawn_by_distance_so_a_stride_later_is_the_same_drawing() -> void:
	_on(true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, false)  # Run 50 lead: pinned while TELEGRAPHS handed the drawing to T's r50_draw_gait; N (402827045): the charge always draws R's gallop by distance now, so the pin is harmless either way
	var c: Dictionary = R50Moves.gallop_clip()
	assert_bool(c.is_empty()).override_failure_message("lane R's gallop is read whatever R50 FRAMES says").is_false()
	var b: RimefangR46 = _den()
	var stride: float = float(c["stride_px"])
	R50Moves.draw_gallop(b, 37.0)
	var f0: int = b._cur_frame
	R50Moves.draw_gallop(b, 37.0 + stride)
	assert_int(b._cur_frame).override_failure_message("one stride later: the same drawing").is_equal(f0)
	R50Moves.draw_gallop(b, 37.0 + stride * 0.5)
	assert_int(b._cur_frame).override_failure_message("half a stride: half the cycle on").is_not_equal(f0)


func _den() -> RimefangR46:
	arena = N50Den.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	return boss


class N50Den:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(300, 900)
		add_child(cam)
		cam.make_current()

	func is_den() -> bool:
		return true

	func collapse_done(id: StringName) -> void:
		collapsed.emit(id)

	func set_phase(_n: int) -> void:
		pass

	func collapse(_id: String) -> void:
		pass

	func segment_rect(n: int) -> Rect2:
		return Rect2(0, 0, 1280 if n == 1 else 1920, 1080)

	func boss_spawn(n: int) -> Vector2:
		return Vector2(1100, 1000) if n == 1 else Vector2(1620, 1000)

	func anchors_for_phase(_n: int) -> Array:
		return []

	func perches(n: int) -> Array:
		return [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248 if n == 1 else 1888}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
			{"pos": [1248 if n == 1 else 1888, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]
