extends GdUnitTestSuite
## Run 09 B3: Ember Greaves are on the sprite (the boots region dyed with the umbra ramp + a 1 px sole glow) and make him faster:
## top run speed x run_speed_mult (1.2) and ground acceleration x accel_mult (1.4) from data/gear.json. The heel trail is pick 15 at half
## size, at most 3 flames alive, and the violet run afterimages (RunTrail) stay off while the greaves burn. Numbers printed for the report.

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
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()  # Run 09 (lead): every suite that equips gear leaves Loadout and Inventory as it found them
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


## [top speed px/s, ticks from the press to 99% of it]
func _run(greaves: bool) -> Array:
	var tape: Dictionary = MoveKit.tape(80, {"move_right": [[10, 80]]}, {"preset": "crisp"})
	if greaves:
		Loadout.test_mode = true
		Inventory.buy(&"ember_greaves")
		assert_bool(Inventory.equip(&"ember_greaves")).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), tape)
	var top: float = 0.0
	for r: Dictionary in rows:
		top = maxf(top, absf(float(r["vx"])))
	var at: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return absf(float(r["vx"])) >= top * 0.99)
	var fx: AccessoryFx = _hero.find_child("AccessoryFx", true, false) as AccessoryFx
	var alive: int = fx.greaves_alive() if fx != null else 0
	var trail: Node = _hero.find_child("RunTrail", true, false)
	var fast: bool = trail != null and bool(trail.call(&"is_fast"))
	MoveKit.drop(_hero)
	_hero = null
	await get_tree().physics_frame
	return [top, at - 10, alive, fast]


func test_greaves_make_him_20_percent_faster_and_reach_it_sooner() -> void:
	F2Tunables.set_value(&"r10b_greaves", false)  # Run 10 B2: the build-up is new (tests/r10_b_test.gd); this pins the Run 09 path behind its OFF row
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: the sprint adds to both speeds after 0.8 s; this pins the boots' ratio
	var base: Array = await _run(false)
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	var with: Array = await _run(true)
	print("R9B3 run: without greaves top %.1f px/s in %d ticks; with greaves top %.1f px/s in %d ticks (x%.3f); flames alive %d; violet afterimages %s" % [
		float(base[0]), int(base[1]), float(with[0]), int(with[1]), float(with[0]) / float(base[0]), int(with[2]), str(with[3])])
	assert_float(float(with[0]) / float(base[0])).is_equal_approx(1.5, 0.01)  # Run 10 B2: data/gear.json run_speed_mult 1.2 -> 1.5
	assert_int(int(with[1])).is_less_equal(int(base[1]) + 6)  # Run 12 A1: the run-up is a fixed rate (25.7 px/s a tick), 360 needs 5 more ticks than 240. Run 10 B2: no +40% accel any more (the climb is the build-up); 360 needs 2 more ticks at the same accel
	assert_int(int(with[2])).is_between(1, AccessoryFx.GREAVES_MAX_ALIVE)
	assert_bool(bool(with[3])).override_failure_message("the violet run afterimages still show with the greaves").is_false()


func test_greaves_from_the_old_accessory_slot_count_too_and_dye_the_boots() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.test_mode = true
	Loadout.set_value(&"accessory:0", &"ember_greaves")
	await get_tree().physics_frame
	assert_float(_hero.combat.accessories.speed_mult()).is_equal_approx(1.5, 0.001)  # Run 10 B2: the top speed (built up by Greaves)
	assert_float(_hero.combat.accessories.accel_mult()).is_equal_approx(1.0, 0.001)  # Run 10 B2: the build-up replaces the +40% accel
	assert_str(String((_hero.visual.gear_debug()["dyes"] as Dictionary).get("boots", ""))).is_equal("soul_ink")  # Run 22 A (RETIRE_LIST R22-A3): the Ember Greaves are dyed off gold
	F2Tunables.set_value(&"r9b_greaves", false)
	assert_float(_hero.combat.accessories.speed_mult()).is_equal_approx(1.12, 0.001)
	assert_float(_hero.combat.accessories.accel_mult()).is_equal_approx(1.0, 0.001)
