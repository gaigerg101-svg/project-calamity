extends GdUnitTestSuite
## Run 51 lane R (T's ask: his strings skid + turn before a tell, the hand-over grew 18 -> 30 ticks): with R51 TRANSITIONS ON the turn-around is 9 ticks
## (Run 50's own turn sampled every 1.5 of its units), its flip on drawing 4 (the tuck), the turn clip read by RimefangR46.r50_turn_draw / r51_turn_first.
## OFF: Run 50's 14-tick turn.


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func test_the_turn_is_9_ticks_with_the_row_on() -> void:
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"turn")
	assert_int(int(c["total"])).is_equal(9)
	assert_int(R46Look.ev_of(c, "tell_end", -1)).is_equal(4)  # the flip
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)
	RimefangClips.clear_cache()
	assert_int(int(RimefangClips.clip(&"turn")["total"])).is_equal(14)
