extends GdUnitTestSuite
## Run 51 lane R (the brief's leftover: the tail sweep's rise): with R51 TRANSITIONS ON n_tail's rise is drawn on every tick from tick 1 (re-timed at an
## even speed by tools/r51r/tail51.py: the largest part move 3-7.7 px a tick, Run 50 6.4-10.0), one drawing more (54, one sheet row); the tell, strike and
## recover lengths, the snap's tick (the hot cue) and the coil key's tick are Run 50's. OFF: Run 50's clip (the rest drawing held 2 ticks, 53 drawings).


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _clip(on: bool) -> Dictionary:
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, on)
	RimefangClips.clear_cache()
	return RimefangClips.clip(&"n_tail")


func _start(c: Dictionary, idx: int) -> int:
	var holds: PackedInt32Array = c["holds"] as PackedInt32Array
	var t: int = 0
	for i: int in idx:
		t += holds[i]
	return t


func _seg_sums(c: Dictionary) -> Array[int]:
	var holds: PackedInt32Array = c["holds"] as PackedInt32Array
	var te: int = R46Look.ev_of(c, "tell_end", -1)
	var so: int = R46Look.ev_of(c, "strike_off", -1)
	var out: Array[int] = [0, 0, 0]
	for i: int in holds.size():
		out[0 if i < te else (1 if i < so else 2)] += holds[i]
	return out


func test_the_rise_is_on_every_tick_with_the_row_on_and_keeps_run_50s_timing() -> void:
	var off: Dictionary = _clip(false)
	assert_bool(off.is_empty()).is_false()
	assert_int(int(off["frames"])).is_equal(53)
	assert_int((off["holds"] as PackedInt32Array)[0]).override_failure_message("Run 50 holds the rest drawing 2 ticks").is_equal(2)
	var off_sums: Array[int] = _seg_sums(off)
	var off_hot: int = _start(off, int((off["keys"] as Dictionary)["hot"]))
	var off_hit: int = _start(off, int((off["keys"] as Dictionary)["hit"]))
	var on: Dictionary = _clip(true)
	assert_bool(bool(on.get("r51", false))).override_failure_message("served from assets/bosses/rimefang_r51").is_true()
	assert_int(int(on["frames"])).is_equal(54)
	var holds: PackedInt32Array = on["holds"] as PackedInt32Array
	for i: int in 27:  # the rest drawing, the 23-drawing rise and the 3-drawing snap: one tick each
		assert_int(holds[i]).override_failure_message("drawing %d held %d" % [i, holds[i]]).is_equal(1)
	assert_array(_seg_sums(on)).is_equal(off_sums)  # tell 60, strike 14, recover 30
	assert_int(_start(on, int((on["keys"] as Dictionary)["hot"]))).override_failure_message("the hot cue's tick").is_equal(off_hot)
	assert_int(_start(on, int((on["keys"] as Dictionary)["hit"]))).override_failure_message("the hit's tick").is_equal(off_hit)


func test_no_n_tail_while_new_attacks_is_off() -> void:
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, false)
	assert_bool(_clip(true).is_empty()).override_failure_message("the re-bake keeps lane N's gate (r50_n_tail_test)").is_true()
