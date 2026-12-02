extends GdUnitTestSuite
## Run 51 lane R (leftover: the ball's spin): with R51 TRANSITIONS ON the roll's looped spin (its "hold" range) is 48 drawings over its 52 ticks (one sheet
## row, R3), so R46Look.loop_frame turns the ball every tick or two; OFF it is Run 49's 22 drawings on 2-3 ticks.


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(&"r49_rig_anim", true)
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _spin(on: bool) -> Array[int]:
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, on)
	RimefangClips.clear_cache()
	var look: R46Look = R46Look.new()
	var out: Array[int] = []
	for t: int in 20:
		out.append(look.loop_frame("roll", t))
	return out


func test_spin_turns_every_tick() -> void:
	var c: Dictionary = RimefangClips.clip(&"roll")
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	RimefangClips.clear_cache()
	c = RimefangClips.clip(&"roll")
	assert_int(int(c["frames"])).is_equal(64)  # R3: one sheet row
	var hr: Array = c["hold"] as Array
	assert_int(int(hr[1]) - int(hr[0]) + 1).is_equal(48)
	var seq: Array[int] = _spin(true)
	var run: int = 1
	for i: int in range(1, seq.size()):
		assert_int(seq[i] - seq[i - 1]).override_failure_message("tick %d: %s" % [i, str(seq)]).is_between(0, 1)  # never a skipped drawing
		run = run + 1 if seq[i] == seq[i - 1] else 1
		assert_int(run).override_failure_message("held > 2 ticks: %s" % str(seq)).is_less_equal(2)


func test_row_off_is_run_49s_spin() -> void:
	var seq: Array[int] = _spin(false)
	var held: bool = false
	for i: int in range(1, seq.size()):
		held = held or seq[i] == seq[i - 1]
	assert_bool(held).override_failure_message("Run 49's spin holds its drawings 2-3 ticks").is_true()
