extends GdUnitTestSuite
## Run 41 B: the Wasteland's two F2 rows exist and are OFF by default (OFF = Run 40's route and Run 31's four rooms exactly), the pass only takes the route when its row is ON, and a death
## in the rebuilt place sends him to the last checkpoint (never out of the area).


func before_test() -> void:
	F2Tunables.clear_for_test()
	WastelandRoom.register_f2()
	F2Tunables.set_value(WastelandRoom.HARD_ROW, false)  # Run 44 D: this suite pins Run 43's place41 (R44 HARD WASTELAND is ON by default since Run 44)
	WastelandPass.reset_for_test()
	ForestRoute.scene_handler = Callable()


func after_test() -> void:
	ForestRoute.scene_handler = Callable()
	WastelandPass.reset_for_test()
	F2Tunables.end_test()


func test_both_rows_are_on_by_default_since_run_42_and_off_is_run_40s_route() -> void:
	assert_bool(F2Tunables.get_b(WastelandPass.ROW, false)).is_true()  # Run 42 (the lead 12:25): the Wasteland is in the route (E's W4 = 1.67)
	assert_bool(F2Tunables.get_b(WastelandRoom.REBUILT_ROW, false)).is_true()
	assert_bool(WastelandPass.on()).is_true()
	assert_bool(WastelandRoom.rebuilt_on()).is_true()
	F2Tunables.set_value(WastelandPass.ROW, false)
	F2Tunables.set_value(WastelandRoom.REBUILT_ROW, false)
	assert_bool(WastelandPass.on()).is_false()
	assert_bool(WastelandRoom.rebuilt_on()).is_false()


func test_take_does_nothing_when_off_and_goes_to_the_place_when_on() -> void:
	var seen: Array[String] = []
	ForestRoute.scene_handler = func(p: String) -> void: seen.append(p)
	F2Tunables.set_value(WastelandPass.ROW, false)
	assert_bool(WastelandPass.take(null)).is_false()
	assert_int(seen.size()).is_equal(0)
	F2Tunables.set_value(WastelandPass.ROW, true)
	assert_bool(WastelandPass.on()).is_true()
	assert_bool(WastelandPass.take(null)).is_true()
	assert_array(WastelandPass.log).contains_exactly(["enter"])
	assert_array(seen).contains_exactly([WastelandRoom.PLACE_SCENE])
	assert_bool(WastelandPass.passed).is_true()
	# the second call (the card's join_done coming back round) is let through once
	assert_bool(WastelandPass.take(null)).is_false()
	assert_bool(WastelandPass.passed).is_false()
