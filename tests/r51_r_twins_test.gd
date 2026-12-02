extends GdUnitTestSuite
## Run 51 lane R item 3 (tempo twins): with R51 TRANSITIONS ON a move's middle and learned tempos read their own re-timed clip (slam_t1 / slam_t2,
## roar_t1 / roar_t2) through R46Look.a_clip and RimefangClips.resolve, and at its tempo's own ticks the game's segment stretch shows EVERY drawing
## of the tell (none skipped: the twin's holds sum to the tempo's ticks). Row OFF: Run 50's clip.

var _look: R46Look = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	RimefangClips.clear_cache()
	_look = R46Look.new()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func test_twins_follow_the_tempo() -> void:
	assert_str(RimefangClips.r51_twin("slam", 0)).is_equal("slam")
	assert_str(RimefangClips.r51_twin("slam", 1)).is_equal("slam_t2")  # R3: the middle tempo stretches the learned twin
	assert_str(RimefangClips.r51_twin("slam", 2)).is_equal("slam_t2")
	assert_str(RimefangClips.r51_twin("roar", 2)).is_equal("roar_t2")
	assert_str(RimefangClips.resolve("slam", 2, "idle")).is_equal("slam_t2")
	_look.r51_tempo = 2
	assert_str(String(_look.a_clip("slam")["id"])).is_equal("slam_t2")
	_look.r51_tempo = 0
	assert_str(String(_look.a_clip("slam")["id"])).is_equal("slam")
	assert_bool(bool(_look.a_clip("slam").get("r51", false))).is_true()  # tempo 0 reads rimefang_r51's re-bake on ones


func test_learned_tell_shows_every_drawing() -> void:
	for pair: Array in [["slam_t2", 24], ["roar_t2", 20]]:
		var c: Dictionary = RimefangClips.clip(StringName(String(pair[0])))
		assert_bool(c.is_empty()).override_failure_message(String(pair[0]) + " missing").is_false()
		var te: int = R46Look.ev_of(c, "tell_end", 0)
		var tot: int = 0
		var holds: PackedInt32Array = c["holds"]
		for i: int in te:
			tot += holds[i]
		# one drawing a tick: the twin's tell holds sum to the tempo's ticks (pick re-scales a caller's t-from-1 run so every one shows: the test below)
		assert_int(tot).override_failure_message(String(pair[0]) + ": tell ticks").is_equal(int(pair[1]))
		var seen: Dictionary = {}
		var ticks: int = int(pair[1])
		for t: int in range(1, ticks + 1):
			seen[_look._a_frame(c, &"tell", float(t) / float(ticks))] = true
		assert_int(seen.size()).override_failure_message(String(pair[0]) + ": drawings shown in the tell").is_greater_equal(te - 1)
		assert_bool(seen.has(te - 1)).is_true()


func test_row_off_is_run_50() -> void:
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)
	RimefangClips.clear_cache()
	assert_str(RimefangClips.r51_twin("slam", 2)).is_equal("slam")
	_look.r51_tempo = 2
	var c: Dictionary = _look.a_clip("slam")
	assert_str(String(c["id"])).is_equal("slam")
	assert_bool(bool(c.get("r51", false))).is_false()


func test_pick_shows_the_first_and_last_drawing_when_the_caller_counts_from_1() -> void:
	# the move's tell draws k = t / T with t = 1..T: row ON, the run is re-scaled so tick 1 shows drawing 0 and tick T the last, every drawing once
	_look.r51_tempo = 2
	var c: Dictionary = _look.a_clip("slam")
	var te: int = R46Look.ev_of(c, "tell_end", 0)
	var shown: Array[int] = []
	for t: int in range(1, 25):
		shown.append(int(_look.pick("slam", &"tell", float(t) / 24.0)["frame"]))
	assert_int(shown[0]).is_equal(0)
	assert_int(shown[shown.size() - 1]).is_equal(te - 1)
	var distinct: Dictionary = {}
	for f: int in shown:
		distinct[f] = true
	assert_int(distinct.size()).is_equal(te)
	# a caller counting from 0 is left alone
	var look2: R46Look = R46Look.new()
	look2.r51_tempo = 2
	assert_int(int(look2.pick("slam", &"tell", 0.0)["frame"])).is_equal(0)
	assert_int(int(look2.pick("slam", &"tell", 1.0 / 24.0)["frame"])).is_equal(int(_look._a_frame(c, &"tell", 1.0 / 24.0)))


func test_twin_loop_ranges_are_their_own_strike() -> void:
	# the roar's held peak and the stagger's sway loop their STRIKE drawings: a twin keeps that range on its own drawings (the base's [33, 50] on roar_t2's
	# 52 drawings looped strike and recover drawings: a 77 px pop at d50 -> d33)
	for id: String in ["roar", "roar_t2", "stagger"]:
		var c: Dictionary = RimefangClips.clip(StringName(id))
		assert_bool(c.is_empty()).override_failure_message(id + " missing").is_false()
		var hr: Array = c.get("hold", []) as Array
		assert_int(hr.size()).is_equal(2)
		assert_int(int(hr[0])).override_failure_message(id + " hold start").is_equal(R46Look.ev_of(c, "tell_end", -1))
		assert_int(int(hr[1])).override_failure_message(id + " hold end").is_equal(R46Look.ev_of(c, "strike_off", -1) - 1)
