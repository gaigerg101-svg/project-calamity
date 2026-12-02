extends GdUnitTestSuite
## Day 01 interface for builder 3: Hero.free_move() (one tick of run / air / jump control during an attack whose move_mode is
## "free", with no state change) and Hero.lock_facing(on) (input never flips facing during one swing).
## The hero's own physics tick is switched off here and a stand-in "attack tick" is run by hand on every physics frame:
## state stays &"attack", free_move() sets the velocity, the hero's _move() and _post_move() apply it (what Hero._tick does
## after combat.tick()). Input comes from Input.action_press, so InputSampler sees real presses.

var _hero: Hero


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null


func _arena(preset: String) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), preset)
	return _hero


## Runs `n` stand-in attack ticks. `press` = {frame: [action, ...]} pressed on that frame, `release` the same for releases.
func _attack_ticks(n: int, press: Dictionary = {}, release: Dictionary = {}, lock: bool = false) -> Array[Dictionary]:
	var h: Hero = _hero
	h.set_physics_process(false)
	var rows: Array[Dictionary] = []
	for i: int in n:
		await get_tree().physics_frame
		for a: StringName in (press.get(i, []) as Array):
			Input.action_press(a)
		for a: StringName in (release.get(i, []) as Array):
			Input.action_release(a)
		h.tick += 1
		h.input.sample()
		if h.state != &"attack":
			h.set_state(&"attack")
		if lock and not h.facing_locked:
			h.lock_facing(true)
		h.free_move()
		h._move()
		h._post_move()
		rows.append(h.log_state())
	return rows


func _settle() -> void:
	for i: int in 3:
		await get_tree().physics_frame


func test_free_move_runs_at_the_preset_rates_and_never_leaves_the_attack_state() -> void:
	_arena("crisp")
	await _settle()
	var rows: Array[Dictionary] = await _attack_ticks(20, {0: [&"move_right"]})
	for r: Dictionary in rows:
		assert_str(String(r["state"])).is_equal("attack")
	# Run 12 A1 (accel lock changed, GG 10 Nov): a 60 px/s kick, then +25.7 px/s a tick: 240 on the 8th tick (Run 11: 80, 160, 240)
	assert_float(float(rows[0]["vx"])).is_equal_approx(60.0, 0.01)
	assert_float(float(rows[6]["vx"])).is_less(240.0)
	assert_float(float(rows[7]["vx"])).is_equal_approx(240.0, 0.01)
	assert_float(float(rows[19]["vx"])).is_equal_approx(240.0, 0.01)
	assert_float(float(rows[19]["x"])).is_greater(60.0)


func test_free_move_jump_rises_like_a_normal_jump_and_keeps_the_attack_state() -> void:
	_arena("crisp")
	await _settle()
	var y0: float = _hero.global_position.y
	var rows: Array[Dictionary] = await _attack_ticks(60, {0: [&"jump"]})
	var apex: float = 0.0
	for r: Dictionary in rows:
		assert_str(String(r["state"])).is_equal("attack")
		apex = maxf(apex, y0 - float(r["y"]))
	assert_float(float(rows[0]["vy"])).is_less(0.0)
	# Crisp full hop apex = 1.6667 bodies = 80 px (held all the way)
	assert_float(apex).is_between(78.0, 82.0)
	assert_bool(bool(rows[59]["floor"])).is_true()


func test_free_move_air_drift_and_the_jump_cut_work_mid_attack() -> void:
	_arena("crisp")
	await _settle()
	var y0: float = _hero.global_position.y
	# a tap (released on frame 6, past the short-hop grace): the 45 percent cut makes it much lower than the full 80 px
	var rows: Array[Dictionary] = await _attack_ticks(50, {0: [&"jump", &"move_left"]}, {6: [&"jump"]})
	var apex: float = 0.0
	for r: Dictionary in rows:
		apex = maxf(apex, y0 - float(r["y"]))
	assert_float(apex).is_less(60.0)
	assert_float(float(rows[10]["vx"])).is_less(-200.0)  # air drift to the left


func test_lock_facing_keeps_the_facing_while_running_backwards_then_frees_it() -> void:
	_arena("crisp")
	await _settle()
	_hero.facing = 1
	var rows: Array[Dictionary] = await _attack_ticks(10, {0: [&"move_left"]}, {}, true)
	for r: Dictionary in rows:
		assert_int(int(r["facing"])).is_equal(1)
	assert_float(float(rows[9]["vx"])).is_less(-200.0)  # it still runs backwards
	# freed: the next free_move tick faces the stick
	_hero.lock_facing(false)
	var rows2: Array[Dictionary] = await _attack_ticks(1)
	assert_int(int(rows2[0]["facing"])).is_equal(-1)


func test_lock_facing_also_holds_in_the_air() -> void:
	_arena("crisp")
	await _settle()
	_hero.facing = 1
	var rows: Array[Dictionary] = await _attack_ticks(20, {0: [&"jump"], 3: [&"move_left"]}, {}, true)
	for r: Dictionary in rows:
		assert_int(int(r["facing"])).is_equal(1)
	assert_float(float(rows[19]["vx"])).is_less(-100.0)


func test_the_lock_is_freed_by_end_attack_and_by_any_tick_outside_the_attack() -> void:
	_arena("crisp")
	await _settle()
	_hero.lock_facing(true)
	_hero.end_attack()
	assert_bool(_hero.facing_locked).is_false()
	_hero.lock_facing(true)
	assert_str(String(_hero.state)).is_not_equal("attack")
	await _settle()  # real hero ticks in idle
	assert_bool(_hero.facing_locked).is_false()


func test_face_input_reads_the_stick_even_while_locked() -> void:
	_arena("crisp")
	await _settle()
	_hero.facing = 1
	_hero.lock_facing(true)
	Input.action_press(&"move_left")
	_hero.input.sample()
	_hero.face_input()
	assert_int(_hero.facing).is_equal(-1)


func test_free_move_bleeds_a_dash_speed_into_the_run_instead_of_sliding() -> void:
	_arena("crisp")
	await _settle()
	_hero.velocity.x = 840.0  # a dash slash entry speed
	var rows: Array[Dictionary] = await _attack_ticks(12, {0: [&"move_right"]})
	# Crisp friction 4800 = 80 px/s per tick: 840 -> 240 in 8 ticks
	assert_float(float(rows[7]["vx"])).is_equal_approx(240.0, 0.01)
	assert_float(float(rows[11]["vx"])).is_equal_approx(240.0, 0.01)
	# no input: friction to a stop
	_hero.velocity.x = 840.0
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	var rows2: Array[Dictionary] = await _attack_ticks(12)
	assert_float(float(rows2[10]["vx"])).is_equal_approx(0.0, 0.01)


# ------------------------------------------------------------------ Day 01 wave-close review fix: Classic (the default)
## Builder 3 calls free_move() on the DEFAULT preset, Classic: its sustained rise, no-cut release, slow ramp and air brake.
func _steps_y(rows: Array[Dictionary], y0: float) -> Array[float]:
	var out: Array[float] = []
	var prev: float = y0
	for r: Dictionary in rows:
		out.append(float(r["y"]) - prev)
		prev = float(r["y"])
	return out


func test_classic_jump_mid_attack_rises_5_px_a_frame_for_14_rows_to_a_96_to_99_px_apex() -> void:
	_arena("classic")
	await _settle()
	var y0: float = _hero.global_position.y
	var rows: Array[Dictionary] = await _attack_ticks(70, {0: [&"jump"]})
	var steps: Array[float] = _steps_y(rows, y0)
	var apex: float = 0.0
	for r: Dictionary in rows:
		assert_str(String(r["state"])).is_equal("attack")
		apex = maxf(apex, y0 - float(r["y"]))
	# row 0 also takes the hero off the floor snap (0.075 px), so the rows are compared within 0.08 px
	for i: int in 14:
		assert_float(steps[i]).override_failure_message("row %d rose %.3f px (%s)" % [i, steps[i], steps.slice(0, 16)]).is_equal_approx(-5.0, 0.08)
	for i: int in range(1, 14):
		assert_float(steps[i]).is_equal_approx(-5.0, 0.001)  # exactly 5.000 px/f in the air
	assert_float(steps[14]).is_greater(-4.9)  # the rise ends after 14 rows
	assert_float(apex).is_between(96.0, 99.5)


func test_classic_releasing_jump_mid_attack_ends_the_rise_with_no_cut() -> void:
	_arena("classic")
	await _settle()
	var y0: float = _hero.global_position.y
	var rows: Array[Dictionary] = await _attack_ticks(30, {0: [&"jump"]}, {8: [&"jump"]})
	var steps: Array[float] = _steps_y(rows, y0)
	var first_slow: int = -1
	for i: int in steps.size():
		if absf(steps[i] + 5.0) > 0.08:
			first_slow = i
			break
	assert_int(first_slow).override_failure_message("steps %s" % [steps.slice(0, 14)]).is_between(8, 9)
	# no cut: the next row keeps the rise minus one frame of gravity (about 0.4 px/f), not a sudden halving
	assert_float(steps[first_slow]).override_failure_message("after the release %.3f" % steps[first_slow]).is_between(-4.75, -4.45)


func test_classic_run_ramps_to_3_px_a_frame_in_36_to_39_frames_in_the_attack_state() -> void:
	_arena("classic")
	await _settle()
	var rows: Array[Dictionary] = await _attack_ticks(50, {0: [&"move_right"]})
	var reach: int = -1
	for i: int in rows.size():
		assert_str(String(rows[i]["state"])).is_equal("attack")
		if reach < 0 and absf(float(rows[i]["vx"]) - 180.0) < 0.01:
			reach = i
	assert_int(reach + 1).override_failure_message("reached 180 px/s on frame %d" % (reach + 1)).is_between(36, 39)
	assert_float(float(rows[49]["vx"])).is_equal_approx(180.0, 0.01)


func test_classic_lock_facing_holds_through_an_air_turn() -> void:
	_arena("classic")
	await _settle()
	_hero.facing = 1
	var rows: Array[Dictionary] = await _attack_ticks(24, {0: [&"jump", &"move_right"], 10: [&"move_left"]}, {10: [&"move_right"]}, true)
	for r: Dictionary in rows:
		assert_int(int(r["facing"])).is_equal(1)
	assert_float(float(rows[9]["vx"])).is_greater(0.0)
	assert_float(float(rows[23]["vx"])).is_less(-40.0)  # the 3.5 x air brake turned the drift round within the swing


func test_classic_free_move_bleeds_a_dash_speed_at_the_friction_rate() -> void:
	_arena("classic")
	await _settle()
	_hero.velocity.x = 840.0
	var rows: Array[Dictionary] = await _attack_ticks(60, {0: [&"move_right"]})
	var fr: float = _hero.tuning.ground_friction_px_s2 / 60.0  # Classic 720 px/s^2 = 12 px/s a tick (the slow accel is 4.9)
	assert_float(float(rows[0]["vx"])).is_equal_approx(840.0 - fr, 0.01)  # overspeed_bleed: friction rate, not the slow accel
	assert_float(float(rows[29]["vx"])).is_equal_approx(840.0 - 30.0 * fr, 0.01)
	assert_float(float(rows[59]["vx"])).is_equal_approx(180.0, 0.01)
