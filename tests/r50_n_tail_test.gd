extends GdUnitTestSuite
## Run 50 lane N: the tail sweep (R50Moves kind "tail", rows tail_sweep / tail_sweep_teach in data/bosses/rimefang_r50_moves.json, clip n_tail).
## The rows exist only with F2 SNOW BOSS > R50 NEW ATTACKS ON (phase 2+; phase 1 teaches it once); the tell is >= 36 every time (never shortened by learning);
## the ring is on the floor from the FIRST tell tick; the hitbox is a low band (a jump clears it) behind him, then all round him, then on the hero's side;
## he ends facing the other way (the clip's spin); the den's brain grades it by distance only while the row is ON.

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


func _moves() -> Dictionary:
	return RimefangR46.r46_data()["moves"] as Dictionary


func test_the_rows_exist_only_with_the_row_on_from_phase_2_and_phase_1_teaches_once() -> void:
	assert_bool(_moves().has("tail_sweep")).override_failure_message("OFF: Run 49's move list exactly").is_false()
	assert_bool(_moves().has("tail_sweep_teach")).is_false()
	_on(true)
	for den: bool in [false, true]:
		RimefangR46._den_active = den
		var mv: Dictionary = _moves()
		assert_bool(mv.has("tail_sweep") and mv.has("tail_sweep_teach")).is_true()
		for id: String in ["tail_sweep", "tail_sweep_teach"]:
			var r: Dictionary = mv[id] as Dictionary
			var tell: Array = r["tell"] as Array
			assert_int(int(tell[0])).override_failure_message("%s: a tell of at least 36 every time" % id).is_greater_equal(36)
			assert_int(int(tell[1])).override_failure_message("%s: never shortened by learning" % id).is_equal(int(tell[0]))
			assert_str(String(r["kind"])).is_equal("tail")
		var w: Array = (mv["tail_sweep"] as Dictionary)["weight"] as Array
		assert_float(float(w[0])).override_failure_message("the sweep proper starts in phase 2").is_equal(0.0)
		assert_bool(float(w[1]) > 0.0 and float(w[2]) > 0.0).is_true()
		var tw: Array = (mv["tail_sweep_teach"] as Dictionary)["weight"] as Array
		assert_bool(float(tw[0]) > 0.0 and float(tw[1]) == 0.0 and float(tw[2]) == 0.0).override_failure_message("the teaching sweep is phase 1 only").is_true()
		assert_int(int((mv["tail_sweep_teach"] as Dictionary)["cooldown_f"])).override_failure_message("once a fight").is_greater_equal(100000)
		var links: Array = (mv["claw_string"] as Dictionary)["links"] as Array
		assert_bool(links.has("tail_sweep") and links.has("line_pounce") and links.has("ground_slam")).override_failure_message("links restated in full").is_true()
		assert_bool(((RimefangR46.r46_data()["fallback_clips"] as Dictionary)).has("n_tail")).is_true()
	RimefangR46._den_active = false
	_on(false)
	assert_bool(_moves().has("tail_sweep")).override_failure_message("and back OFF").is_false()


func test_the_clip_is_read_only_with_the_row_on_and_fits_the_table() -> void:
	assert_bool(RimefangClips.clip(&"n_tail").is_empty()).override_failure_message("OFF: no n_ clip").is_true()
	_on(true)
	var c: Dictionary = RimefangClips.clip(&"n_tail")
	assert_bool(c.is_empty()).override_failure_message("ON: assets/bosses/rimefang_r50/n_tail").is_false()
	assert_bool(RimefangClips.clip(&"n_tail_red").is_empty()).override_failure_message("the crimson twin").is_false()
	var ev: Dictionary = c["events"] as Dictionary
	var holds: PackedInt32Array = c["holds"] as PackedInt32Array
	var sums: Array[int] = [0, 0, 0]
	for i: int in holds.size():
		sums[0 if i < int(ev[&"tell_end"]) else (1 if i < int(ev[&"strike_off"]) else 2)] += holds[i]
	var r: Dictionary = _moves()["tail_sweep"] as Dictionary
	assert_int(sums[0]).override_failure_message("tell drawings = the table's 40 ticks").is_equal(int((r["tell"] as Array)[0]))
	assert_int(sums[1]).override_failure_message("strike drawings = strike_f (the hit ticks are built to it)").is_equal(int(r["strike_f"]))
	assert_int(sums[2]).is_equal(int(r["recover_f"]))


func test_the_hitbox_is_a_low_band_behind_then_all_round_then_on_the_heros_side() -> void:
	_on(true)
	var r: Dictionary = _moves()["tail_sweep"] as Dictionary
	var cx: float = 600.0
	var fy: float = 1000.0
	var rr: float = R50Moves.reach_px(r)
	var dir: float = 1.0  # the hero is on his right
	assert_bool(R50Moves.sweep_box(r, 0, dir, cx, fy).size.x == 0.0).override_failure_message("the whip is in the air: no hit").is_true()
	var back: Rect2 = R50Moves.sweep_box(r, 1, dir, cx, fy)
	assert_bool(back.end.x <= cx and back.position.x <= cx - rr + 1.0).override_failure_message("first behind him: %s" % back).is_true()
	var mid: Rect2 = R50Moves.sweep_box(r, 3, dir, cx, fy)
	assert_bool(mid.position.x <= cx - rr + 1.0 and mid.end.x >= cx + rr - 1.0).override_failure_message("then all round him").is_true()
	var front: Rect2 = R50Moves.sweep_box(r, 6, dir, cx, fy)
	assert_bool(front.position.x >= cx and front.end.x >= cx + rr - 1.0).override_failure_message("then on the hero's side: %s" % front).is_true()
	assert_bool(R50Moves.sweep_box(r, 9, dir, cx, fy).size.x == 0.0).override_failure_message("the flick is off the floor").is_true()
	assert_bool(R50Moves.sweep_box(r, -1, -1.0, cx, fy).size.x == 0.0).is_true()
	# a hero standing in the ring is hit; one whose feet are 32 px up (a jump) is not; one outside the ring is not
	var stand: Rect2 = Rect2(cx + 100.0 - 8.0, fy - 46.0, 16.0, 46.0)
	var jump: Rect2 = Rect2(cx + 100.0 - 8.0, fy - 46.0 - 32.0, 16.0, 46.0)
	var out: Rect2 = Rect2(cx + rr + 12.0, fy - 46.0, 16.0, 46.0)
	assert_bool(front.intersects(stand)).is_true()
	assert_bool(front.intersects(jump)).override_failure_message("a jump clears the sweep").is_false()
	assert_bool(front.intersects(out) or back.intersects(out) or mid.intersects(out)).override_failure_message("outside the ring is safe").is_false()


func test_a_whole_sweep_rings_from_the_first_tick_draws_n_tail_and_ends_facing_the_other_way() -> void:
	_on(true)
	var b: RimefangR46 = _den()
	var r: Dictionary = _moves()["tail_sweep"] as Dictionary
	b.facing_f = 1
	var tf: int = int((r["tell"] as Array)[0])
	var cur: Dictionary = {"id": &"tail_sweep", "row": r, "start": 0, "sight": 3, "tell_f": b.learned_ticks(r["tell"], {"sight": 3})}
	assert_int(int(cur["tell_f"])).override_failure_message("learned: the same tell").is_equal(tf)
	b.cur = cur
	b.moves_k.tell_begin(cur)
	var dir: int = int(cur["dir"])
	b._lines.clear()
	b.moves_k.tell_tick(cur, 1, tf)
	assert_int(b._lines.size()).override_failure_message("the ring is on the floor from the first tell tick").is_greater_equal(R50Moves.RING_SEGS)
	assert_str(b._cur_clip).is_equal("n_tail")
	var hot_at: int = R50Moves.hot_tick(r, tf)
	var seen_flash: bool = false
	for t: int in range(2, tf + 1):
		b._lines.clear()
		b.moves_k.tell_tick(cur, t, tf)
		var c0: Color = (b._lines[0] as Dictionary)["c"] as Color
		if t < hot_at:
			assert_bool(c0 == RimefangR46.RED_HOT).override_failure_message("no flash before the snap (t %d)" % t).is_false()
		elif t < hot_at + 3:
			seen_flash = seen_flash or c0 == RimefangR46.RED_HOT
	assert_bool(seen_flash).override_failure_message("the second cue: the ring flashes RED_HOT at the snap").is_true()
	assert_int(hot_at).override_failure_message("the snap leaves >= 20 ticks before the strike").is_less_equal(tf - 20)
	assert_bool((b._lines[0] as Dictionary)["c"] == RimefangR46.RED_LINE).override_failure_message("hot at the end of the tell").is_true()
	assert_int(b._cur_frame).override_failure_message("the last tell drawing (the cock) shows on the last tell tick").is_equal(int((b.a_cur["events"] as Dictionary)[&"tell_end"]) - 1)
	b.moves_k.strike_begin(cur)
	var n: int = 0
	var done: bool = false
	var frames: Array[int] = []
	while not done and n < 100:
		n += 1
		done = b.moves_k.strike_tick(cur, n)
		frames.append(b._cur_frame)
	assert_int(n).is_equal(int(r["strike_f"]))
	var te: int = int((b.a_cur["events"] as Dictionary)[&"tell_end"])
	assert_int(frames[0]).override_failure_message("the whip shows on the strike's first tick").is_equal(te)
	b.moves_k.recover_begin(cur)
	for t: int in range(1, 31):
		b.moves_k.recover_tick(cur, t, 30)
		if t < 30:
			assert_int(b.facing_f).override_failure_message("his facing holds until the clip has turned him").is_equal(dir)
	assert_int(b.facing_f).override_failure_message("he spun round: he now faces the other way").is_equal(-dir)


func test_the_den_brain_grades_it_by_distance_only_with_the_row_on() -> void:
	assert_bool(R50Moves.graded("tail")).override_failure_message("OFF: Run 49's brain").is_false()
	_on(true)
	assert_bool(R50Moves.graded("tail")).is_true()
	assert_bool(R50Moves.graded("claws")).is_false()
	RimefangR46._den_active = true
	var sel: R49Selector = R49Selector.new(_moves(), 7, {"position_max_f": 60})
	sel._c = {"phase": 2, "now": 1000, "dx": 600.0, "dy": 0.0, "run_px_f": 6.5}
	var far: Dictionary = sel._percepts(&"tail_sweep", "open", &"", &"")
	assert_float(float(far["approach_f"])).override_failure_message("600 px away: ticks of running to its band").is_greater(60.0)
	sel._c["dx"] = 100.0
	assert_float(float(sel._percepts(&"tail_sweep", "open", &"", &"")["approach_f"])).is_equal(0.0)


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
