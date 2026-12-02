extends GdUnitTestSuite
## Run 09 C3: the one-screen Grimoire. The skill pages keep the left (to x 344), the equipment panel the right; its cells are cursor
## nodes, so keys, pad and mouse reach them; a click equips, buys, unlocks and upgrades through Inventory; the portrait follows the
## paper doll on the same frame. The picture itself is checked by eye (proofs/r9c/grimoire_tab*.png).

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	F2Tunables.clear_for_test()
	SkillTree.reset()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	WeaponTiers.clear_forced()
	UpgradePaths.clear_picks()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	Hero.body_new()  # the portrait mirrors the paper doll, which lives on the PixelLab body (headless suites wear the rig otherwise)
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	F2Tunables.end_test()
	SkillTree.reset()


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


func _click(s: SkillTreeScreen, p: Vector2) -> void:
	var m: InputEventMouseButton = InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	m.position = p
	s._unhandled_input(m)


func test_the_tree_keeps_the_left_and_the_gear_cells_sit_on_the_right_without_overlap() -> void:
	var s: SkillTreeScreen = _open()
	for page: StringName in s.page_ids():
		for n: Dictionary in TreePages.nodes(page):
			assert_float((n["rect"] as Rect2).end.x).override_failure_message("%s %s crosses into the gear panel" % [page, n["id"]]).is_less_equal(GearPanel.PANEL.position.x)
	var seen: Array[Rect2] = []
	for g: Dictionary in s.gear_nodes():
		var r: Rect2 = g["rect"]
		assert_bool(GearPanel.PANEL.encloses(r)).override_failure_message("%s at %s is outside the panel" % [g["id"], r]).is_true()
		assert_bool(r.intersects(GearPanel.FRAME)).override_failure_message("%s covers the portrait" % g["id"]).is_false()
		for o: Rect2 in seen:
			assert_bool(o.intersects(r)).override_failure_message("%s overlaps another gear cell" % g["id"]).is_false()
		seen.append(r)


func test_a_click_on_an_owned_item_equips_it_and_the_portrait_changes_the_same_frame() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.ichor = 20
	assert_bool(Inventory.buy(&"seraph_wings")).is_true()
	await get_tree().process_frame
	var before: String = s._portrait.last_sig
	var f: int = Engine.get_process_frames()
	var cell: Dictionary = s.node_of(&"gitem:seraph_wings")
	assert_bool(cell.is_empty()).is_false()
	_click(s, (cell["rect"] as Rect2).get_center())
	assert_str(String(s.last_result)).is_equal("equipped")
	assert_bool(Inventory.wears(&"seraph_wings")).is_true()
	assert_int(Engine.get_process_frames()).is_equal(f)
	assert_str(s._portrait.last_sig).override_failure_message("the portrait did not change on the equip frame").is_not_equal(before)
	_click(s, (cell["rect"] as Rect2).get_center())
	assert_str(String(s.last_result)).is_equal("unequipped")
	assert_bool(Inventory.wears(&"seraph_wings")).is_false()


func test_buying_costs_ichor_and_too_little_says_short() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.ichor = 2
	s.select(&"gitem:ember_greaves")
	assert_str(String(s.take())).is_equal("short")
	assert_bool(Inventory.owns(&"ember_greaves")).is_false()
	Loadout.ichor = 10
	assert_str(String(s.take(&"gitem:ember_greaves"))).is_equal("bought")
	assert_int(Inventory.ichor()).is_equal(10 - int(Inventory.item(&"ember_greaves")["ichor_cost"]))
	assert_str(String(Inventory.equipped_in(&"boots"))).is_equal("ember_greaves")


func test_accessory_3_is_locked_until_bought_and_the_upgrade_button_raises_the_weapon_tier() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.ichor = 0
	assert_bool(Inventory.slot_locked(&"acc3")).is_true()
	assert_str(String(s.take(&"gslot:acc3"))).is_equal("short")
	Loadout.ichor = Inventory.slot_cost(&"acc3") + 1
	assert_str(String(s.take(&"gslot:acc3"))).is_equal("unlocked")
	assert_bool(Inventory.slot_locked(&"acc3")).is_false()
	Loadout.ichor = 5
	s.select(&"gitem:ferrum")
	var t0: int = Inventory.tier_of(&"ferrum")
	assert_str(String(s.take(&"gupgrade"))).is_equal("upgraded")
	assert_int(Inventory.tier_of(&"ferrum")).is_equal(t0 + 1)


func test_the_keys_walk_from_the_tree_into_the_gear_panel() -> void:
	var s: SkillTreeScreen = _open()
	var side: StringName = &""
	var best: float = -INF
	for n: Dictionary in s.tree_nodes():  # Run 10 C3: the rightmost node of the skill page (the side column moved left in the compact layout)
		var r: Rect2 = n["rect"]
		if r.end.x > best + 0.5 or (absf(r.end.x - best) <= 0.5 and side == &""):
			best = r.end.x
			side = n["id"]
	s.select(side)
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = KEY_RIGHT
	e.pressed = true
	s._unhandled_input(e)
	assert_bool(GearPanel.is_gear(s.current_node())).override_failure_message("right of the side column is the gear panel, got %s" % s.cur).is_true()
