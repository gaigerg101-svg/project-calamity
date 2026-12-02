extends GdUnitTestSuite
## Run 31 lane S (GG decision 1): walk first, then run, in BEGIN's story and the Forest. Real hero (Crisp) on MoveKit tapes.
## Row i of a log is the hero after tick i; a press on tape frame i is seen by tick i.

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	WalkFirst.force = 1
	WalkFirst.leave()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	WalkFirst.force = -1
	WalkFirst.leave()
	F2Tunables.end_test()


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return _hero


func _play(length: int, holds: Dictionary) -> Array[Dictionary]:
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds))


func _max_vx(rows: Array[Dictionary], a: int, b: int) -> float:
	var m: float = 0.0
	for i: int in range(a, mini(b, rows.size())):
		m = maxf(m, absf(float(rows[i]["vx"])))
	return m


func test_a_tap_walks() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(40, {"move_right": [[10, 16]]})
	assert_float(_max_vx(rows, 10, 40)).is_less_equal(120.5)
	assert_float(_max_vx(rows, 10, 40)).is_greater(30.0)


func test_a_short_hold_walks() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(50, {"move_right": [[10, 32]]})  # 22 ticks = 0.37 s
	assert_float(_max_vx(rows, 10, 50)).is_less_equal(120.5)
	assert_float(float(rows[30]["vx"])).is_equal_approx(120.0, 0.5)


func test_runs_after_the_hold_and_reaches_210() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(90, {"move_right": [[10, 90]]})
	assert_float(float(rows[10 + 22]["vx"])).is_less_equal(120.5)  # 0.37 s: still the walk
	assert_float(float(rows[10 + 27]["vx"])).is_greater(120.5)  # 0.45 s: the ramp has begun
	assert_float(float(rows[10 + 45]["vx"])).is_equal_approx(210.0, 0.5)  # 0.75 s: the full walk-first run
	assert_float(_max_vx(rows, 10, 90)).is_less_equal(210.5)  # no sprint, never Run 30's 240


func test_release_drops_back_to_walk() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(140, {"move_right": [[10, 70], [90, 140]]})
	assert_float(float(rows[69]["vx"])).is_equal_approx(210.0, 0.5)
	assert_float(_max_vx(rows, 95, 112)).is_less_equal(120.5)  # pressed again after 20 ticks off: a walk


func test_a_quick_turn_keeps_the_run() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(120, {"move_right": [[10, 70]], "move_left": [[74, 120]]})  # 4 ticks off, then left
	assert_float(float(rows[69]["vx"])).is_equal_approx(210.0, 0.5)
	assert_float(float(rows[100]["vx"])).is_equal_approx(-210.0, 0.5)


func test_out_of_scope_is_run30() -> void:
	WalkFirst.force = 0
	_arena()
	var rows: Array[Dictionary] = await _play(40, {"move_right": [[10, 40]]})
	assert_float(float(rows[30]["vx"])).is_equal(240.0)


func test_row_off_is_run30_even_in_the_story() -> void:
	WalkFirst.force = -1
	WalkFirst.begin()
	WalkFirst.register_f2()
	F2Tunables.set_value(WalkFirst.F2_ROW, false)
	assert_bool(WalkFirst.scope()).is_false()


func test_scope_is_the_story_and_the_forest_only() -> void:
	WalkFirst.force = -1
	WalkFirst.register_f2()
	F2Tunables.set_value(WalkFirst.F2_ROW, true)  # OFF by default since GG 18 Nov; the scope is tested with it ON
	WalkFirst.begin()
	var was_active: bool = Chain.active
	var was_where: StringName = Chain.where
	Chain.active = true
	for w: StringName in [&"story", &"opening", &"forest"]:
		Chain.where = w
		assert_bool(WalkFirst.scope()).is_true()
	for w2: StringName in [&"finale", &"room", &""]:
		Chain.where = w2
		assert_bool(WalkFirst.scope()).is_false()
	WalkFirst.leave()
	Chain.where = &"forest"
	assert_bool(WalkFirst.scope()).is_false()  # THE HALL / TRIALS: no story run
	Chain.active = was_active
	Chain.where = was_where


func test_factor_numbers() -> void:
	assert_float(WalkFirst.factor(0.39, 0.4, 0.2)).is_equal(0.0)
	assert_float(WalkFirst.factor(0.5, 0.4, 0.2)).is_equal_approx(0.5, 0.001)
	assert_float(WalkFirst.factor(0.7, 0.4, 0.2)).is_equal(1.0)


## The lead, Build 1 (the Forest's climb stuck): walk first is ground-only; a standing jump crosses what it crossed in Run 30.
func test_a_standing_jump_reaches_as_far_as_run30() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(70, {"move_right": [[10, 70]], "jump": [[10, 24]]})
	var land: int = MoveKit.first(rows, 14, func(r: Dictionary) -> bool: return r["floor"])
	var d_wf: float = float(rows[land]["x"]) - float(rows[9]["x"])
	after_test()
	before_test()
	WalkFirst.force = 0
	_arena()
	var rows2: Array[Dictionary] = await _play(70, {"move_right": [[10, 70]], "jump": [[10, 24]]})
	var land2: int = MoveKit.first(rows2, 14, func(r: Dictionary) -> bool: return r["floor"])
	var d_30: float = float(rows2[land2]["x"]) - float(rows2[9]["x"])
	assert_float(d_wf).override_failure_message("walk first %.0f px vs Run 30 %.0f px" % [d_wf, d_30]).is_greater_equal(d_30 - 4.0)
