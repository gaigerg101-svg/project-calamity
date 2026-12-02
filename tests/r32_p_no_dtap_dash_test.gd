extends GdUnitTestSuite
## Run 32 P (F2 FEEL > R32 NO DOUBLE-TAP DASH): a person's quick re-tap of right (press 4 ticks, gap 5 ticks: 150 ms press-to-press, inside
## the 13-tick window) dashed him in BEGIN's story. ON: inside the gated story run only the dash button dashes. OFF = today (it dashes).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Kit.reset_for_test()
	Kit.register_f2()
	R35Move.register_f2()
	F2Tunables.set_value(R35Move.DASH_ROW, false)  # Run 35: this suite pins the R32 NO DOUBLE-TAP row's own rule (R35 DASH OFF = Run 34)


func after_test() -> void:
	for a: StringName in [&"move_right", &"dash"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## A BEGIN story hero who has earned the dash; returns the ticks spent dashing over the input.
func _run(row_on: bool, use_button: bool) -> int:
	F2Tunables.set_value(Kit.NO_DTAP_ROW, row_on)
	Kit.force_active = 1
	Kit.unlock(&"dash")
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(6)
	var dashing: int = 0
	if use_button:
		Input.action_press(&"dash")
		for i: int in 3:
			await _wait(1)
			dashing += 1 if _hero.state == &"dash" else 0
		Input.action_release(&"dash")
	else:
		Input.action_press(&"move_right")
		await _wait(4)
		Input.action_release(&"move_right")
		await _wait(5)
		Input.action_press(&"move_right")
	for i: int in 14:
		await _wait(1)
		dashing += 1 if _hero.state == &"dash" else 0
	Input.action_release(&"move_right")
	MoveKit.drop(_hero)
	_hero = null
	return dashing


func test_today_a_quick_retap_dashes() -> void:
	assert_int(await _run(false, false)).override_failure_message("OFF must be today: the re-tap dashes").is_greater(0)


func test_on_a_quick_retap_never_dashes_in_begin() -> void:
	assert_int(await _run(true, false)).override_failure_message("the re-tap dashed with the row ON").is_equal(0)


func test_on_the_dash_button_still_dashes() -> void:
	assert_int(await _run(true, true)).override_failure_message("the dash button stopped dashing").is_greater(0)


## Run 33 P: the row now covers every mode (Left Shift only); this case moved to tests/r33_p_dtap_everywhere_test.gd.
func _old_outside_begin_the_retap_still_dashes() -> void:
	F2Tunables.set_value(Kit.NO_DTAP_ROW, true)
	Kit.force_active = 0
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(6)
	Input.action_press(&"move_right")
	await _wait(4)
	Input.action_release(&"move_right")
	await _wait(5)
	Input.action_press(&"move_right")
	var dashing: int = 0
	for i: int in 14:
		await _wait(1)
		dashing += 1 if _hero.state == &"dash" else 0
	assert_int(dashing).override_failure_message("outside BEGIN the double-tap must stay").is_greater(0)
