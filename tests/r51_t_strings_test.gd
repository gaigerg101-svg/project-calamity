extends GdUnitTestSuite
## Run 51 lane T (F2 SNOW BOSS > R51 STRINGS): strings tune the chain system that exists. With the row ON: no tell, lock or mark changes (the rule: never
## a shorter tell); the chain grows by one a phase; a linked move keeps only hand_f of its recovery (its drawing keeps its own pace); the window after the
## string's last move (its recovery + the breath) is at least window_min_f; a linked move raises the string's second read (crimson cracks, never "pant") and
## the last move drops it; a link that needs a long run into its band is out of the den brain's pool. With the row OFF all of it is Run 50's.

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(&"r49_den", true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)
	RimefangClips.clear_cache()
	RimefangR46._r50_cached_key = -1
	RimefangR46.r51_data_path = "res://data/bosses/rimefang_r51.json"
	RimefangR46.seen.clear()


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


func _den() -> RimefangR46:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	return boss


func _table(on: bool) -> Dictionary:
	F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
	return RimefangR46.r50_data(true).duplicate(true)


func test_no_tell_lock_or_mark_changes() -> void:
	var off: Dictionary = _table(false)
	var on: Dictionary = _table(true)
	assert_str(JSON.stringify(on["floors"])).is_equal(JSON.stringify(off["floors"]))
	for k: Variant in (off["moves"] as Dictionary).keys():
		var a: Dictionary = (off["moves"] as Dictionary)[k] as Dictionary
		var b: Dictionary = (on["moves"] as Dictionary)[k] as Dictionary
		for f: String in ["tell", "lock_f", "mark_w", "coil_share", "flight_px_f", "hot_k", "warn_f", "strike_f"]:
			if f == "strike_f" and String(k) == "back_leap":
				assert_int(int(b["strike_f"])).override_failure_message("the back leap (no damage) flies longer, never shorter").is_greater_equal(int(a["strike_f"]))
				continue
			assert_str(JSON.stringify(b.get(f, null))).override_failure_message("%s.%s changed with R51 STRINGS" % [String(k), f]).is_equal(JSON.stringify(a.get(f, null)))


func test_the_strings_data_follows_the_row() -> void:
	var off: Dictionary = _table(false)
	var on: Dictionary = _table(true)
	assert_str(_pairs(off["chain_len"] as Array)).is_equal("2-2 2-3 2-3")
	assert_str(_pairs(on["chain_len"] as Array)).is_equal("2-2 2-3 3-4")
	assert_bool(off.has("r51_string")).is_false()
	F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
	var onm: Dictionary = R46Selector.r51_links_over(on["moves"] as Dictionary)
	assert_bool((onm["line_pounce"] as Dictionary)["links"].has("tail_sweep")).is_true()
	assert_bool(((off["moves"] as Dictionary)["line_pounce"] as Dictionary)["links"].has("tail_sweep")).is_false()
	assert_bool((onm["charge_rake"] as Dictionary)["links"].has("wall_swipe")).is_true()
	assert_bool(((on["moves"] as Dictionary)["line_pounce"] as Dictionary)["links"].has("tail_sweep")).override_failure_message("the table itself keeps Run 50's links").is_false()


func test_no_partial_rows_without_the_new_attacks() -> void:
	# Q's flip check (01:02): with R50 NEW ATTACKS OFF the strings must not create the charge rake (or any row with no tell), in the den or the shaft
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, false)
	for den: bool in [true, false]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
		var t: Dictionary = RimefangR46.r50_data(den).duplicate(true)
		var sm: Dictionary = R46Selector.r51_links_over(t["moves"] as Dictionary)
		for k: Variant in sm.keys():
			assert_bool((sm[k] as Dictionary).has("tell")).override_failure_message("den=%s: %s has no tell" % [den, String(k)]).is_true()
			for l: Variant in ((sm[k] as Dictionary).get("links", []) as Array):
				assert_bool(sm.has(String(l))).override_failure_message("den=%s: %s links to a missing %s" % [den, String(k), String(l)]).is_true()
		assert_bool(sm.has("charge_rake")).override_failure_message("den=%s: the charge rake without R50 NEW ATTACKS" % den).is_false()


func _pairs(a: Array) -> String:
	var out: PackedStringArray = PackedStringArray()
	for p: Variant in a:
		out.append("%d-%d" % [int((p as Array)[0]), int((p as Array)[1])])
	return " ".join(out)


func _linked(b: RimefangR46, id: StringName, ph: int) -> int:
	b.phase = ph
	b.chain_left = 3
	b.begin_move(id)
	return b.recover_ticks()


func test_a_link_skips_its_end_pose_and_keeps_its_drawing_pace() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)
	var off_n: int = _linked(b, &"claw_string", 2)
	assert_bool(bool(b.cur.get("finisher", true))).override_failure_message("OFF: the claws should be a link here").is_false()
	assert_int(off_n).is_equal(15)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
	var on_n: int = _linked(b, &"claw_string", 2)
	assert_bool(bool(b.cur.get("finisher", true))).override_failure_message("ON: the claws should be a link here").is_false()
	assert_int(on_n).is_equal(6)
	assert_int(int(b.cur.get("r51_draw_n", -1))).is_equal(15)
	assert_int(_linked(b, &"line_pounce", 2)).override_failure_message("a pounce link keeps its drawn landing (16)").is_equal(16)
	assert_int(_linked(b, &"tail_sweep", 2)).override_failure_message("the tail sweep keeps its recovery (not in skip_kinds)").is_equal(15)
	assert_int(_linked(b, &"ice_lances", 2)).override_failure_message("the roar keeps its way down (not in skip_kinds)").is_equal(15)


func test_the_window_after_a_string() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
		for ph: int in [1, 2, 3]:
			b.phase = ph
			b.chain_left = 1
			b.begin_move(&"claw_string")
			assert_bool(bool(b.cur.get("finisher", false))).is_true()
			var w: int = b.recover_ticks() + b.chain_gap()
			if on:
				var wm: Array = (RimefangR46.r46_data()["r51_string"] as Dictionary)["window_min_f"] as Array
				assert_int(w).override_failure_message("P%d window %d" % [ph, w]).is_greater_equal(int(wm[ph - 1]))
				assert_int(w).override_failure_message("P%d window %d under one hero combo + a dash in" % [ph, w]).is_greater_equal(66)
			if ph == 1:
				assert_int(w).override_failure_message("P1 is as today").is_equal(26 + 60 if not on else maxi(26, 84 - 60) + 60)


func test_a_linked_move_raises_the_cue_and_the_last_drops_it() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	b._brain_start()
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
		b.r51_cue = false
		b.phase = 2
		b.chain_left = 3
		b.begin_move(&"claw_string")
		b.fsm.change_state(&"recover")
		assert_bool(b.r51_cue).override_failure_message("ON=%s" % on).is_equal(on)
		b.pose = "pant"
		b.r51_cue_tick()
		assert_bool(b.r51_cue_drawn).is_equal(on)
		assert_str(b.pose).is_equal("snarl_red" if on else "pant")
		b.chain_left = 1
		b.begin_move(&"line_pounce")
		b.fsm.change_state(&"recover")
		assert_bool(b.r51_cue).override_failure_message("the string's last move pants: no cue").is_false()


func test_a_link_needing_a_long_run_is_out_of_the_pool() -> void:
	# (the pounce after the claws: the claws themselves are a first move until P3, test_the_claws_are_a_first_move_until_p3)
	var off: Dictionary = _table(false)
	var sel: R49Selector = R49Selector.new(off["moves"] as Dictionary, 7, off.get("den", {}) as Dictionary)
	sel._c = {"phase": 2, "now": 1000, "dx": 600.0, "dy": 0.0, "run_px_f": 6.5}
	assert_float(float(sel._percepts(&"line_pounce", "link", &"claw_string", &"")["pool"])).is_equal(1.0)
	var on: Dictionary = _table(true)
	sel = R49Selector.new(on["moves"] as Dictionary, 7, on.get("den", {}) as Dictionary)
	sel._c = {"phase": 2, "now": 1000, "dx": 600.0, "dy": 0.0, "run_px_f": 6.5}
	assert_float(float(sel._percepts(&"line_pounce", "link", &"claw_string", &"")["pool"])).override_failure_message("160 px past its band = 25 ticks of running").is_equal(0.0)
	sel._c["dx"] = 450.0
	assert_float(float(sel._percepts(&"line_pounce", "link", &"claw_string", &"")["pool"])).override_failure_message("10 px = 2 ticks").is_equal(1.0)
	sel._c["phase"] = 1
	sel._c["dx"] = 600.0
	assert_float(float(sel._percepts(&"line_pounce", "link", &"claw_string", &"")["pool"])).override_failure_message("P1 as today").is_equal(1.0)


func test_p3_links_overlap_the_lances_new_strings_wait() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	var ln: RimefangHazards.Lance = RimefangHazards.Lance.new()
	ln.life_f = 100000
	b._hazards_root.add_child(ln)
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
		for ph: int in [1, 2, 3]:
			b.phase = ph
			b.chain_left = 1
			assert_bool(b.hazards_live()).override_failure_message("ON=%s P%d inside a string" % [on, ph]).is_equal(not (on and ph == 3))
			b.chain_left = 0
			assert_bool(b.hazards_live()).override_failure_message("ON=%s P%d a new string waits" % [on, ph]).is_true()
	var on_t: Dictionary = _table(true)
	assert_bool((R46Selector.r51_links_over(on_t["moves"] as Dictionary)["ice_lances"] as Dictionary)["links"].has("charge_rake")).is_true()


func test_the_claws_floor_covers_the_whole_string() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	b.settle_on(Vector2(640.0, FLOOR_Y))
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
		b.phase = 2
		b.facing_f = 1
		b._rects.clear()
		var r: Dictionary = b.sel.row(&"claw_string")
		b.r51_claw_floor(r, 0, 36)
		var bar: Rect2 = Rect2()
		for d: Dictionary in b._rects:
			var rc: Rect2 = d["r"] as Rect2
			if rc.size.y == 3.0 and rc.size.x > bar.size.x:
				bar = rc
		if not on:
			assert_float(bar.size.x).override_failure_message("OFF: no claws floor").is_equal(0.0)
			continue
		var want: float = float(r.get("box_reach", 92)) + float(r.get("lunge_px", 24)) * 3.0
		assert_float(bar.size.x).override_failure_message("the whole string's reach").is_equal(want)
		assert_float(bar.position.x).is_equal_approx(b._pos.x + 8.0, 1.0)
		assert_float(bar.end.y).is_equal_approx(b.stand_y(), 0.5)


func test_a_far_closer_starts_close_instead_of_fleeing() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	b.settle_on(Vector2(640.0, FLOOR_Y))
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
		b.phase = 2
		b.chain_left = 2
		b.begin_move(&"charge_rake")
		assert_bool(b.r51_start_close_at(40, 150.0)).override_failure_message("ON=%s: 150 px, band from 280" % on).is_equal(on)
		assert_bool(b.r51_start_close_at(40, 100.0)).override_failure_message("under 110 px: never (a pounce band minimum)").is_false()
		assert_bool(b.r51_start_close_at(20, 150.0)).override_failure_message("before start_close_f").is_false()
		assert_bool(b.r51_start_close_at(40, 40.0)).override_failure_message("on top of him").is_false()
		assert_bool(b.r51_start_close_at(40, 300.0)).override_failure_message("in its band: its own position").is_false()
		b.begin_move(&"bounce_ball")
		assert_bool(b.r51_start_close_at(40, 150.0)).override_failure_message("the ball keeps its own position (its lane needs its span)").is_false()


func test_the_claws_are_a_first_move_until_p3() -> void:
	var on: Dictionary = _table(true)
	var sel: R49Selector = R49Selector.new(on["moves"] as Dictionary, 7, on.get("den", {}) as Dictionary)
	sel._c = {"phase": 2, "now": 1000, "dx": 120.0, "dy": 0.0, "run_px_f": 6.5}
	assert_float(float(sel._percepts(&"claw_string", "link", &"line_pounce", &"")["pool"])).override_failure_message("P2: no claws as a link").is_equal(0.0)
	assert_float(float(sel._percepts(&"claw_string", "link", &"back_leap", &"")["pool"])).override_failure_message("the anti-hug's hop -> claws stays").is_equal(1.0)
	assert_float(float(sel._percepts(&"claw_string", "open", &"", &"")["pool"])).override_failure_message("a string's first move").is_equal(1.0)
	sel._c["phase"] = 3
	assert_float(float(sel._percepts(&"claw_string", "link", &"line_pounce", &"")["pool"])).override_failure_message("P3: a link").is_equal(1.0)
	var off: Dictionary = _table(false)
	sel = R49Selector.new(off["moves"] as Dictionary, 7, off.get("den", {}) as Dictionary)
	sel._c = {"phase": 2, "now": 1000, "dx": 120.0, "dy": 0.0, "run_px_f": 6.5}
	assert_float(float(sel._percepts(&"claw_string", "link", &"line_pounce", &"")["pool"])).override_failure_message("OFF: Run 50's links").is_equal(1.0)


func test_the_ride_runs_in_real_time_however_fast_he_hits() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	b.settle_on(Vector2(640.0, FLOOR_Y))
	b._brain_start()
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
		b.fsm.change_state(&"ridden")
		b.hitstop_f = 0
		var frozen: int = 0
		for i: int in 40:  # a hit every 3 ticks for 120 ticks: each asks for 6 ticks of hit-stop
			b.add_hitstop(6)
			for k: int in 3:
				if b.hitstop_f > 0:
					b.hitstop_f -= 1
					frozen += 1
		if on:
			assert_int(frozen).override_failure_message("ON: frozen %d ticks of 120 (the ride must run on in real time)" % frozen).is_less_equal(30)
		else:
			assert_int(frozen).override_failure_message("OFF: Run 50 (every hit freezes him)").is_equal(120)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
	b.fsm.change_state(&"plan")
	b.hitstop_f = 0
	b.add_hitstop(6)
	assert_int(b.hitstop_f).override_failure_message("outside the ride: Run 50's hit-stop").is_equal(6)


func test_the_charge_spot_is_picked_once() -> void:
	var cur: Dictionary = {}
	assert_float(R50Moves.r51_lock_spot(cur, 900.0, 640.0)).is_equal(900.0)
	assert_float(R50Moves.r51_lock_spot(cur, 380.0, 700.0)).override_failure_message("the hero walked past: the spot stays").is_equal(900.0)
	assert_float(R50Moves.r51_lock_spot(cur, 760.0, 760.0)).override_failure_message("the hero in the band: start here").is_equal(760.0)


func test_the_ball_bounces_under_the_cap() -> void:
	for den: bool in [true, false]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
		var t: Dictionary = RimefangR46.r50_data(den).duplicate(true)
		var sm: Dictionary = R46Selector.r51_links_over(t["moves"] as Dictionary)
		if not den:
			assert_bool(sm.has("bounce_ball")).override_failure_message("the shaft has no ball: never a new row").is_equal((t["moves"] as Dictionary).has("bounce_ball"))
			continue
		var r: Dictionary = sm["bounce_ball"] as Dictionary
		for hf: Variant in (r.get("hop_f", [46, 40, 36]) as Array):
			var vy: float = 4.0 * float(r.get("apex", 92)) / float(hf)
			assert_float(vy).override_failure_message("hop_f %d: %.1f px a tick up from a bounce" % [int(hf), vy]).is_less_equal(7.5)
		assert_float(float(r.get("apex", 0)) + float(r.get("centre", 42)) - float(r.get("r", 27))).override_failure_message("he walks under the apex").is_greater(60.0)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)
	var off: Dictionary = RimefangR46.r50_data(true).duplicate(true)
	assert_float(float(((off["moves"] as Dictionary)["bounce_ball"] as Dictionary)["apex"])).override_failure_message("OFF: Run 50's apex").is_equal(92.0)


func test_he_turns_before_a_tell_when_he_arrives_facing_away() -> void:
	# AUDIT 10: POSITION ended with him facing away from the hero and the tell's first tick flipped him (gallop:8 -> rake1:0 in one tick)
	F2Tunables.set_value(&"r49_rig_anim", true)
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	b.settle_on(Vector2(640.0, FLOOR_Y))
	var h: Hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	add_child(h)
	h.global_position = Vector2(400.0, FLOOR_Y)
	b.hero = h
	b.facing_f = 1  # facing away (the hero is at his left)
	if b.look.a_clip("turn").is_empty():
		h.free()
		return  # no turn clip in this set: the tell's face_hero as before
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)
	assert_bool(b.r51_turn_first()).is_true()  # (the helper itself: the row only gates its callers)
	b.r50_turn_t = -100000
	b.facing_f = 1
	F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
	var turned: int = -1
	for t: int in 40:
		b.tick += 1
		if not b.r51_turn_first():
			turned = t
			break
	assert_int(turned).override_failure_message("the turn never ended").is_greater(3)
	assert_int(b.facing_f).override_failure_message("he faces the hero when the turn ends").is_equal(-1)
	h.global_position = Vector2(900.0, FLOOR_Y)
	b.facing_f = 1
	b.r50_turn_t = -100000
	assert_bool(b.r51_turn_first()).override_failure_message("facing him: no turn").is_false()
	h.free()


func test_the_slam_marks_from_its_first_tick() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	b.settle_on(Vector2(640.0, FLOOR_Y))
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_STRINGS, on)
		b.phase = 2
		b.chain_left = 1
		b.begin_move(&"ground_slam")
		b._lines.clear()
		b.moves_k.tell_tick(b.cur, 1, 40)
		var floor_line: bool = false
		for l: Dictionary in b._lines:
			if absf((l["a"] as Vector2).y - (b.stand_y() - 2.0)) < 1.0:
				floor_line = true
		assert_bool(floor_line).override_failure_message("ON=%s: the crest line at the tell's first tick" % on).is_equal(on)


func test_a_stagger_drops_a_bound_in_flight() -> void:
	# R's find (03:31): after a forced ride's throw the next bound resumed mid-way (the stale lp_* of a bound begun before the stagger)
	var b: RimefangR46 = _den()
	b._pos = Vector2(640.0, FLOOR_Y)
	b.settle_on(Vector2(640.0, FLOOR_Y))
	b._brain_start()
	F2Tunables.register_r51()
	for fixes: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_FIXES, fixes)
		b.fsm.change_state(&"plan")
		b.mv["lp_from"] = Vector2(600.0, 900.0)
		b.mv["lp_t"] = 6
		b.mv["lp_f"] = 22
		b.mv["lp_to"] = Vector2(300.0, FLOOR_Y)
		b.fsm.change_state(&"open")
		assert_bool(b.mv.has("lp_from") or b.mv.has("lp_t")).override_failure_message("FIXES=%s: the bound's state after the stagger" % fixes).is_equal(not fixes)
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)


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
