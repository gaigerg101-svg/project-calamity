extends GdUnitTestSuite
## Run 25 lane A (the gate: the Yard's altar frame took 2.4 s): the Anchor Greaves' dye baked every hero strip the moment they were put on
## (PaperDoll._apply_dyes, a cold cache). Chain.prebake_rewards_step bakes those strips ahead, one a call (the title's Preloader, the opening);
## after it returns false, putting the boots on bakes nothing new. Without it (a dye set never prebaked) the same equip bakes strips.

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	Inventory.reset_to_defaults()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Inventory.reset_to_defaults()
	Loadout.set_value("accessory:0", &"")
	Loadout.set_value("accessory:1", &"")
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_after_the_prebake_the_boots_bake_nothing_new() -> void:
	var steps: int = 0
	while Chain.prebake_rewards_step() and steps < 5000:
		steps += 1
	assert_bool(Chain.prebake_rewards_step()).is_false()
	print("R25A PREBAKE %d strips baked ahead" % steps)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	await get_tree().process_frame
	var before: int = PaperDoll.bakes
	var t0: int = Time.get_ticks_msec()
	Inventory.give(&"anchor_greaves")
	Inventory.equip(&"anchor_greaves")
	var ms: int = Time.get_ticks_msec() - t0
	await get_tree().physics_frame
	await get_tree().process_frame
	print("R25A PREBAKE equip: %d new bakes, %d ms %s" % [PaperDoll.bakes - before, ms, str(PaperDoll.baked_last.slice(maxi(0, PaperDoll.baked_last.size() - (PaperDoll.bakes - before))))])
	assert_str(String(Inventory.equipped_in(&"boots"))).is_equal("anchor_greaves")
	assert_int(PaperDoll.bakes - before).is_equal(0)


func test_a_dye_set_never_prebaked_bakes_on_equip() -> void:  # the old path, kept as the red side
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var pd: PaperDoll = (_hero.visual as HeroPLVisual).paper_doll if _hero.visual is HeroPLVisual else null
	assert_object(pd).is_not_null()
	var before: int = PaperDoll.bakes
	pd.set_looks([{"id": "x", "dye": {"boots": "ferrum@0-1"}, "glow": {}}])
	print("R25A PREBAKE a cold dye set: %d bakes" % (PaperDoll.bakes - before))
	assert_int(PaperDoll.bakes - before).is_greater(0)
