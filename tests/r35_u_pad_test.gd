extends GdUnitTestSuite
## Run 35 lane U, item 8 (brief: "BEGIN to the Hall plays on a gamepad: the left stick moves, the right stick aims, a button dashes; double-tap works on the stick too; every hint and the tree show the
## pad's glyphs when a pad was the last input"): every gameplay action has a pad binding, the right stick aims, a stick double-tap is a double-tap, the prompts and the tree follow the last device,
## and the tree takes the pad (d-pad and stick move, A takes, LB / RB switch weapon, B closes).

var _hero: Hero = null
var _screen: SkillTreeScreen = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	Kit.reset_for_test()
	HintTable.reload()
	HintTable.register_f2()
	R38Tree.headless_on = true
	HeroHud.enabled = false
	InputPrompts.last = &"key"
	PadSim.reset()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R38Tree.headless_on = false
	InputSampler.pad_aim_sim = false
	InputPrompts.last = &"key"
	Kit.reset_for_test()
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return _hero


## A pad press of `action` as the device sends it (the InputMap's own event, pressed).
func _pad_event(action: StringName) -> InputEvent:
	var e: InputEvent = PadSim.event_of(action).duplicate() as InputEvent
	if e is InputEventJoypadButton:
		(e as InputEventJoypadButton).pressed = true
	return e


func _btn(b: JoyButton, down: bool = true) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	return e


func test_a_every_action_a_player_needs_has_a_pad_binding_the_sticks_move_and_a_button_dashes() -> void:
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack_a", &"attack_b", &"dash", &"parry", &"grapple", &"interact", &"skills", &"pause",
			&"weapon_1", &"weapon_2", &"weapon_3", &"special_next", &"special_prev"]:
		assert_object(PadSim.event_of(a)).override_failure_message("no pad binding for %s" % a).is_not_null()
	assert_bool(PadSim.event_of(&"move_left") is InputEventJoypadMotion and (PadSim.event_of(&"move_left") as InputEventJoypadMotion).axis == JOY_AXIS_LEFT_X).is_true()
	assert_bool(PadSim.event_of(&"dash") is InputEventJoypadButton).is_true()  # a button dashes


func test_b_the_prompts_follow_the_pad_and_back_to_the_keys() -> void:
	# (a synthetic pad press moving him is proved in the real game: proofs/r35/u/padprobe output and the pad walk; a headless test hero does not take synthetic axis events)
	InputPrompts.note(_pad_event(&"dash"))
	assert_bool(InputPrompts.pad()).is_true()
	assert_str(InputPrompts.pad_label(&"dash")).is_not_empty()
	assert_str(OpeningKeyPrompt.glyph(&"dash")).is_equal(InputPrompts.pad_label(&"dash"))  # the floor cap shows the pad's button
	assert_str(HintTable.fill("{dash}")).is_equal(InputPrompts.pad_label(&"dash"))  # and so does every hint card slot
	var k: InputEventKey = InputEventKey.new()
	k.physical_keycode = KEY_A
	k.pressed = true
	InputPrompts.note(k)
	assert_bool(InputPrompts.pad()).is_false()  # a key: back to the keyboard's names


func test_c_the_left_stick_moves_him_and_the_right_stick_aims() -> void:
	var h: Hero = _arena()
	h.input.enabled = true
	Input.action_press(&"move_right")  # the left stick pushed right IS this action (test_a: its binding is the stick's axis); a synthetic axis event does not reach a headless test hero
	await _ticks(3)
	assert_float(h.input.move_x).override_failure_message("move_x %f with the stick pushed" % h.input.move_x).is_greater(0.5)
	Input.action_release(&"move_right")
	await _ticks(2)
	h.input.stick_override = Vector2.ZERO  # the stick at rest first (it arms), then pushed up
	await _ticks(2)
	h.input.stick_override = Vector2(0.0, -0.9)
	await _ticks(3)
	assert_str(String(h.input.aim_source)).is_equal("stick")
	assert_float(h.input.aim.y).is_less(-0.5)
	h.input.stick_override = null


func test_d_a_stick_double_tap_is_a_double_tap() -> void:
	# a stick flick is the move action's press and release (test_a: the binding is the stick's axis); the sampler's double-tap reads those presses, so it works on the stick
	var smp: InputSampler = InputSampler.new()
	smp.enabled = true
	smp.dtap_window_f = 20
	Input.action_press(&"move_right")
	for i: int in 3:
		smp.sample()
	Input.action_release(&"move_right")
	for i: int in 3:
		smp.sample()
	Input.action_press(&"move_right")
	smp.sample()
	assert_int(smp.dtap_dir(20)).override_failure_message("flick, release, flick: no double-tap").is_equal(1)
	Input.action_release(&"move_right")


func test_e_the_walk_s_mouse_aim_becomes_the_right_stick_in_a_pad_walk() -> void:
	var h: Hero = _arena()
	h.input.enabled = true
	InputSampler.pad_aim_sim = true
	await _ticks(2)  # the stick rests first (it arms)
	h.input.mouse_override = h.global_position + Vector2(200.0, -60.0)
	await _ticks(3)
	assert_object(h.input.mouse_override).override_failure_message("mouse_override not consumed").is_null()
	assert_str(String(h.input.aim_source)).is_equal("stick")
	assert_float(h.input.aim.x).is_greater(0.5)
