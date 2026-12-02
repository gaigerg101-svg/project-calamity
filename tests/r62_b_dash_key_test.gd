extends GdUnitTestSuite
## Run 62 lane B (FEEL > R62 DASH KEY ONLY, R62Scope.dash_key()): ON, two quick presses of a direction never dash (a person's two-tap correction
## dashed 20 of 20 hops: tools/r62b/dtap_probe.gd); the dash key (Left Shift / L / the pad's button) dashes exactly as before, same speed, same
## length. OFF (pinned too): today, R35's double tap dashes. Pins: R62 DASH KEY ONLY on both sides, R35 DASH ON (the shipped default).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Kit.reset_for_test()
	F2Tunables.set_value(&"r64_polish", false)  # R64K: FEEL > R64 POLISH (P6: the tight double-tap) pinned OFF: this suite proves the Run 35 / Run 62 rules
	Kit.register_f2()
	R34Feel.register_f2()  # registers FEEL > R35 DASH too
	R62Scope.register_f2()
	F2Tunables.set_value(R35Move.DASH_ROW, true)


func after_test() -> void:
	for a: StringName in [&"dash", &"move_left", &"move_right", &"jump"]:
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


func _stand(row_on: bool) -> void:
	F2Tunables.set_value(R62Scope.ROW_DASH_KEY, row_on)
	Kit.force_active = 1
	Kit.unlock(&"dash")
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(70)  # a dash charge is back after 1.0 s


## Two presses of RIGHT (`hold` ticks down, `gap` ticks up, down again); returns {dash ticks in the next 12, top |vx|}.
func _two_taps(hold: int, gap: int) -> Dictionary:
	Input.action_press(&"move_right")
	await _wait(hold)
	Input.action_release(&"move_right")
	await _wait(gap)
	Input.action_press(&"move_right")
	var dashing: int = 0
	var top: float = 0.0
	for i: int in 12:
		await _wait(1)
		dashing += 1 if _hero.state == &"dash" else 0
		top = maxf(top, absf(_hero.velocity.x))
	Input.action_release(&"move_right")
	return {"dash": dashing, "top": top}


## One press of the dash key; returns {dash ticks, top |vx|, px travelled}.
func _dash_key() -> Dictionary:
	var x0: float = _hero.global_position.x
	Input.action_press(&"dash")
	var dashing: int = 0
	var top: float = 0.0
	for i: int in 20:
		await _wait(1)
		if i == 1:
			Input.action_release(&"dash")
		dashing += 1 if _hero.state == &"dash" else 0
		top = maxf(top, absf(_hero.velocity.x))
	return {"dash": dashing, "top": top, "px": snappedf(absf(_hero.global_position.x - x0), 0.1)}


func test_on_two_quick_presses_never_dash_on_the_ground() -> void:
	await _stand(true)
	for g: int in [6, 10, 14]:
		var r: Dictionary = await _two_taps(3, g)
		assert_int(int(r["dash"])).override_failure_message("ON: two taps %d ticks apart dashed: %s" % [g, str(r)]).is_equal(0)
		await _wait(70)


func test_on_two_quick_presses_never_dash_in_the_air() -> void:
	await _stand(true)
	Input.action_press(&"jump")
	await _wait(3)
	var r: Dictionary = await _two_taps(3, 8)
	Input.action_release(&"jump")
	assert_int(int(r["dash"])).override_failure_message("ON: an air two-tap dashed: %s" % str(r)).is_equal(0)


func test_off_two_quick_presses_dash_as_today() -> void:
	await _stand(false)
	var r: Dictionary = await _two_taps(3, 8)
	assert_int(int(r["dash"])).override_failure_message("OFF: today's double tap must dash: %s" % str(r)).is_greater(0)


func test_the_dash_key_is_the_same_dash_on_and_off() -> void:
	await _stand(false)
	var off: Dictionary = await _dash_key()
	MoveKit.drop(_hero)
	await _wait(2)
	await _stand(true)
	var on: Dictionary = await _dash_key()
	assert_int(int(off["dash"])).override_failure_message("OFF: the key did not dash: %s" % str(off)).is_greater(0)
	assert_int(int(on["dash"])).override_failure_message("ON vs OFF dash ticks: %s vs %s" % [str(on), str(off)]).is_equal(int(off["dash"]))
	assert_float(float(on["top"])).override_failure_message("ON vs OFF dash speed: %s vs %s" % [str(on), str(off)]).is_equal_approx(float(off["top"]), 0.5)
	assert_float(float(on["px"])).override_failure_message("ON vs OFF dash length: %s vs %s" % [str(on), str(off)]).is_equal_approx(float(off["px"]), 0.5)
