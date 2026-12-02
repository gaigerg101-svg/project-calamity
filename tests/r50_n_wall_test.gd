extends GdUnitTestSuite
## Run 50 lane N: the wall swipe (the leftover; R50Moves kind "wallswipe", row wall_swipe). Only with F2 SNOW BOSS > R50 NEW ATTACKS ON, from phase 2; a jump
## attack's tell (>= 45 every time); the zone on the floor from the FIRST tell tick; the second cue (a RED_HOT flash) >= 20 ticks before the strike; the drop never
## faster than 7.5 px a tick; the skid-rake out to the zone's end; the whole cling and swipe ON SCREEN (the lead: off-screen 0 in tell and strike); no wall near the
## hero (or none in his view) = the move gives up in POSITION.

var boss: RimefangR46 = null
var arena: N50Den = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, false)
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)  # Run 51 Q: this suite starts the swipe's tell 168 px from the wall (no POSITION): R51 FIXES gives that up (never a cling teleport; tests/r51_q_wall_test.gd)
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
	return (RimefangR46.r46_data()["moves"] as Dictionary)["wall_swipe"] as Dictionary


func test_the_row_exists_only_with_the_row_on_from_phase_2_with_a_jump_attacks_tell() -> void:
	assert_bool((RimefangR46.r46_data()["moves"] as Dictionary).has("wall_swipe")).override_failure_message("OFF: Run 49's move list").is_false()
	_on(true)
	var r: Dictionary = _row()
	var tell: Array = r["tell"] as Array
	assert_int(int(tell[0])).override_failure_message("a jump attack: >= 45 the first time").is_greater_equal(45)
	assert_int(int(tell[1])).override_failure_message("never shortened by learning").is_equal(int(tell[0]))
	assert_float(float((r["weight"] as Array)[0])).override_failure_message("from phase 2 on").is_equal(0.0)
	assert_float(float(r["drop_px_f"])).is_less_equal(7.5)
	assert_float(float(r["slide_px_f"])).is_less_equal(7.5)


func test_a_whole_swipe_zone_from_tick_1_second_cue_drop_capped_slide_to_the_end_all_on_screen() -> void:
	_on(true)
	var b: RimefangR46 = _den()
	b._pos = Vector2(200.0, b.stand_y())  # (no hero: his feet are the boss's own spot) the west wall (x 32) is 168 px away and inside the camera's view
	var r: Dictionary = _row()
	var tf: int = int((r["tell"] as Array)[0])
	var cur: Dictionary = {"id": &"wall_swipe", "row": r, "start": 0, "sight": 0, "tell_f": tf}
	b.cur = cur
	b.moves_k.position_begin(cur)
	assert_bool(bool(cur.get("void", false))).override_failure_message("a wall near him, in view: the swipe goes on").is_false()
	var view: Rect2 = b.cam_view()
	assert_bool(view.has_area()).is_true()
	b.moves_k.tell_begin(cur)
	assert_bool(b.on_wall).override_failure_message("he clings").is_true()
	var hot_at: int = R50Moves.hot_tick(r, tf)
	assert_int(tf - hot_at).override_failure_message("the second cue >= 20 ticks before the strike").is_greater_equal(20)
	var flash: bool = false
	var off: int = 0
	for t: int in range(1, tf + 1):
		b._rects.clear()
		b._lines.clear()
		b.moves_k.tell_tick(cur, t, tf)
		var bar: bool = false
		for rr: Dictionary in b._rects:
			var rc: Rect2 = rr["r"] as Rect2
			var c: Color = rr["c"] as Color
			if rc.size.y == 3.0 and rc.size.x >= 100.0 and absf(rc.end.y - b.stand_y()) < 1.0:
				bar = true
				if c == RimefangR46.RED_HOT:
					flash = true
					assert_int(t).override_failure_message("no flash before the second cue").is_greater_equal(hot_at)
		if t == 1:
			assert_bool(bar).override_failure_message("the zone lies on the floor from the first tell tick").is_true()
		off += 0 if view.has_point(b._pos) else 1
		assert_float(b._pos.y + 88.0).override_failure_message("the cling drawing (88 px under its middle) never below the floor (t %d)" % t).is_less_equal(b.stand_y())
	assert_bool(flash).override_failure_message("the second cue flashes").is_true()
	b.moves_k.strike_begin(cur)
	var n: int = 0
	var done: bool = false
	var prev: Vector2 = b._pos  # (the body's middle: a cling and a flight carry it in _pos, the ground carries the feet)
	var top: float = 0.0
	while not done and n < 200:
		n += 1
		done = b.moves_k.strike_tick(cur, n)
		var mid: Vector2 = b._pos if n <= int(cur["drop_f"]) else b._pos + Vector2(0.0, -RimefangR46.BODY_CY)
		top = maxf(top, mid.distance_to(prev))
		prev = mid
		off += 0 if view.has_point(b._pos) else 1
	assert_bool(done).is_true()
	assert_float(top).override_failure_message("never faster than 7.5 px a tick (drop and slide), got %.1f" % top).is_less_equal(7.6)
	var z: Vector2 = cur["zone"] as Vector2
	assert_float(absf(b._pos.x + signf(z.y - z.x) * float(r["slide_box_px"]) - z.y)).override_failure_message("the rake's box ends exactly at the zone's drawn end (the mark is the whole danger)").is_less_equal(1.0)
	assert_int(off).override_failure_message("the whole tell and strike on screen").is_equal(0)


func test_no_wall_near_the_hero_or_none_in_his_view_the_move_gives_up_in_position() -> void:
	_on(true)
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, b.stand_y())  # the walls are 608 px away
	var cur: Dictionary = {"id": &"wall_swipe", "row": _row(), "start": 0, "sight": 0, "tell_f": 48}
	b.cur = cur
	b.moves_k.position_begin(cur)
	assert_bool(bool(cur.get("void", false))).override_failure_message("no wall within reach of him: it gives up").is_true()
	# a wall near him but outside the camera's view
	var w: Dictionary = {"pos": Vector2(900.0, 512.0), "kind": &"wall_l", "y0": 24.0, "y1": 1000.0}
	assert_bool(R50Moves.wall_in_view(b, w, b.stand_y() - 120.0)).override_failure_message("x 900 is outside a view of -20..620").is_false()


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
