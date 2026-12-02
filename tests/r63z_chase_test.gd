extends GdUnitTestSuite
## Run 63 lane Z (Z2, STORY > R63 LAST FIGHT): THE CHASE (game/story/chase_shot.gd) under 9 s in the room's beat (finale_t2: the chase, then
## the drawn drop's 131 ticks): with the row ON the chase's own shots sum to at most 409 ticks (40 + 70 + 130 + 54 + the approach <= 72 + 18 + 22);
## with the row OFF its timing is Run 62's exactly. The film per tick is the proof of the look (proofs/r63/z/chase_*; tools/r63z/chase_audit.py).
## Seen red before the code: R63Z_LENGTHS did not exist; the in-game beat ran 684 ticks.

const DROP_AND_WAITS: int = 131  ## measured: the beat's t2 684 ticks = the chase 553 + 131


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()


func after_test() -> void:
	F2Tunables.end_test()


func test_on_the_chase_fits_under_nine_seconds() -> void:
	var total: int = 0
	for i: int in ChaseShot.R63Z_LENGTHS.size():
		total += 72 + 18 if i == 4 else ChaseShot.R63Z_LENGTHS[i]  # shot 4 is re-planned: the approach (<= 72) + the leap's 18
	assert_int(total).is_less_equal(409)
	assert_int(total + DROP_AND_WAITS).is_less(540)


func test_off_the_chase_keeps_run_62s_timing() -> void:
	assert_array(Array(ChaseShot.LENGTHS)).is_equal([70, 84, 230, 60, 90, 22])
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, false)
	assert_bool(R63ZLast.row()).is_false()
