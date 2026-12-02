extends GdUnitTestSuite
## Run 09 (lane C's sound map, lane B's callers): fast_fall_land on a landing that followed a fast fall, on its tick +-1 (SoundCues.id_log).
## Run 10 (GG: "no sound effect for the wings", the greaves' sound "plays too much"): a wing flight plays no wing sound (the plain
## cloth landing stays), and greaves running plays the plain stone steps.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wear(id: StringName) -> void:
	Loadout.test_mode = true
	Inventory.buy(id)
	assert_bool(Inventory.equip(id)).is_true()


func _ticks_of(id: StringName, from: int) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in SoundCues.id_log:
		if StringName(String(e["id"])) == id and int(e["tick"]) >= from:
			out.append(int(e["tick"]))
	return out


func _landed_frame(n: int) -> int:
	var was_air: bool = false
	for _i: int in n:
		await get_tree().physics_frame
		if not _hero.is_on_floor():
			was_air = true
		elif was_air:
			return Engine.get_physics_frames()
	return -1


func test_wings_are_silent() -> void:
	_wear(&"seraph_wings")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var f0: int = Engine.get_physics_frames()
	Input.action_press(&"jump")
	for _i: int in 40:
		await get_tree().physics_frame
	Input.action_release(&"jump")
	assert_int(_hero.flight_sound_tick).override_failure_message("the flight never began").is_greater_equal(f0)
	var land: int = await _landed_frame(240)
	assert_int(land).is_greater(0)
	for id: StringName in [&"wing_flight", &"wing_land", &"wing_flap", &"acc_wings_flap"]:
		assert_array(_ticks_of(id, f0)).override_failure_message("%s played" % id).is_empty()
	var cl: Array[int] = _ticks_of(&"cloth_land", f0)
	print("R10 wings silent: flight began %d, landed %d, cloth_land %s" % [_hero.flight_sound_tick, land, str(cl)])
	assert_int(cl.size()).is_equal(1)


func test_greaves_run_on_plain_steps() -> void:
	_wear(&"ember_greaves")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var f0: int = Engine.get_physics_frames()
	Input.action_press(&"move_right")
	for _i: int in 50:
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	var gs: Array[int] = _ticks_of(&"greaves_step", f0)
	var st: Array[int] = _ticks_of(&"foot_stone", f0)
	print("R10 greaves_step on frames %s, foot_stone %s" % [str(gs), str(st)])
	assert_array(gs).is_empty()
	assert_int(st.size()).is_greater_equal(2)


func test_fast_fall_land_follows_a_fast_fall_only() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 200.0), "crisp")
	await get_tree().physics_frame
	var f0: int = Engine.get_physics_frames()
	Input.action_press(&"move_down")
	var land: int = await _landed_frame(200)
	Input.action_release(&"move_down")
	var ff: Array[int] = _ticks_of(&"fast_fall_land", f0)
	print("R9B7 fast fall landed on frame %d, fast_fall_land %s" % [land, str(ff)])
	assert_int(ff.size()).is_equal(1)
	assert_int(absi(ff[0] - land)).is_less_equal(1)
	# a plain jump and landing: none
	var f1: int = Engine.get_physics_frames()
	Input.action_press(&"jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"jump")
	await _landed_frame(120)
	assert_array(_ticks_of(&"fast_fall_land", f1)).is_empty()
