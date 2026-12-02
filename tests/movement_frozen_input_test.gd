extends GdUnitTestSuite
## Night 01 E2 carry-over: InputSampler records presses on EVERY physics frame, also the frames the hero's tick is skipped by hit-stop,
## so a jump or dash tap made inside a freeze is handed out on the first unfrozen tick instead of being lost.

var _hero: Hero


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	for a: StringName in [&"jump", &"dash", &"attack_a", &"move_right", &"grapple"]:
		Input.action_release(a)


func test_a_tap_made_inside_a_freeze_is_kept_for_the_first_unfrozen_tick() -> void:
	var s: InputSampler = InputSampler.new()
	s.sample()
	# three frozen frames: the jump goes down and comes back up before the freeze ends
	Input.action_press(&"jump")
	s.sample_frozen()
	Input.action_release(&"jump")
	s.sample_frozen()
	s.sample_frozen()
	s.sample()
	assert_bool(s.pressed(&"jump")).override_failure_message("the tap was lost").is_true()
	assert_bool(s.buffered(&"jump", 6)).is_true()
	assert_bool(s.held(&"jump")).is_false()  # it is already up again
	assert_int(s.frozen_presses).is_equal(1)
	assert_int(s.frozen_frames).is_equal(3)
	# the control, the old behaviour: a sampler that never polled the frozen frames sees nothing
	var old: InputSampler = InputSampler.new()
	old.sample()
	Input.action_press(&"jump")
	Input.action_release(&"jump")
	old.sample()
	assert_bool(old.pressed(&"jump")).is_false()
	assert_bool(old.buffered(&"jump", 6)).is_false()


func test_a_press_that_stays_down_through_the_freeze_is_one_press_not_two() -> void:
	var s: InputSampler = InputSampler.new()
	s.sample()
	Input.action_press(&"jump")
	s.sample_frozen()
	s.sample_frozen()
	s.sample()
	assert_bool(s.pressed(&"jump")).is_true()
	assert_bool(s.held(&"jump")).is_true()
	assert_int(s.frozen_presses).is_equal(0)  # the ordinary edge on sample() saw it too: nothing was "kept", nothing doubled
	s.sample()
	assert_bool(s.pressed(&"jump")).is_false()  # no second press on the next tick
	Input.action_release(&"jump")
	s.sample()
	assert_bool(s.released(&"jump")).is_true()


func test_a_dash_button_tap_inside_a_freeze_still_asks_for_a_dash() -> void:
	var s: InputSampler = InputSampler.new()
	s.sample()
	Input.action_press(&"dash")
	s.sample_frozen()
	Input.action_release(&"dash")
	s.sample_frozen()
	s.sample()
	assert_int(s.dash_request(6, 1)).override_failure_message("the dash tap was lost").is_equal(1)
	s.consume_dash()
	assert_int(s.dash_request(6, 1)).is_equal(0)
	# a direction pressed in the freeze and let go is one press (two taps inside ONE freeze count as one: a freeze is at most 30 frames)
	Input.action_press(&"move_right")
	s.sample_frozen()
	Input.action_release(&"move_right")
	s.sample()
	assert_bool(s.pressed(&"move_right")).is_true()


func test_no_presses_are_kept_while_the_input_is_locked() -> void:
	var s: InputSampler = InputSampler.new()
	s.sample()
	s.set_lock(&"menu", true)
	Input.action_press(&"jump")
	s.sample_frozen()
	Input.action_release(&"jump")
	s.sample()
	s.set_lock(&"menu", false)
	s.sample()
	assert_bool(s.buffered(&"jump", 6)).is_false()
	assert_int(s.frozen_frames).is_equal(0)


func test_the_hero_jumps_on_the_first_unfrozen_tick_after_a_tap_in_the_freeze() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	await get_tree().physics_frame
	_hero.add_hitstop(15)  # the hero's tick is skipped for 15 physics frames
	# the jump is tapped on tape frames 3-5: wholly inside the freeze
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(40, {"jump": [[3, 5]]}))
	var up: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return float(r["vy"]) < -100.0)
	assert_int(up).override_failure_message("the jump tapped in the freeze never happened").is_greater(0)
	assert_int(up).override_failure_message("rises on row %d, the freeze ends on row 15" % up).is_between(14, 17)
	assert_str(String(rows[up]["state"])).is_equal("air")
	for i: int in range(0, 10):
		assert_float(float(rows[i]["y"])).is_equal(MoveKit.FLOOR_Y)  # frozen: nothing moved
	assert_bool(_hero.input.frozen_presses >= 1).is_true()


func test_the_same_tap_without_a_freeze_jumps_at_once() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(40, {"jump": [[3, 5]]}))
	var up: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return float(r["vy"]) < -100.0)
	assert_int(up).is_between(2, 5)
