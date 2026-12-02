extends GdUnitTestSuite
## Run 48 lane W (GG live, 24 Nov: "remove wings in this game, allow things to be equipped or unequipped in tab").
## a/b: F2 AIR > R48 NO WINGS (r48w_no_wings, default ON): ON = the hero's Seraph Wings are nowhere (no list, no Tab page, no gift, no equip, a save that
##      wore them loads with the slot empty, no flight / art / wing double jump); OFF = the wings as before.
## c/d: the Tab book's GEAR page: Enter, a click and the pad's A put a found item on or take it off (the slot is left empty), the plate and the WORN
##      mark say which, boots replace boots, an item not found yet stays off.

const SAVE: String = "user://tests/r48_w_loadout.cfg"

var _hero: Hero = null
var _screen: SkillTreeScreen = null
var _save0: String = ""


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()  # pins it OFF (the other suites test the wings); each test pins its own side below
	Loadout.reset_to_defaults()
	Loadout.persist = false
	_save0 = Loadout.save_path
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	R38Nodes.save_path = "user://tests/r48_w_nodes.cfg"
	Kit.reset_for_test()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	R38Nodes.register_f2()
	R48NoWings.register_f2()
	R38Tree.headless_on = true
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R38Tree.headless_on = false
	Kit.force_active = -1
	Kit.reset_for_test()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	HeroHud.enabled = true
	Loadout.save_path = _save0
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _pin(on: bool) -> void:
	F2Tunables.set_value(R48NoWings.ROW, on)


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func _click(at: Vector2) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	return e


func _pad_a() -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_A
	e.pressed = true
	return e


func _open() -> R38TreeFace:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen._tree as R38TreeFace


func test_a_no_wings_on_the_wings_are_nowhere_and_a_save_that_wore_them_loads_without() -> void:
	_pin(true)
	assert_bool(R48NoWings.on()).is_true()
	assert_bool(R38Tree.keys(&"gear").has(&"gear.wings")).override_failure_message("the Tab GEAR page still shows the wings").is_false()
	assert_int(R38Tree.keys(&"gear").size()).is_equal(6)
	assert_bool(R38Tree.keys(&"move").has(&"move.wings")).override_failure_message("the Tab MOVE page still shows the WINGS power").is_false()
	for r: Dictionary in Inventory.items():
		assert_str(str(r.get("id", ""))).override_failure_message("a list offers the wings").is_not_equal("seraph_wings")
	assert_bool(bool(Inventory.item(&"seraph_wings").get("hidden", false))).override_failure_message("the row is kept, read as hidden").is_true()
	assert_bool(Inventory.give(&"seraph_wings")).is_false()
	assert_bool(Inventory.buy(&"seraph_wings")).is_false()
	assert_bool(Inventory.equip(&"seraph_wings")).is_false()
	assert_bool(Loadout.is_hidden("accessory", &"seraph_wings")).is_true()
	for o: Variant in Loadout.options("accessories"):
		assert_str(str((o as Dictionary).get("id", ""))).is_not_equal("seraph_wings")
	# a save that wore them: the slot loads empty
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value(Loadout.SECTION, "accessories", ["seraph_wings", "storm_choker"])
	assert_int(cf.save(SAVE)).is_equal(OK)
	Loadout.save_path = SAVE
	assert_bool(Loadout.load_saved()).is_true()
	assert_str(String(Loadout.accessories()[0])).override_failure_message("the saved wings stayed in slot 1").is_equal("")
	assert_str(String(Loadout.accessories()[1])).is_equal("storm_choker")
	assert_bool(Loadout.has_accessory(&"seraph_wings")).is_false()
	# no flight, no wing double jump, no wing drawing, even with everything open and the old slot forced
	Loadout.test_mode = true
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.set_value("accessory:0", &"seraph_wings")
	assert_bool(_hero.wings_fly()).override_failure_message("he still flies").is_false()
	assert_bool(_hero.wears_wings()).is_false()
	assert_float(_hero.wing_flight_time()).is_equal(0.0)
	assert_bool(_hero.relics.has(&"sigh")).override_failure_message("the wings still give a double jump").is_false()
	for lk: Dictionary in Inventory.looks():
		assert_str(str(lk.get("id", ""))).is_not_equal("seraph_wings")


func test_b_no_wings_off_is_the_old_game_and_switching_on_takes_them_off() -> void:
	_pin(false)
	Loadout.test_mode = true
	assert_int(R38Tree.keys(&"gear").size()).is_equal(7)
	assert_bool(R38Tree.keys(&"move").has(&"move.wings")).is_true()
	assert_bool(Inventory.give(&"seraph_wings")).is_true()
	assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	assert_bool(_hero.wings_fly()).override_failure_message("OFF: the wings fly as before").is_true()
	assert_bool(Inventory.looks().any(func(lk: Dictionary) -> bool: return str(lk.get("id", "")) == "seraph_wings")).is_true()
	_pin(true)  # switched ON in play: they come off
	assert_bool(Inventory.wears(&"seraph_wings")).is_false()
	assert_bool(Inventory.equipped_in(&"acc1") == &"seraph_wings" or Inventory.equipped_in(&"acc2") == &"seraph_wings").is_false()
	assert_bool(_hero.wings_fly()).is_false()


func test_c_tab_gear_page_enter_click_and_pad_wear_and_take_off_every_found_item() -> void:
	_pin(true)
	Loadout.test_mode = false
	var face: R38TreeFace = _open()
	assert_object(face).is_not_null()
	face.set_page(&"gear")
	for k: StringName in R38Tree.keys(&"gear"):
		var gid: StringName = R38Tree.gear_item(k)
		assert_str(String(gid)).override_failure_message("%s names no gear row" % k).is_not_empty()
		Inventory.give(gid)
		if Inventory.wears(gid):
			Inventory.unwear(gid)  # (the coat starts on)
		var slot: String = str(Inventory.item(gid).get("slot", ""))
		face.ckey = k
		assert_str(face.gear_plate_label()).is_equal("WEAR")
		assert_bool(face.handle(_key(KEY_ENTER))).is_true()
		assert_bool(Inventory.wears(gid)).override_failure_message("Enter did not put %s on" % gid).is_true()
		assert_bool(R38Tree.worn(k)).is_true()
		assert_str(face.gear_plate_label()).override_failure_message("%s: the plate does not say it is on" % k).is_equal("TAKE OFF")
		var where: StringName = &""
		for s: StringName in [&"armor", &"boots", &"acc1", &"acc2", &"acc3"]:
			if Inventory.equipped_in(s) == gid:
				where = s
		assert_bool(where != &"" and (String(where) == slot or (slot == "acc" and String(where).begins_with("acc")))).override_failure_message("%s went to %s" % [gid, where]).is_true()
		face.handle(_key(KEY_ENTER))
		assert_bool(Inventory.wears(gid)).override_failure_message("Enter did not take %s off" % gid).is_false()
		assert_str(String(Inventory.equipped_in(where))).override_failure_message("taking %s off left %s full" % [gid, where]).is_equal("")
		assert_str(face.gear_plate_label()).is_equal("WEAR")
		face.handle(_click(face.node_screen(k)))
		assert_bool(Inventory.wears(gid)).override_failure_message("a click did not put %s on" % gid).is_true()
		face.handle(_pad_a())
		assert_bool(Inventory.wears(gid)).override_failure_message("the pad's A did not take %s off" % gid).is_false()


func test_d_boots_replace_boots_and_an_item_not_found_stays_off() -> void:
	_pin(true)
	Loadout.test_mode = false
	Inventory.give(&"gale_boots")
	Inventory.give(&"ember_greaves")
	assert_str(String(R38Tree.activate(&"gear.gale"))).is_equal("equipped")
	assert_str(String(R38Tree.activate(&"gear.ember"))).is_equal("equipped")
	assert_str(String(Inventory.equipped_in(&"boots"))).is_equal("ember_greaves")
	assert_bool(Inventory.wears(&"gale_boots")).is_false()
	assert_bool(Inventory.owns(&"anchor_greaves")).is_false()
	assert_str(String(R38Tree.activate(&"gear.anchor"))).is_equal("locked")
	assert_bool(Inventory.wears(&"anchor_greaves")).is_false()
	assert_str(String(R38Tree.activate(&"gear.coat"))).override_failure_message("the coat he starts in comes off").is_equal("unequipped")
	assert_str(String(Inventory.equipped_in(&"armor"))).is_equal("")
	assert_str(String(R38Tree.activate(&"gear.coat"))).is_equal("equipped")
