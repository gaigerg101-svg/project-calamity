extends GdUnitTestSuite
## Run 50 lane T: the jump tell drawn the R50 way (F2 SNOW BOSS > R50 TELEGRAPHS): the coil holds >= 45 % of the tell (and >= 16 ticks) at both tempos, the body
## flashes the _red twin at the lock (2 red, 2 plain, then red), a long flight keeps its launch drawings at their own holds; the gait ramps up and brakes over
## ~10 ticks and arrives without overshoot; the stride phase by distance shows every gallop drawing once a cycle at 6.5 px a tick; the ball's planned bounces are
## where it really lands.

var _old_rig: Variant = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.set_value(&"r49_rig_anim", true)  # Run 49's rig pounce (the shipped clip)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, false)  # Run 50 lead: this suite pins Run 49's pounce (R50 FRAMES ships ON from MIGRATIONS[13])
	RimefangClips.clear_cache()
	RimefangR46._r50_cached_key = -1


func after_test() -> void:
	RimefangClips.clear_cache()
	RimefangR46._r50_cached_key = -1
	F2Tunables.end_test()


func test_the_coil_holds_45_percent_at_both_tempos() -> void:
	var a: Dictionary = RimefangClips.clip(&"pounce")
	assert_bool(a.is_empty()).override_failure_message("no pounce clip").is_false()
	var ci: int = RimefangR46.r50_coil_index(a)
	assert_int(ci).override_failure_message("the coil should be the deepest crouch (Run 49 drawing 8)").is_equal(8)
	for tf: int in [48, 43, 38]:
		var held: int = 0
		var prev: int = -1
		for t: int in range(0, tf + 1):
			var f: int = RimefangR46.r50_coil_frame_t(a, t, tf, 0.5)
			assert_int(f).override_failure_message("tf %d t %d: frame %d went back" % [tf, t, f]).is_greater_equal(prev)
			prev = f
			if f == ci:
				held += 1
		assert_int(held).override_failure_message("tf %d: the coil held %d ticks" % [tf, held]).is_greater_equal(maxi(16, ceili(0.45 * float(tf))))


func test_the_lock_flash() -> void:
	var lock_at: int = 32
	var seq: String = ""
	for t: int in range(30, 40):
		seq += "r" if RimefangR46.r50_tell_variant(t, lock_at) != "" else "."
	assert_str(seq).is_equal("...rr..rrr")


func test_a_long_flight_keeps_its_launch_drawings() -> void:
	var a: Dictionary = RimefangClips.clip(&"pounce")
	var te: int = R46Look.ev_of(a, "tell_end", 0)
	var prev: int = -1
	var counts: Dictionary = {}
	for t: int in range(0, 66):
		var f: int = RimefangR46.r50_flight_index(a, t, 65)
		assert_int(f).is_greater_equal(prev)
		prev = f
		counts[f] = int(counts.get(f, 0)) + 1
	var holds: PackedInt32Array = a["holds"]
	assert_int(int(counts.get(te, 0))).override_failure_message("the push-off drawing held %d ticks (its own hold %d)" % [int(counts.get(te, 0)), holds[te]]).is_equal(holds[te])


func test_the_gait_ramps_and_brakes() -> void:
	var v: float = 0.0
	var x: float = 0.0
	var acc: float = 6.5 / 10.0
	var t_top: int = -1
	for t: int in range(1, 200):
		v = RimefangR46.r50_gait_speed(v, 600.0 - x, 6.5, acc)
		x += v
		if t_top < 0 and v >= 6.5 - 0.001:
			t_top = t
		assert_float(x).override_failure_message("overshoot at %d: %.2f" % [t, x]).is_less_equal(600.0 + 0.001)
		if absf(600.0 - x) < 1.0 and absf(v) <= acc:
			break
	assert_int(t_top).override_failure_message("top speed at tick %d" % t_top).is_between(8, 12)
	assert_float(absf(600.0 - x)).is_less(1.0)
	var v2: float = RimefangR46.r50_gait_speed(6.5, -300.0, 6.5, acc)
	assert_float(v2).override_failure_message("a turn brakes first").is_between(0.0, 6.5 - acc)


func test_the_stride_by_distance_shows_every_drawing() -> void:
	var seen: Dictionary = {}
	var d: float = 0.0
	for t: int in 24:
		seen[RimefangR46.r50_stride_tick(d, 156.0, 24)] = true
		d += 6.5
	assert_int(seen.size()).is_equal(24)


func test_the_ball_bounces_are_where_it_lands() -> void:
	var lands: Array[float] = R49Moves.r50_ball_lands(300.0, 7.0, 300.0, 900.0, 40, 3)
	var x: float = 300.0
	var vx: float = 7.0
	for h: int in 3:
		for t: int in 40:
			var nx: float = x + vx
			if nx <= 300.0 or nx >= 900.0:
				nx = clampf(nx, 300.0, 900.0)
				vx = -vx
			x = nx
		assert_float(lands[h]).is_equal_approx(x, 0.001)
	assert_float(lands[1]).override_failure_message("the second bounce comes back off the end").is_less(900.0)


func test_lane_r_clips_coil_and_flight() -> void:
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	RimefangClips.clear_cache()
	var a: Dictionary = RimefangClips.clip(&"pounce")
	if not (a.get("keys", {}) is Dictionary and (a["keys"] as Dictionary).has("coil")):
		return  # lane R's re-baked pounce is not in this tree
	var coil: Array[int] = []
	for v: Variant in ((a["keys"] as Dictionary)["coil"] as Array):
		coil.append(int(v))  # JSON numbers are floats
	for tf: int in [48, 43, 38]:
		var held: int = 0
		for t: int in range(0, tf + 1):
			if coil.has(RimefangR46.r50_coil_frame_t(a, t, tf, 0.5)):
				held += 1
		assert_int(held).override_failure_message("R's coil held %d of %d" % [held, tf]).is_greater_equal(maxi(16, ceili(0.45 * float(tf))))
	var fl: Dictionary = RimefangClips.clip(&"flight")
	if fl.is_empty():
		return
	var seq: Array[int] = []
	for t2: int in range(0, 46):
		seq.append(RimefangR46.r50_flight_index(fl, t2, 45))
	assert_array(seq.slice(0, 3)).override_failure_message("the launch: %s" % str(seq.slice(0, 6))).is_equal([0, 1, 2])
	assert_bool(seq.has(13)).override_failure_message("the squash (keys.land) is the landing's, not the flight's").is_false()
	assert_int(seq[45]).is_equal(12)
