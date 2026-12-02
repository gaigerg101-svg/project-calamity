extends GdUnitTestSuite
## Run 13 E (GG: "what each upgrade does and why, how arms and gear are laid out. The icons under the portrait are confusing ... the start of the game will
## need to explain how things work. Cut nothing"): every item has a why, every upgrade a preview, gear sits in named rows, a skippable first-time guide.

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins UI > R59 TITLE OFF (Run 58's title entries and dev keys F1 / F2 / F3 / F9 / H)
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)
	SkillTree.reset()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	SkillNodes.reset_for_test()
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	GrimoireHelp.persist = false
	GrimoireHelp.seen = false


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
	SkillNodes.reset_for_test()
	F2Tunables.end_test()
	SkillTree.reset()
	GrimoireHelp.persist = true


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


func _all_nodes(s: SkillTreeScreen) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: StringName in s.page_ids():
		s.set_page(p)
		out.append_array(s.nodes())
	return out


func test_every_item_says_why_you_would_want_it() -> void:
	var s: SkillTreeScreen = _open()
	var missing: PackedStringArray = []
	for n: Dictionary in _all_nodes(s):
		if GrimoireHelp.why(n) == "" and n.get("kind", &"") != &"slot":
			missing.append(String(n["id"]))
	assert_str(", ".join(missing)).override_failure_message("no why line: %s" % ", ".join(missing)).is_empty()


func test_every_upgrade_has_a_preview() -> void:
	var s: SkillTreeScreen = _open()
	var missing: PackedStringArray = []
	for n: Dictionary in _all_nodes(s):
		if n.get("kind", &"") in [&"gslot", &"gupgrade", &"gturn", &"slot"]:
			continue  # a place, not an upgrade
		var has_strip: bool = String(n.get("strip", "")) != "" and ResourceLoader.exists(String(n.get("strip", "")))
		var has_fx: bool = not GearPanel.is_gear(n) and n.has("fx") and TreePages.fx_for(n) != &""
		if GrimoireHelp.demo(n).is_empty() and not has_strip and not has_fx:
			missing.append(String(n["id"]))
	assert_str(", ".join(missing)).override_failure_message("no preview: %s" % ", ".join(missing)).is_empty()


## Run 13 E (critic b3): an upgrade with a recorded strip plays the game itself (32 frames: 16 without, 16 with it), the words over it.
func test_an_upgrade_plays_its_recorded_before_and_after_while_paused() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"sagitta")
	s.select(&"sn:bow_ricochet")
	assert_str(GrimoireHelp.real_strip(s.current_node())).is_not_empty()
	assert_bool(s._sprite.visible).is_true()
	assert_int(s._sprite.sprite_frames.get_frame_count(&"loop")).is_equal(32)
	assert_bool(s._demo.visible).override_failure_message("no BEFORE / AFTER words over the strip").is_true()
	assert_bool(get_tree().paused).is_true()
	var seen_after: bool = false
	for i: int in 90:
		await get_tree().process_frame
		seen_after = seen_after or s._demo.after()
	assert_bool(seen_after).override_failure_message("the strip never reached AFTER while paused").is_true()


func test_an_upgrade_without_a_strip_still_plays_its_drawn_loop() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"arcanum")
	s.select(&"sn:magic_void_burst")
	assert_str(GrimoireHelp.real_strip(s.current_node())).is_empty()
	assert_bool(s._demo.visible).is_true()
	assert_bool(s._sprite.visible).is_false()


func test_a_special_still_plays_its_recorded_strip() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"ferrum")
	s.select(&"sn:sword_spin")
	assert_bool(s._sprite.visible).is_true()
	assert_bool(s._demo.visible).is_false()


func test_gear_sits_in_named_rows_and_nothing_is_cut_or_overlaps() -> void:
	var s: SkillTreeScreen = _open()
	var items: Array[StringName] = GearPanel.grid_items()
	var rects: Array[Rect2] = []
	for i: int in items.size():
		assert_int(GearPanel.group_of(items[i])).override_failure_message("%s has no row" % items[i]).is_greater_equal(0)
		var r: Rect2 = GearPanel.grid_rect(i)
		assert_bool(GearPanel.PANEL.encloses(r)).override_failure_message("%s at %s is outside the panel" % [items[i], r]).is_true()
		assert_float(r.end.y).override_failure_message("%s runs into the info box" % items[i]).is_less_equal(GearPanel.INFO.position.y)
		for q: Rect2 in rects:
			assert_bool(r.intersects(q)).override_failure_message("%s overlaps" % items[i]).is_false()
		rects.append(r)
		assert_bool(s.node_of(StringName("gitem:%s" % items[i])).is_empty()).override_failure_message("%s cannot be reached" % items[i]).is_false()
	for g: int in GearPanel.GROUPS.size():
		var label_end: float = GearPanel.group_x(g) + float(UiStyle.width(str(GearPanel.GROUPS[g][0])))
		assert_float(label_end).override_failure_message("%s runs into its cells" % GearPanel.GROUPS[g][0]).is_less_equal(GearPanel.group_cell(g, 0).position.x)
		assert_float(GearPanel.group_cell(g, maxi(0, GearPanel.group_items(g).size() - 1)).end.x).override_failure_message("%s runs off the panel" % GearPanel.GROUPS[g][0]).is_less_equal(GearPanel.INFO.end.x)
	for id: StringName in items:
		for q: Rect2 in [GearPanel.FRAME, GearPanel.UPGRADE, GearPanel.TURN]:
			assert_bool(GearPanel.grid_rect(items.find(id)).intersects(q)).override_failure_message("%s overlaps %s" % [id, q]).is_false()


## Run 13 E (critic b3): the GEAR page lists the panel's own trinkets and boots (no second, two-slot system), and a click wears or buys them there.
func test_the_gear_page_uses_the_same_slots_as_the_panel() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"accessories")
	var ns: Array[Dictionary] = s.tree_nodes()
	var shown: Array[StringName] = []
	for n: Dictionary in ns:
		assert_str(String(n["kind"])).override_failure_message("%s is not a gear plate" % n["id"]).is_equal("gitem")
		assert_float((n["rect"] as Rect2).end.x).is_less_equal(GearPanel.PANEL.position.x)
		shown.append(n["item"] as StringName)
	for id: StringName in GearPanel.grid_items():
		var slot: String = str(Inventory.item(id).get("slot", ""))
		if slot == "acc" or slot == "boots":
			assert_bool(shown.has(id)).override_failure_message("%s is missing from the GEAR page" % id).is_true()
	var wings: Dictionary = s.node_of(&"gtrinket:seraph_wings")
	assert_bool(wings.is_empty()).is_false()
	Loadout.ichor = 99
	assert_str(String(s.take(&"gtrinket:seraph_wings"))).is_equal("bought")
	assert_bool(Inventory.wears(&"seraph_wings")).override_failure_message("bought on the GEAR page but not worn in a panel slot").is_true()
	assert_bool(TreePages.is_worn(s.node_of(&"gtrinket:seraph_wings"))).is_true()


func test_the_upgrade_button_follows_the_page() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"sagitta")
	assert_str(String(GearPanel.weapon_for(s.last_gear_node))).is_equal("sagitta")
	s.set_page(&"arcanum")
	assert_str(String(GearPanel.weapon_for(s.last_gear_node))).is_equal("arcanum")


func test_the_why_lines_fit_the_box() -> void:
	var s: SkillTreeScreen = _open()
	var width: float = SkillTreeScreen.PREVIEW.position.x - GearPanel.INFO.position.x - 15.0
	var long: PackedStringArray = []
	for n: Dictionary in _all_nodes(s):
		var why: String = GrimoireHelp.why(n)
		if why != "" and UiStyle.wrap(("WHY: " + why).to_upper(), width).size() > 2:
			long.append(String(n["id"]))
	assert_str(", ".join(long)).override_failure_message("why over 2 lines: %s" % ", ".join(long)).is_empty()


func _key(s: SkillTreeScreen, code: Key) -> void:
	var k: InputEventKey = InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	s._unhandled_input(k)


func test_the_guide_steps_through_can_be_skipped_and_comes_back_with_h() -> void:
	var s: SkillTreeScreen = _open()
	assert_int(s.guide_step).override_failure_message("a headless run must not start with the guide up").is_equal(-1)
	_key(s, KEY_H)
	assert_int(s.guide_step).is_equal(0)
	_key(s, KEY_ENTER)
	assert_int(s.guide_step).is_equal(1)
	var page0: StringName = s.page
	_key(s, KEY_E)
	assert_str(String(s.page)).override_failure_message("the guide must hold the keys").is_equal(String(page0))
	_key(s, KEY_ESCAPE)
	assert_int(s.guide_step).is_equal(-1)
	assert_bool(s.is_open).override_failure_message("skipping the guide must not close the book").is_true()
	assert_bool(GrimoireHelp.seen).is_true()
	_key(s, KEY_H)
	for i: int in SkillTreeScreen.GUIDE.size():
		_key(s, KEY_ENTER)
	assert_int(s.guide_step).override_failure_message("the last card ends it").is_equal(-1)
