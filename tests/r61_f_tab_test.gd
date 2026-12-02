extends GdUnitTestSuite
## Run 61 F (N16 "upgrading in tab doenst work", N15 "greyed out in the tab and it should explain concise how and when you unlock them").
## Two defect fixes (no row): (1) in BEGIN's story a weapon tier is locked in TEST MODE too (the story's tier is always 1, so GG's saved test
## mode drew every tier CAN BUY and a buy set a tier nothing reads); (2) turning the book to a weapon's page never makes Loadout name a weapon
## his combat refused. Behind UI > R61 MENU (R61Scope.menu(), pinned ON and OFF): the one line under the page (why a node cannot be taken,
## where / when it opens) and the grey pages of the weapons he has not got.

var _purse_was: int = 0
var _weapon_was: String = ""
var _test_was: bool = false


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	R60Scope.register_f2()
	R61Scope.register_f2()
	F2Tunables.set_value(R60Scope.ROW_UPGRADES, true)
	_purse_was = Inventory.ichor()
	_weapon_was = String(Loadout.weapon)
	_test_was = Loadout.test_mode
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit._owned[&"tab"] = true
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	Loadout.test_mode = false


func after_test() -> void:
	Loadout.test_mode = _test_was
	Loadout.weapon = StringName(_weapon_was)
	Chain._set_purse(_purse_was)
	Kit._owned.erase(&"tab")
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	F2Tunables.end_test()


func _menu(on: bool) -> void:
	F2Tunables.set_value(R61Scope.ROW_MENU, on)
	assert_bool(R61Scope.menu()).is_equal(on)


func test_a_story_tier_is_locked_in_test_mode_too() -> void:
	for on: bool in [true, false]:  # a defect fix: the same with R61 MENU ON and OFF
		_menu(on)
		Loadout.test_mode = true
		var tier_was: float = F2Tunables.get_f(&"tier_ferrum", 1.0)
		assert_str(String(R35Tree.state(&"ferrum", &"t2"))).override_failure_message("a story tier drawn takeable in test mode").is_equal("locked")
		assert_str(String(R38Tree.state(R38Tree.key_of(&"ferrum", &"a8")))).is_equal("locked")
		assert_str(String(R35Tree.activate(&"ferrum", &"t2"))).is_equal("locked")
		assert_float(F2Tunables.get_f(&"tier_ferrum", 1.0)).is_equal(tier_was)  # nothing was set that the story never reads
		assert_str(String(R35Tree.state(&"ferrum", &"t1"))).is_equal("owned")
	Kit.force_active = 0  # outside the story test mode takes every tier, as before
	assert_str(String(R35Tree.state(&"ferrum", &"t2"))).is_not_equal("locked")


func test_the_bought_nodes_still_buy_in_the_story() -> void:
	_menu(false)
	Chain._set_purse(31)
	assert_str(String(R38Tree.activate(&"move.ledge"))).is_equal("bought")
	assert_int(Inventory.ichor()).is_equal(31 - R38Nodes.cost(&"ledge"))
	Loadout.test_mode = true
	assert_str(String(R38Tree.activate(&"other.well"))).is_equal("bought")


func test_a_refused_weapon_page_never_becomes_loadouts_weapon() -> void:
	Loadout.weapon = &"ferrum"
	var c: HeroCombat = HeroCombat.new()  # the story with no weapon earned: select_weapon refuses every weapon
	assert_bool(R38TreeFace.take_page_weapon(c, &"sagitta")).is_false()
	assert_str(String(Loadout.weapon)).override_failure_message("a page he only looked at became Loadout's weapon").is_equal("ferrum")
	assert_bool(R38TreeFace.take_page_weapon(null, &"arcanum")).is_true()  # no combat (the lab without a hero): Loadout follows the page
	assert_str(String(Loadout.weapon)).is_equal("arcanum")
	for part: Variant in [c.runner, c.hitbox, c.hurtbox, c.accessories]:  # a combat never put in a tree: its parts are loose nodes
		if part is Node and is_instance_valid(part) and (part as Node).get_parent() == null:
			(part as Node).free()
	c.free()


func test_the_why_line_says_why_and_where() -> void:
	_menu(true)
	Chain._set_purse(3)
	assert_str(R61TabWhy.why(&"ferrum.t2")).is_equal(R61TabWhy.STORY_TIERS)
	assert_str(R61TabWhy.why(&"other.heart")).is_equal("NEED %d ICHOR, YOU HAVE 3" % R38Nodes.cost(&"heart"))
	assert_str(R61TabWhy.why(&"other.ward")).is_equal("BUY HEART FIRST")
	assert_str(R61TabWhy.why(&"move.reach")).starts_with("NEEDS THE HOOK")
	assert_str(R61TabWhy.why(&"move.grapple")).is_equal("HOOK: " + R61TabWhy.where(&"grapple"))
	assert_str(R61TabWhy.where(&"grapple")).is_not_empty()
	Chain._set_purse(50)
	assert_str(R61TabWhy.why(&"other.heart")).is_equal("")  # he can buy it: nothing to say
	for k: StringName in [&"ferrum.t2", &"other.heart", &"move.grapple", &"move.reach"]:
		assert_int(UiStyle.width(R61TabWhy.why(k))).is_less_equal(340)  # one line on the page (358 px)


func test_a_weapon_not_his_is_grey_with_its_line() -> void:
	Loadout.weapon = &"ferrum"
	Kit._owned[&"weapon"] = true
	_menu(true)
	var face: R38TreeFace = R38TreeFace.new()
	var bow_his: bool = Progression.unlocked(&"sagitta")
	if not bow_his:
		assert_bool(R61TabWhy.weapon_not_his(&"sagitta")).is_true()
		assert_bool(face.grey(&"sagitta.t1")).is_true()
		assert_str(R61TabWhy.why(&"sagitta.t1")).is_equal(R61TabWhy.OTHER_CLASS)
	assert_bool(R61TabWhy.weapon_not_his(&"ferrum")).is_false()  # the one in his hand is his
	assert_bool(face.grey(&"ferrum.t1")).is_false()
	_menu(false)
	assert_bool(face.grey(&"sagitta.t1")).is_false()  # OFF: Run 60's pages
	face.ckey = &"sagitta.t2"
	assert_str(face.why_text()).is_equal("")
	Kit._owned.erase(&"weapon")
	face.free()


func test_the_path_panel_goes_with_no_choice() -> void:
	F2Tunables.set_value(R59Scope.ROW_PATH, true)
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, false)
	assert_bool(R61TabWhy.path_shown()).is_true()
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, true)
	assert_bool(R61TabWhy.path_shown()).is_false()