extends GdUnitTestSuite
## Run 33 P (the brief: double-tap dash off everywhere, Left Shift only): F2 FEEL > R32 NO DOUBLE-TAP DASH ON now holds outside BEGIN's
## story too (TRIALS, THE HALL, the lab); OFF = the re-tap dashes everywhere (as before).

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


## Outside BEGIN (Kit not active): a quick re-tap of right; returns the ticks spent dashing.
func _retap_outside_begin(row_on: bool) -> int:
	F2Tunables.set_value(Kit.NO_DTAP_ROW, row_on)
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
	Input.action_release(&"move_right")
	return dashing


func test_on_outside_begin_a_retap_never_dashes() -> void:
	assert_int(await _retap_outside_begin(true)).override_failure_message("the re-tap dashed outside BEGIN with the row ON").is_equal(0)


func test_off_outside_begin_a_retap_dashes_as_before() -> void:
	assert_int(await _retap_outside_begin(false)).override_failure_message("OFF must be as before: the re-tap dashes").is_greater(0)


func test_on_outside_begin_the_dash_button_still_dashes() -> void:
	F2Tunables.set_value(Kit.NO_DTAP_ROW, true)
	Kit.force_active = 0
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(6)
	Input.action_press(&"dash")
	var dashing: int = 0
	for i: int in 10:
		await _wait(1)
		dashing += 1 if _hero.state == &"dash" else 0
	Input.action_release(&"dash")
	assert_int(dashing).is_greater(0)
