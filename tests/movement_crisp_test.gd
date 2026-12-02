extends GdUnitTestSuite
## Crisp preset (night doc 6.2), measured from Bridge tape logs on the real hero.
## Row i of a log is the hero after tick i; a press on tape frame i is seen by tick i.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	F2Tunables.end_test()


func _arena(pos: Vector2 = Vector2(0, FLOOR_Y), preset: String = "crisp") -> Hero:
	_hero = MoveKit.arena(get_tree(), pos, preset)
	return _hero


func _play(length: int, holds: Dictionary) -> Array[Dictionary]:
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds))


func test_default_preset_is_crisp() -> void:
	_arena()
	await get_tree().physics_frame
	assert_str(_hero.preset_id).is_equal("crisp")
	assert_str(_hero.tuning.preset_name).is_equal("Crisp")


func test_jump_takes_off_on_the_press_tick() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(70, {"jump": [[10, 60]]})
	assert_int(MoveKit.count_state(rows, "jumpsquat")).is_equal(0)
	assert_bool(rows[9]["floor"]).is_true()
	assert_float(float(rows[10]["vy"])).is_less(-100.0)  # rising on the very tick of the press
	assert_bool(rows[11]["floor"]).is_false()  # airborne by the next tick


func test_landing_has_no_lag_and_any_input_acts() -> void:
	_arena(Vector2(0, FLOOR_Y - 120))
	var base: Array[Dictionary] = await _play(70, {"move_right": [[0, 70]]})
	var land: int = MoveKit.first(base, 1, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(land).is_greater(5)
	assert_int(MoveKit.count_state(base, "land")).is_equal(0)
	assert_str(String(base[land + 1]["state"])).is_equal("run")  # the held direction acts at once
	assert_float(float(base[land + 1]["vx"])).is_equal(240.0)  # and the air speed carried into the run
	after_test()
	# a jump pressed ON the landing tick takes off at once
	_arena(Vector2(0, FLOOR_Y - 120))
	var jr: Array[Dictionary] = await _play(70, {"jump": [[land, 60]]})
	assert_str(String(jr[land]["state"])).is_equal("air")
	assert_bool(jr[land + 1]["floor"]).is_false()
	after_test()
	# and so does a dash
	_arena(Vector2(0, FLOOR_Y - 120))
	var dr: Array[Dictionary] = await _play(70, {"dash": [[land, land + 2]]})
	assert_str(String(dr[land]["state"])).is_equal("dash")


func test_turnaround_is_instant_and_brakes_at_2x() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(80, {"move_right": [[10, 40]], "move_left": [[40, 80]]})
	assert_float(float(rows[39]["vx"])).is_equal(240.0)
	assert_int(int(rows[40]["facing"])).is_equal(-1)  # facing flips on the press tick
	var dv: float = float(rows[40]["vx"]) - float(rows[39]["vx"])
	assert_float(dv).is_equal_approx(-160.0, 0.5)  # 2 x the 80 px/s per tick accel
	var rev: int = MoveKit.first(rows, 40, func(r: Dictionary) -> bool: return float(r["vx"]) <= -239.9)
	assert_int(rev - 40 + 1).is_between(3, 5)  # Run 13 B (GG, 10-11 Nov: a turnaround is faster than a start, about 4 ticks; F1 turn_ticks, F2 MOVE > SNAP TURNAROUND). Run 12: 8-10


func test_rest_to_full_run_in_8_frames() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(60, {"move_right": [[10, 60]]})
	var full: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return float(r["vx"]) >= 239.99)
	assert_int(full - 10 + 1).is_equal(8)  # Run 12 A1 (accel lock changed: GG, 10 Nov; F2 MOVE > ACCEL BUILD-UP): was 3-4
	assert_str(String(rows[10]["state"])).is_equal("run")  # no run-start burst
	assert_int(MoveKit.count_state(rows, "run_start")).is_equal(0)
	assert_int(MoveKit.count_state(rows, "skid")).is_equal(0)


func test_stop_in_3_to_4_frames() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(70, {"move_right": [[10, 40]]})
	var stop: int = MoveKit.first(rows, 40, func(r: Dictionary) -> bool: return absf(float(r["vx"])) < 0.01)
	assert_int(stop - 40 + 1).is_between(3, 4)


func test_run_speed_is_exactly_4_px_per_frame_without_judder() -> void:
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: the sprint lifts it to 5 px/f after 0.8 s (tests/r12_a_movement_test.gd)
	_arena()
	var rows: Array[Dictionary] = await _play(130, {"move_right": [[10, 130]]})
	var lo: float = INF
	var hi: float = -INF
	for i: int in range(20, 128):
		var d: float = float(rows[i]["x"]) - float(rows[i - 1]["x"])
		lo = minf(lo, d)
		hi = maxf(hi, d)
	assert_float(lo).is_equal_approx(4.0, 0.002)
	assert_float(hi).is_equal_approx(4.0, 0.002)


func test_air_reversal_in_about_8_frames() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(70, {"jump": [[10, 60]], "move_right": [[10, 30]], "move_left": [[30, 70]]})
	assert_float(float(rows[29]["vx"])).is_equal(240.0)
	var rev: int = MoveKit.first(rows, 30, func(r: Dictionary) -> bool: return float(r["vx"]) <= -239.9)
	assert_bool(rows[rev]["floor"]).is_false()
	assert_int(rev - 30 + 1).is_between(7, 9)


func test_jump_keeps_the_demo2_airtime_and_height() -> void:
	var hero: Hero = _arena()
	var rows: Array[Dictionary] = await _play(120, {"jump": [[10, 90]]})
	var takeoff: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return not r["floor"])
	var landing: int = MoveKit.first(rows, takeoff, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(landing - takeoff).is_between(41, 43)
	var min_y: float = INF
	for r: Dictionary in rows:
		min_y = minf(min_y, float(r["y"]))
	var apex_bodies: float = (float(rows[takeoff - 1]["y"]) - min_y) / hero.tuning.body_px
	assert_float(apex_bodies).is_equal_approx(1.6666, 1.6666 * 0.02)


func test_momentum_preset_numbers() -> void:
	var hero: Hero = _arena(Vector2(0, FLOOR_Y), "momentum")
	var rows: Array[Dictionary] = await _play(140, {"move_right": [[10, 60]], "jump": [[80, 130]]})
	assert_str(hero.preset_id).is_equal("momentum")
	var full: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return float(r["vx"]) >= 299.99)
	assert_int(full - 10 + 1).is_between(7, 9)  # Run 12 A1: the 8-tick run-up (was 5-7)
	var stop: int = MoveKit.first(rows, 60, func(r: Dictionary) -> bool: return absf(float(r["vx"])) < 0.01)
	assert_int(stop - 60 + 1).is_between(10, 14)  # a touch of slide
	assert_float(float(rows[50]["x"]) - float(rows[49]["x"])).is_equal_approx(5.0, 0.002)  # 5 px/f, whole


func test_short_hop_and_the_jump_cut_still_work_without_a_jumpsquat() -> void:
	_arena()
	var tap: Array[Dictionary] = await _play(90, {"jump": [[10, 11]]})
	var up: int = MoveKit.first(tap, 10, func(r: Dictionary) -> bool: return not r["floor"])
	var down: int = MoveKit.first(tap, up, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(down - up).is_between(28, 32)  # a tap is the short hop
	after_test()
	_arena()
	var cut: Array[Dictionary] = await _play(90, {"jump": [[10, 20]]})
	var up2: int = MoveKit.first(cut, 10, func(r: Dictionary) -> bool: return not r["floor"])
	var down2: int = MoveKit.first(cut, up2, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(down2 - up2).is_between(down - up - 1, 38)  # let go after 10 f: between the short and the full hop

