extends GdUnitTestSuite
## Run 09 B2: Terraria-style wing flight with the Seraph Wings. Jump, double jump and keep Jump held: once the double jump's rise is spent
## the wings lift him for flight_time (0.6 s = 36 ticks, +-1), then he glides while Jump is held (free: no mana), and the flight refills
## on landing. Each wing beat sheds at most 2 feathers, none while gliding, every feather gone within 0.4 s. Numbers printed for the report.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	R34Feel.register_f2()
	F2Tunables.set_value(WingFlightFx.ROW, false)  # Run 35: this suite pins Run 34's wings (the shed feathers); tests/r35_m_wings_test.gd pins R35 WINGS
	F2Tunables.set_value(R36Kit.WINGS_ROW, false)  # Run 36 K: and Run 35's beat count (R36 WINGS OFF); tests/r36_k_kit_test.gd pins the redrawn wing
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
	Loadout.reset_to_defaults()  # Run 09 (lead): every suite that equips gear leaves Loadout and Inventory as it found them
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _fly(wings: bool) -> Array[Dictionary]:
	Loadout.test_mode = true
	if wings:
		Inventory.buy(&"seraph_wings")
		assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	return await MoveKit.play(get_tree(), MoveKit.tape(220, {"jump": [[10, 14], [24, 200]]}, {"preset": "crisp"}))


func test_the_wings_lift_him_for_flight_time_then_he_glides_free() -> void:
	var shed0: int = WingFeather.shed_total
	var rows: Array[Dictionary] = await _fly(true)
	var fly: int = 0
	var first_fly: int = -1
	var last_fly: int = -1
	var glide_after: int = 0
	for i: int in rows.size():
		if bool(rows[i].get("fly", false)):
			fly += 1
			if first_fly < 0:
				first_fly = i
			last_fly = i
	assert_int(int(rows[rows.size() - 1].get("dj", 0))).override_failure_message("no double jump").is_greater_equal(1)
	var want: int = roundi(_hero.tuning.wing_flight_s * 60.0)
	assert_int(fly).override_failure_message("wing rise %d ticks, want %d +-1" % [fly, want]).is_between(want - 1, want + 1)
	assert_int(last_fly - first_fly + 1).is_equal(fly)  # one unbroken rise
	# the rise eases in to wing_rise_px_s over wing_rise_ease_f ticks, then holds it
	var curve: Array[int] = []
	for i: int in range(first_fly, mini(first_fly + _hero.tuning.wing_rise_ease_f + 4, rows.size())):
		curve.append(roundi(float(rows[i]["vy"])))
	print("R9B2 rise curve (vy px/s per tick from the first wing tick): %s" % str(curve))
	var vy: float = float(rows[first_fly + _hero.tuning.wing_rise_ease_f + 2]["vy"])
	assert_float(vy).is_equal_approx(-_hero.tuning.wing_rise_px_s, 1.0)
	assert_bool(curve[0] > curve[curve.size() - 1]).override_failure_message("no ease-in: %s" % str(curve)).is_true()
	var shed: int = WingFeather.shed_total - shed0
	var flaps: int = 0
	for l: Variant in _hero.visual.gear_debug()["layers"] as Array:
		if String((l as Dictionary)["id"]) == "seraph_wings":
			flaps = int((l as Dictionary)["flaps"])
	print("R9B2 flight: rise %d ticks (want %d), first fly tick %d; beats %d, feathers %d (%.2f per beat, %.1f per second of flight)" % [fly, want, first_fly, flaps, shed, float(shed) / float(maxi(1, flaps)), float(shed) / (float(fly) / 60.0)])
	assert_int(flaps).is_greater_equal(fly / _hero.tuning.wing_beat_f)  # the wings beat all the time he climbs
	assert_int(shed).is_less_equal((flaps + 1) / 2)  # one feather every 2 beats


func test_holding_jump_after_the_first_jump_flies_without_a_double_jump() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(160, {"jump": [[10, 150]]}, {"preset": "crisp"}))
	var fly: int = 0
	for r: Dictionary in rows:
		if bool(r.get("fly", false)):
			fly += 1
	print("R9B2 one held jump: %d wing ticks, %d double jumps" % [fly, int(rows[rows.size() - 1].get("dj", 0))])
	assert_int(int(rows[rows.size() - 1].get("dj", 0))).is_equal(0)
	assert_int(fly).is_between(roundi(_hero.tuning.wing_flight_s * 60.0) - 1, roundi(_hero.tuning.wing_flight_s * 60.0) + 1)


func test_the_wing_glide_costs_no_mana_and_the_flight_refills_on_landing() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	Inventory.equip(&"seraph_wings")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for _i: int in 3:
		await get_tree().physics_frame
	assert_float(_hero.flight_left).is_equal_approx(_hero.tuning.wing_flight_s, 0.001)
	_hero.global_position.y -= 600.0
	_hero.air_jumps_left = 0
	_hero.flight_left = 0.0
	var mana0: float = _hero.combat.mana
	Input.action_press(&"jump")
	var glide: int = 0
	for _i: int in 150:
		await get_tree().physics_frame
		if _hero.is_gliding():
			glide += 1
	Input.action_release(&"jump")
	assert_int(glide).is_greater(30)
	assert_float(_hero.combat.mana).is_greater_equal(mana0 - 0.001)
	for _i: int in 240:
		await get_tree().physics_frame
		if _hero.is_on_floor():
			break
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(_hero.flight_left).is_equal_approx(_hero.tuning.wing_flight_s, 0.001)


func test_feathers_are_gone_within_0_4_s_and_none_while_gliding() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	Inventory.equip(&"seraph_wings")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 600.0), "crisp")
	await get_tree().physics_frame
	Events.hero_jumped.emit(_hero.global_position, &"double")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(WingFeather.alive).is_between(1, 2)
	for _i: int in WingFeather.LIFE_TICKS + 1:
		await get_tree().physics_frame
	assert_int(WingFeather.alive).is_equal(0)
	var shed0: int = WingFeather.shed_total
	_hero.air_jumps_left = 0
	_hero.flight_left = 0.0
	Input.action_press(&"jump")
	for _i: int in 40:
		await get_tree().physics_frame
	assert_bool(_hero.is_gliding()).is_true()
	assert_int(WingFeather.shed_total - shed0).override_failure_message("feathers while gliding").is_equal(0)


func test_without_wings_there_is_no_flight() -> void:
	var rows: Array[Dictionary] = await _fly(false)
	for r: Dictionary in rows:
		assert_bool(bool(r.get("fly", false))).is_false()
