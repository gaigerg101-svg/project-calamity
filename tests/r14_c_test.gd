extends GdUnitTestSuite
## Run 14 lane C. The spectral aura (GG, 11 Nov: "white-silvery, like a specter ... not engulfing the whole body, and not faint little streaks either ...
## not chromatic, no flashing colours") and the Grimoire's light help (a small "i" explainer and a tooltip per upgrade, by left click or hover only).

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	F2Tunables.clear_for_test()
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


func _wear(id: StringName) -> void:
	Loadout.test_mode = true
	if not Inventory.owns(id):
		Inventory.buy(id)
	Inventory.equip(id)


# Run 16 D: the four spectral-aura tests that stood here are retired with the body aura (GG: "remove it from the body entirely"); the eye trail
# is pinned in tests/r16_d_eye_trail_test.gd.


# ------------------------------------------------------------------ the Grimoire's help
func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


func _key(code: Key) -> InputEventKey:
	var k: InputEventKey = InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	return k


func test_the_i_opens_four_panels_by_left_click_and_a_click_or_esc_closes_them() -> void:
	var s: SkillTreeScreen = _open()
	assert_int(s.explainer_step).is_equal(-1)
	s.press(s.explainer_rect().get_center())
	assert_int(s.explainer_step).is_equal(0)
	assert_int(GrimoireTips.PANELS.size()).is_between(3, 4)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(320, 180)
	for i: int in GrimoireTips.PANELS.size() - 1:
		s._unhandled_input(click)
		assert_int(s.explainer_step).is_equal(i + 1)
	s._unhandled_input(click)  # the last click closes it
	assert_int(s.explainer_step).is_equal(-1)
	assert_bool(s.is_open).is_true()
	s.press(s.explainer_rect().get_center())
	s._unhandled_input(_key(KEY_ESCAPE))  # Esc closes the explainer, not the Grimoire
	assert_int(s.explainer_step).is_equal(-1)
	assert_bool(s.is_open).is_true()


func test_resting_the_pointer_on_an_upgrade_for_a_second_shows_its_tooltip() -> void:
	var s: SkillTreeScreen = _open()
	s.set_page(&"ferrum")
	var n: Dictionary = s.node_of(&"sn:sword_cleave_wave")
	assert_bool(n.is_empty()).is_false()
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.position = (n["rect"] as Rect2).get_center()
	s._unhandled_input(mm)
	assert_str(String(s.tip_id)).is_equal("")  # not at once
	for i: int in GrimoireTips.HOVER_F + 6:
		await get_tree().process_frame
	assert_str(String(s.tip_id)).is_equal("sn:sword_cleave_wave")
	var away: InputEventMouseMotion = InputEventMouseMotion.new()
	away.position = Vector2(2, 2)
	s._unhandled_input(away)
	assert_str(String(s.tip_id)).is_equal("")  # it goes when the pointer leaves


func test_a_left_click_on_an_upgrades_small_i_shows_the_tooltip_and_buys_nothing() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.test_mode = false
	Loadout.ichor = 30
	s.set_page(&"ferrum")
	s.select(&"sn:sword_cleave_wave")
	var owned0: bool = SkillNodes.is_owned(&"sword_cleave_wave")
	s.press(s.tip_i_rect(s.current_node()).get_center())
	assert_str(String(s.tip_id)).is_equal("sn:sword_cleave_wave")
	assert_int(Loadout.ichor).is_equal(30)
	assert_bool(SkillNodes.is_owned(&"sword_cleave_wave")).is_equal(owned0)
	s._unhandled_input(_key(KEY_ESCAPE))  # Esc puts the tooltip away first
	assert_str(String(s.tip_id)).is_equal("")
	assert_bool(s.is_open).is_true()


func test_every_upgrade_has_a_one_line_what_and_a_when_useful() -> void:
	var s: SkillTreeScreen = _open()
	var missing: PackedStringArray = []
	var n_tips: int = 0
	for p: StringName in s.page_ids():
		s.set_page(p)
		for n: Dictionary in s.nodes():
			if not s.tip_able(n):
				continue
			n_tips += 1
			var ls: Array[String] = GrimoireTips.lines(n)
			if ls[0] == "" or ls[2] == "":
				missing.append(String(n["id"]))
			var r: Rect2 = GrimoireTips.tip_rect(n["rect"] as Rect2, 70.0)
			if not Rect2(0, 0, 640, 360).encloses(r) or r.intersects(n["rect"] as Rect2):
				missing.append("placed badly: " + String(n["id"]))
	assert_int(n_tips).is_greater(20)
	assert_str(", ".join(missing)).override_failure_message("tooltip trouble: %s" % ", ".join(missing)).is_empty()


