extends GdUnitTestSuite
## Run 22 lane A (leftover, GG_WANTS B2: "some alternates replace the dash; the dash can become a teleport"): F2 FEEL > R22 DASH IS THE VEIL WARP. The warp exists (DashModes blink / WarpLook: Veil of the
## Hollow, the Loadout's dash mode); the row makes every dash that warp without the accessory. OFF (the default) = Run 21: the plain dash.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Loadout.test_mode = true
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	Input.action_release(&"dash")
	Input.action_release(&"move_right")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


## Dash once: [the mode of that dash, how far he went in 12 ticks (px), whether he was hidden at some tick].
func _dash(row: bool) -> Array:
	F2Tunables.set_value(&"r22a_veil_dash", row)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for _i: int in 20:
		await get_tree().physics_frame
	var x0: float = _hero.global_position.x
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	var hidden: bool = false
	var mode: StringName = &""
	for _t: int in 12:
		await get_tree().physics_frame
		Input.action_release(&"dash")
		hidden = hidden or not _hero.visible
		if _hero.dash_modes.mode != &"":
			mode = _hero.dash_modes.mode
	return [mode, _hero.global_position.x - x0, hidden]


func test_the_row_makes_the_dash_the_warp_and_off_is_the_plain_dash() -> void:
	var on: Array = await _dash(true)
	MoveKit.drop(_hero)
	_hero = null
	var off: Array = await _dash(false)
	print("R22A dash: row ON mode %s, %.0f px, hidden %s | OFF mode %s, %.0f px, hidden %s" % [on[0], on[1], on[2], off[0], off[1], off[2]])
	assert_str(String(on[0])).is_equal("blink")
	assert_bool(bool(on[2])).override_failure_message("a warp hides him for a few ticks").is_true()
	assert_str(String(off[0])).is_equal("dash")
	assert_bool(bool(off[2])).is_false()


func test_the_row_is_registered_off_by_default() -> void:
	HeroFeel.register_f2()
	assert_dict(F2Tunables.row(&"r22a_veil_dash")).is_not_empty()
	assert_bool(F2Tunables.get_b(&"r22a_veil_dash", true)).is_false()
