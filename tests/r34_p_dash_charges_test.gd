extends GdUnitTestSuite
## Run 34 P item 1 (F2 FEEL > R34 DASH CHARGES; the class playtest: "the dash can be spammed"): two charges, one back every 1.0 s on the
## ground; in the air one dash per jump, back on landing only (a hit, a kill or a wall does not give it back). OFF = Run 33 exactly.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CYCLE: int = 26  ## a dash is 8 ticks + a 16-tick cooldown: the next tap after 26 ticks is the earliest a spammer can make

var _hero: Hero
var _rolls: int = 0


func _on_roll(_p: Vector2, _f: int) -> void:
	_rolls += 1


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Kit.reset_for_test()
	Kit.register_f2()
	Kit.force_active = 0  # outside BEGIN: every key owned
	R34Feel.register_f2()
	F2Tunables.set_value(R35Move.DASH_ROW, false)  # Run 35: this suite pins Run 34's rules (R35 DASH OFF); tests/r35_m_dash_test.gd pins the new ones
	F2Tunables.set_value(R36Kit.AIR_DASH_ROW, false)  # Run 36 K: and the breath that waits for the ground (R36 AIR DASH RECHARGE OFF); tests/r36_k_kit_test.gd pins the new rule
	_rolls = 0
	Events.hero_rolled.connect(_on_roll)


func after_test() -> void:
	if Events.hero_rolled.is_connected(_on_roll):
		Events.hero_rolled.disconnect(_on_roll)
	Input.action_release(&"dash")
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


func _tap() -> void:
	Input.action_press(&"dash")
	await _wait(1)
	Input.action_release(&"dash")


func _ground() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(8)


## Puts him high above the floor, falling, in the air state.
func _sky() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 3000.0), "crisp")
	await _wait(6)
	assert_str(String(_hero.state)).is_equal("air")


func test_the_third_dash_in_a_row_is_refused() -> void:
	await _ground()
	for i: int in 3:
		await _tap()
		if i == 2:
			break  # the third tap is at tick 52, before the first charge is back (60)
		await _wait(CYCLE - 1)
	assert_int(_rolls).override_failure_message("three taps %d ticks apart must give two dashes, not %d" % [CYCLE, _rolls]).is_equal(2)
	assert_int(_hero.dash_charges).is_equal(0)


func test_a_charge_comes_back_after_sixty_ticks_on_the_ground() -> void:
	await _ground()
	await _tap()
	await _wait(1)
	assert_int(_hero.dash_charges).is_equal(1)
	var spent_at: int = _hero.tick
	var waited: int = 0
	while _hero.dash_charges < 2 and waited < 200:
		await _wait(1)
		waited += 1
	assert_int(_hero.dash_charges).is_equal(2)
	var took: int = _hero.tick - spent_at
	assert_int(took).override_failure_message("a charge took %d ticks (want 60 +-3)" % took).is_between(57, 63)
	# and the refused-then-recharged hero dashes again
	await _tap()
	assert_int(_rolls).is_equal(2)


func test_in_the_air_one_dash_per_jump_back_on_landing() -> void:
	await _sky()
	await _tap()
	assert_int(_rolls).is_equal(1)
	assert_int(_hero.air_dashes_left).is_equal(0)
	assert_int(_hero.dash_charges).is_equal(1)
	await _wait(CYCLE)
	await _tap()
	assert_int(_rolls).override_failure_message("a second air dash in one jump must be refused").is_equal(1)
	# a landed blow, a kill and (by the same call) a wall give back no air dash
	_hero.refresh_on_hit()
	assert_int(_hero.air_dashes_left).override_failure_message("a hit refilled the air dash").is_equal(0)
	_hero.refill_dash()
	assert_int(_hero.air_dashes_left).override_failure_message("a kill refilled the air dash").is_equal(0)
	assert_int(_hero.dash_charges).override_failure_message("a kill gives one charge back").is_equal(2)
	# landing gives it back
	_hero.global_position = Vector2(0, FLOOR_Y - 4.0)
	_hero.velocity = Vector2.ZERO
	await _wait(20)
	assert_bool(_hero.is_on_floor()).is_true()
	assert_int(_hero.air_dashes_left).is_equal(1)


func test_the_count_waits_in_the_air() -> void:
	await _ground()
	await _tap()
	await _wait(2)
	assert_int(_hero.dash_charges).is_equal(1)
	_hero.global_position = Vector2(0, FLOOR_Y - 3000.0)
	_hero.velocity = Vector2.ZERO
	await _wait(80)  # more than a second in the air
	assert_bool(_hero.is_on_floor()).is_false()
	assert_int(_hero.dash_charges).override_failure_message("a charge came back in the air").is_equal(1)


func test_off_is_run_33_unlimited_ground_dashes_and_the_hit_refill() -> void:
	F2Tunables.set_value(R34Feel.DASH_ROW, false)
	await _ground()
	for i: int in 3:
		await _tap()
		await _wait(CYCLE - 1)
	assert_int(_rolls).override_failure_message("OFF: three dashes in a row as before").is_equal(3)
	_hero.air_dashes_left = 0
	_hero.refresh_on_hit()
	assert_int(_hero.air_dashes_left).override_failure_message("OFF: a hit refills the air dash as before").is_equal(_hero.tuning.dash_air_n)


func test_the_numbers_come_from_config() -> void:
	assert_int(R34Feel.dash_charges_max()).is_equal(2)
	assert_float(R34Feel.dash_recharge_s()).is_equal(1.0)
	assert_int(R34Feel.dash_recharge_ticks()).is_equal(60)
	assert_int(R34Feel.air_dashes_per_jump()).is_equal(1)
