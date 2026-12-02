extends GdUnitTestSuite
## Run 60 F (U6 / U7, SKILLS > R60 UPGRADES, R60Scope.upgrades()): pinned ON and OFF in every case. Inside BEGIN's story (Kit.active):
## the ten working nodes cost data/tree_pages.json r60_node_cost (140 in all, the cheapest <= the 12 Ichor he carries at the Forest's s5),
## the weapon tiers are closed (drawn locked, NEEDS "THE STORY'S END", a press pays nothing), Tab opens on the first node he can buy, and the
## HUD's "TAB: UPGRADE READY" shows once per newly affordable node, never near an enemy. OFF: the old prices, tiers open, no cue node.

var _purse_was: int = 0
var _hero: Node2D = null
var _cue: R60Upgrades = null
var _foe: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	_purse_was = Inventory.ichor()
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit._owned[&"tab"] = true
	SkillNodes.reset_for_test()
	R60Upgrades.reset_run()
	Loadout.test_mode = false
	# R61F begin: R61 MENU pinned OFF (its NEEDS words and Tab's first page are Run 61's; this suite reads Run 60's)
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_MENU, false)
	# R61F end
	# Run 63 flip proof (the lead's list, 05:40): R62 CONCISE (ON since Run 62) shortens the cue to 180 ticks; this suite reads CUE_F (240), the OFF side: pinned OFF, value only
	R62Scope.register_f2()
	F2Tunables.set_value(R62Scope.ROW_CONCISE, false)
	# R61F begin: Run 21 lesson 4 (the gate's order: r30_f_level_test before this suite = 4 failures): what an earlier suite left is
	# cleared: a line still "current", a beat still playing, enemies left in the whole-tree group (the cue's in_fight() reads all three)
	StoryLines.current = null
	Beats.reset_for_test()
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		n.remove_from_group(&"enemies")
	# R61F end


func after_test() -> void:
	for n: Node in [_cue, _foe, _hero]:
		if is_instance_valid(n):
			n.free()
	_cue = null
	_foe = null
	_hero = null
	Chain._set_purse(_purse_was)
	Kit._owned.erase(&"tab")
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	R60Upgrades.reset_run()
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R60Scope.ROW_UPGRADES, on)
	assert_bool(R60Scope.upgrades()).is_equal(on)


func test_the_story_prices_follow_the_purse_curve() -> void:
	_row(true)
	var total: int = 0
	var cheapest_open: int = 999
	for v: Variant in (R38Nodes.data().get("nodes", []) as Array):
		var n: Dictionary = v as Dictionary
		var id: StringName = StringName(String(n["id"]))
		var c: int = R38Nodes.cost(id)
		assert_int(c).is_greater(int(n.get("cost", 0)))
		total += c
		if (n.get("requires", []) as Array).is_empty():
			cheapest_open = mini(cheapest_open, c)
	assert_int(total).is_between(120, 150)  # the purse after the Iron Procession: 142 (Run 59's final walk)
	assert_int(cheapest_open).is_less_equal(12)  # the purse at the Forest's s5: the first buy is possible there
	_row(false)
	assert_int(R38Nodes.cost(&"ledge")).is_equal(1)


func test_weapon_tiers_are_closed_in_the_story_and_cost_nothing() -> void:
	_row(true)
	Chain._set_purse(50)
	assert_str(String(R35Tree.state(&"ferrum", &"t2"))).is_equal("locked")
	assert_str(R38Tree.needs_text(R38Tree.key_of(&"ferrum", &"t2"))).is_equal(R38Tree.R60_TIER_WAIT)
	assert_str(String(R35Tree.activate(&"ferrum", &"t2"))).is_not_equal("bought")
	assert_int(Inventory.ichor()).is_equal(50)
	_row(false)
	assert_str(String(R35Tree.state(&"ferrum", &"t2"))).is_not_equal("locked")


func test_tab_opens_on_the_first_node_he_can_buy() -> void:
	_row(true)
	Chain._set_purse(12)
	assert_str(String(R60Upgrades.first_affordable_key())).is_equal("move.ledge")
	Chain._set_purse(0)
	assert_str(String(R60Upgrades.first_affordable_key())).is_equal("")


func _cue_with_hero() -> void:
	_hero = Node2D.new()
	add_child(_hero)
	_cue = R60Upgrades.new()
	_cue.hero = _hero
	add_child(_cue)


func test_the_cue_shows_once_per_newly_affordable_node_out_of_a_fight() -> void:
	_row(true)
	_cue_with_hero()
	Chain._set_purse(12)
	assert_bool(_cue.check()).is_true()
	assert_int(_cue.show_f).is_equal(R60Upgrades.CUE_F)
	assert_str(_cue.text()).ends_with(": UPGRADE READY")
	_cue.show_f = 0
	assert_bool(_cue.check()).is_false()  # the same node: once
	Chain._set_purse(30)  # after the Sapheart: HEART (21) opens
	assert_bool(_cue.check()).is_true()


func test_never_in_a_fight() -> void:
	_row(true)
	_cue_with_hero()
	_foe = Node2D.new()
	_foe.add_to_group(&"enemies")
	add_child(_foe)
	_foe.global_position = _hero.global_position + Vector2(100.0, 0.0)
	Chain._set_purse(12)
	assert_bool(_cue.check()).is_false()
	_foe.global_position = _hero.global_position + Vector2(2000.0, 0.0)
	assert_bool(_cue.check()).is_true()


func test_with_the_row_off_no_cue_and_no_node() -> void:
	_row(false)
	_cue_with_hero()
	Chain._set_purse(12)
	assert_bool(_cue.check()).is_false()
	assert_bool(R60Upgrades.applies()).is_false()
