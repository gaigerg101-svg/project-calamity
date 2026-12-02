extends GdUnitTestSuite
## Run 39 lane U (item 3): the Run 36 found gear on the book. A GEAR page (the sixth, after OTHER) holds the seven pieces R36Tree's gear row had (coat, gale boots, ember and anchor greaves, veilwalkers, seraph wings,
## grave lantern): FOUND like a power (owned when it is in his bag, everything in test mode, never bought, no price), each its own picture and its own clip, drawn inside the page, none on another. No new gear.

var _hero: Hero = null
var _screen: SkillTreeScreen = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	R38Nodes.save_path = "user://tests/r39_u_gear_nodes.cfg"
	Kit.reset_for_test()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	R38Nodes.register_f2()  # pins go AFTER clear_for_test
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
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _open() -> R38TreeFace:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen._tree as R38TreeFace


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


const WEARS: Dictionary[StringName, StringName] = {&"coat": &"academy_robes", &"gale": &"gale_boots", &"ember": &"ember_greaves", &"anchor": &"anchor_greaves", &"veil": &"veilwalkers", &"wings": &"seraph_wings", &"lantern": &"grave_lantern"}


func test_a_the_gear_page_has_the_seven_run36_pieces_each_its_own_icon_and_clip() -> void:
	var keys: Array[StringName] = R38Tree.keys(&"gear")
	assert_int(keys.size()).is_equal(7)
	var icons: Dictionary = {}
	for k: StringName in keys:
		var n: Dictionary = R38Tree.node(k)
		assert_str(String(n["kind"])).override_failure_message("%s is a found piece" % k).is_equal("found")
		assert_int(R38Tree.cost(k)).override_failure_message("%s has a price" % k).is_equal(0)
		assert_str(String(R38Tree.gear_item(k))).override_failure_message("%s names its gear row (Run 48 W: Enter wears / takes it off, tests/r48_w_wings_tab_test)" % k).is_not_empty()
		var path: String = String(n["icon_path"])
		assert_bool(ResourceLoader.exists(path)).override_failure_message("%s: no icon %s" % [k, path]).is_true()
		var h: int = hash((load(path) as Texture2D).get_image().get_data())
		assert_bool(icons.has(h)).override_failure_message("%s shares a picture with %s" % [k, icons.get(h, "")]).is_false()
		icons[h] = k
		assert_bool(R36Tree.clip_info(R38Tree.r36_key(k)).is_empty()).override_failure_message("%s has no clip" % k).is_false()
		assert_int(R36Tree.count_words(String(n["line"]))).is_between(1, 12)
		assert_str(String(n["prev"])).override_failure_message("%s hangs off another piece (the panel's NEEDS row read a node that is not there)" % k).is_equal("")
		assert_str(R38Tree.needs_text(k)).is_equal("")
		assert_str(R38Tree.opens_text(k)).is_equal("")


func test_b_owned_when_in_the_bag_locked_when_not_and_everything_in_test_mode() -> void:
	Loadout.test_mode = false
	Inventory.reset_to_defaults()
	for id: StringName in WEARS:
		var k: StringName = R38Tree.key_of(&"gear", id)
		var want: StringName = &"owned" if Inventory.owns(WEARS[id]) else &"locked"
		assert_str(String(R38Tree.state(k))).override_failure_message("%s starts %s" % [id, want]).is_equal(String(want))
	assert_str(String(R38Tree.state(R38Tree.key_of(&"gear", &"wings")))).override_failure_message("wings are not his yet").is_equal("locked")
	Inventory.give(&"seraph_wings")
	assert_str(String(R38Tree.state(R38Tree.key_of(&"gear", &"wings")))).is_equal("owned")
	Loadout.test_mode = true
	for id2: StringName in WEARS:
		assert_str(String(R38Tree.state(R38Tree.key_of(&"gear", id2)))).is_equal("owned")


func test_c_the_face_turns_to_the_gear_page_and_draws_every_piece_inside_it() -> void:
	var face: R38TreeFace = _open()
	assert_object(face).is_not_null()
	face.set_page(&"other")
	assert_bool(face.handle(_key(KEY_E))).is_true()
	assert_str(String(face.page)).is_equal("gear")
	assert_bool(R38Tree.keys(&"gear").has(face.ckey)).override_failure_message("the cursor is on the page it turned to").is_true()
	assert_bool(face.handle(_key(KEY_E))).is_true()
	assert_str(String(face.page)).override_failure_message("E wraps to the sword").is_equal("ferrum")
	face.set_page(&"gear")
	var spots: Dictionary = {}
	for k: StringName in R38Tree.keys(&"gear"):
		var c: Vector2 = face.node_screen(k)
		assert_bool(R38TreeFace.PG.grow(-20.0).has_point(c)).override_failure_message("%s at %s is off the page" % [k, c]).is_true()
		assert_bool(spots.has(c)).override_failure_message("%s shares a place" % k).is_false()
		spots[c] = k
	for i: int in R38Tree.PAGES.size():  # six tabs fit above the Q / E mark, none on another
		assert_float(face.tab_rect(i).end.y).is_less(340.0)
		if i > 0:
			assert_float(face.tab_rect(i).position.y).is_greater_equal(face.tab_rect(i - 1).end.y)
