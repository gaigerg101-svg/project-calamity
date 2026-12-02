extends GdUnitTestSuite
## Run 21 lane B (P4): the hand catch's close-up sits in the opening's new storm sky, and the hand never holds one drawing > 12 ticks.


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_the_catch_has_the_new_sky_and_no_hold() -> void:
	var s: HandCatchShot = HandCatchShot.show_shot(get_tree(), &"hand_catch", 132)
	await get_tree().physics_frame
	assert_str(s._open_sky.resource_path).is_equal(HandCatchShot.OPEN_SKY_R21)
	var last: int = -1
	var run: int = 0
	var worst: int = 0
	var worst_at: int = 0
	var ticks: int = 0
	while is_instance_valid(s) and ticks < 400:
		await get_tree().physics_frame
		ticks += 1
		if not is_instance_valid(s):
			break
		if s.draw_id == last and s.t > HandCatchShot.CLOSE_FROM:
			run += 1
		else:
			run = 1
			last = s.draw_id
		if s.t >= HandCatchShot.CLOSE_FROM and run > worst:  # the fist (the brief); the open hand waits for him while he falls into it
			worst = run
			worst_at = s.t
	print("R21B CATCH: longest hold of one hand drawing %d ticks (at t%d), shot %d ticks" % [worst, worst_at, ticks])
	assert_int(worst).is_less_equal(12)

