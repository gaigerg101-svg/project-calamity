extends GdUnitTestSuite
## Run 09 B4 (GG: "NOT SUPER FAST please, just a little bit"): holding Down after the top of a jump falls a little faster: Crisp gravity x1.2
## and top fall speed x1.15, easing in over 6 ticks. Measured: the ticks to fall 96 px from the apex, with and without Down (printed for the
## report); the F2 row OFF gives back the Run 08 fast fall. Down while gliding stops the glide.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()  # Run 09 (lead): every suite that equips gear leaves Loadout and Inventory as it found them
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


## Ticks to fall 96 px from rest (the apex), Down held or not.
func _fall96(down: bool) -> int:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 400.0), "crisp")
	await get_tree().physics_frame
	_hero.velocity = Vector2.ZERO
	var y0: float = _hero.global_position.y
	if down:
		Input.action_press(&"move_down")
	var n: int = 0
	while _hero.global_position.y - y0 < 96.0 and n < 120:
		await get_tree().physics_frame
		n += 1
	Input.action_release(&"move_down")
	MoveKit.drop(_hero)
	_hero = null
	await get_tree().physics_frame
	return n


func test_down_after_the_apex_falls_a_little_faster() -> void:
	var plain: int = await _fall96(false)
	var fast: int = await _fall96(true)
	var gain: float = 1.0 - float(fast) / float(plain)
	F2Tunables.set_value(&"r9b_gentle_ff", false)
	var old: int = await _fall96(true)
	print("R9B4 fall 96 px from the apex: plain %d ticks, gentle fast fall %d ticks (%.1f%% faster), Run 08 fast fall %d ticks (%.1f%% faster)" % [
		plain, fast, gain * 100.0, old, (1.0 - float(old) / float(plain)) * 100.0])
	assert_float(gain).override_failure_message("fast fall %.1f%% faster" % (gain * 100.0)).is_greater(0.0)
	assert_float(gain).is_less_equal(0.20)
	assert_int(old).is_less_equal(fast)


func test_the_fast_fall_eases_in_over_6_ticks() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 400.0), "crisp")
	await get_tree().physics_frame
	Input.action_press(&"move_down")
	var shares: Array[float] = []
	for _i: int in 12:
		await get_tree().physics_frame
		shares.append(_hero.fast_fall_share())
	var first: int = shares.find(1.0)
	var start: int = -1
	for i: int in shares.size():
		if shares[i] > 0.0:
			start = i
			break
	assert_int(start).is_greater_equal(0)
	assert_int(first - start + 1).is_equal(_hero.tuning.fast_fall_ease_f)


func test_down_while_gliding_stops_the_glide() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 600.0), "crisp")
	Loadout.set_value(&"accessory:0", &"seraph_wings")
	await get_tree().physics_frame
	_hero.air_jumps_left = 0
	_hero.flight_left = 0.0
	Input.action_press(&"jump")
	for _i: int in 150:
		await get_tree().physics_frame
		if _hero.is_gliding():
			break
	assert_bool(_hero.is_gliding()).is_true()
	Input.action_press(&"move_down")
	for _i: int in 6:
		await get_tree().physics_frame
	assert_bool(_hero.is_gliding()).is_false()
	assert_bool(_hero.fast_falling).is_true()
