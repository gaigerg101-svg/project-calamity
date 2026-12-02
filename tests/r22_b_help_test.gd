extends GdUnitTestSuite
## Run 22 lane B (GG L7 / K3, said four times: "Grimoire help without going overboard: one general explainer, one short explainer per upgrade, on a
## 1 s hover or a small i"): every one of the 34 items of data/gear.json has a short line (what it does, why you would want it), every tier pip
## says its numbers, the first-open explainer can be dismissed and is remembered, and a rest of about a second shows the tip. Nothing is a paragraph.

const MAX_WHAT: int = 90
const MAX_WHY: int = 48

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	Loadout.xp_in_headless = true  # the bar is inert in a headless run unless a test opts in (one shared process)
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	GrimoireHelp.persist = false
	GrimoireHelp.seen = false


func after_test() -> void:
	Loadout.xp_in_headless = false
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	GrimoireHelp.persist = true
	GrimoireHelp.seen = false
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	F2Tunables.end_test()


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


func test_all_34_gear_items_have_a_short_what_and_why() -> void:
	var rows: Array[Dictionary] = Inventory.items()
	assert_int(rows.size()).override_failure_message("data/gear.json lists 34 items (none removed)").is_equal(34)
	for r: Dictionary in rows:
		var id: StringName = StringName(str(r["id"]))
		var node: Dictionary = {"kind": &"gitem", "item": id, "id": StringName("gitem:%s" % id), "name": str(r.get("name", "")), "text": str(r.get("effect", ""))}
		var ls: Array[String] = GrimoireTips.lines(node)
		assert_bool(ls[0] != "").override_failure_message("%s: no 'what' line" % id).is_true()
		assert_bool(ls[0].length() <= MAX_WHAT and not ls[0].contains("\n")).override_failure_message("%s: the what line is a paragraph (%d)" % [id, ls[0].length()]).is_true()
		assert_bool(ls[2] != "").override_failure_message("%s: no 'why' line in data/grimoire_help.json" % id).is_true()
		assert_bool(ls[2].length() <= MAX_WHY).override_failure_message("%s: the why line is long (%d): %s" % [id, ls[2].length(), ls[2]]).is_true()
		assert_bool(StringName(str(r.get("slot", ""))) != &"").is_true()


func test_every_tier_pip_has_a_tooltip_with_its_numbers_now_and_then() -> void:
	var s: SkillTreeScreen = _open()
	var pips: int = 0
	for n: Dictionary in s.tree_nodes():
		if n.get("kind", &"") != &"tier":
			continue
		pips += 1
		assert_bool(s.tip_able(n)).override_failure_message("%s has no tooltip" % n["id"]).is_true()
		var ls: Array[String] = GrimoireTips.lines(n)
		assert_bool(ls[1].begins_with("Damage x")).override_failure_message("%s: numbers '%s'" % [n["id"], ls[1]]).is_true()
		assert_bool(ls[2] != "").override_failure_message("%s: why" % n["id"]).is_true()
	assert_int(pips).override_failure_message("a weapon page has tier pips").is_greater(5)


func test_the_hover_is_about_a_second_and_shows_the_tip_of_a_gear_item() -> void:
	assert_int(GrimoireTips.HOVER_F).is_between(50, 70)
	var s: SkillTreeScreen = _open()
	assert_bool(s.tip_able(s.node_of(&"gitem:ember_greaves"))).is_true()
	s.show_tip(&"gitem:ember_greaves")
	assert_str(String(s.tip_id)).is_equal("gitem:ember_greaves")
	s.hide_tip()
	assert_str(String(s.tip_id)).is_equal("")


func test_the_first_open_explainer_is_dismissable_and_remembered() -> void:
	var s: SkillTreeScreen = _open()
	assert_bool(GrimoireHelp.first_time()).override_failure_message("a headless run never shows the guide by itself").is_false()
	s.show_intro()
	assert_int(s.guide_step).is_equal(0)
	s.intro_skip()  # Esc / Tab
	assert_int(s.guide_step).is_equal(-1)
	assert_bool(GrimoireHelp.seen).override_failure_message("seen once, never again by itself").is_true()
	s.show_intro()
	for i: int in SkillTreeScreen.GUIDE.size():
		s.intro_next()
	assert_int(s.guide_step).override_failure_message("the last card closes it").is_equal(-1)


func test_the_small_i_explainer_has_four_short_panels() -> void:
	var s: SkillTreeScreen = _open()
	s.open_explainer()
	assert_int(s.explainer_step).is_equal(0)
	assert_int(GrimoireTips.PANELS.size()).override_failure_message("the explainer stays four short panels (Run 14: no paragraphs); the levels have their own table").is_equal(4)
	for p: Array in GrimoireTips.PANELS:
		assert_bool(String(p[1]).length() <= 170).override_failure_message("a panel is a paragraph: %s" % p[0]).is_true()
	for i: int in 4:
		s.explainer_next()
	assert_int(s.explainer_step).is_equal(-1)


func _key(code: Key, shift: bool = false) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.shift_pressed = shift
	e.pressed = true
	return e


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	return e


func test_the_tip_and_the_explainer_work_from_the_keyboard_and_the_pad() -> void:
	var s: SkillTreeScreen = _open()
	s.select(&"gitem:ember_greaves")
	s._unhandled_input(_key(KEY_I))  # I: the tip of the node under the cursor
	assert_str(String(s.tip_id)).is_equal("gitem:ember_greaves")
	s._unhandled_input(_key(KEY_I))  # I again puts it away (it does not show it again)
	assert_str(String(s.tip_id)).is_equal("")
	s._unhandled_input(_pad(JOY_BUTTON_Y))  # pad Y: the same
	assert_str(String(s.tip_id)).is_equal("gitem:ember_greaves")
	s._unhandled_input(_key(KEY_ESCAPE))  # Esc puts only the tip away
	assert_str(String(s.tip_id)).is_equal("")
	assert_bool(s.is_open).is_true()
	s._unhandled_input(_key(KEY_SLASH))  # ?: the picture panels of the small i
	assert_int(s.explainer_step).is_equal(0)
	s._unhandled_input(_key(KEY_ESCAPE))
	assert_int(s.explainer_step).is_equal(-1)
	s._unhandled_input(_pad(JOY_BUTTON_X))  # pad X: the same
	assert_int(s.explainer_step).is_equal(0)
	s._unhandled_input(_pad(JOY_BUTTON_B))
	assert_int(s.explainer_step).is_equal(-1)
	assert_bool(s.is_open).override_failure_message("closing the explainer must not close the book").is_true()


func test_the_level_table_lists_what_each_level_gave_and_opens_by_key_and_click() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.set_level(4)
	var rows: Array[Dictionary] = GrimoireTips.level_rows()
	assert_int(rows.size()).is_equal(Levels.max_level())
	assert_str(String(rows[0]["text"])).is_equal("START")
	assert_str(String(rows[1]["text"])).is_equal("+1 HEALTH")
	assert_str(String(rows[2]["text"])).is_equal("+10 MANA")
	assert_str(String(rows[3]["text"])).is_equal("+4% DAMAGE")
	assert_array(rows.map(func(r: Dictionary) -> String: return String(r["state"]))).is_equal(["done", "done", "done", "now", "next", "later", "later", "later", "later", "later"])
	assert_int(int(rows[4]["xp"])).is_equal(Levels.xp_at(5))
	s._unhandled_input(_key(KEY_L))
	assert_bool(s.levels_open).is_true()
	s._unhandled_input(_key(KEY_ESCAPE))  # any key puts it away, and Esc does not close the book
	assert_bool(s.levels_open).is_false()
	assert_bool(s.is_open).is_true()
	s.press(s.levels_rect().get_center())  # a click on the LV tag in the header
	assert_bool(s.levels_open).is_true()
	assert_bool(Rect2(0, 0, 640, 360).encloses(s.levels_rect())).is_true()
	assert_bool(s.levels_rect().intersects(s.explainer_rect())).is_false()
	s._unhandled_input(_pad(JOY_BUTTON_A))
	assert_bool(s.levels_open).is_false()
	F2Tunables.add_toggle("SKILLS", Loadout.F2_LEVELS, "R22 LEVELS", "probe", true)
	F2Tunables.set_value(Loadout.F2_LEVELS, false)
	s.open_levels()
	assert_bool(s.levels_open).override_failure_message("R22 LEVELS off: no table").is_false()


func test_the_seen_flag_of_an_older_run_shows_the_guide_once_more() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	var path: String = "user://tests/r22_b_seen.cfg"
	assert_bool(GrimoireHelp.read_seen(path)).override_failure_message("no file: not seen").is_false()
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("grimoire", "seen", true)  # what Run 13-21 wrote
	cf.save(path)
	assert_bool(GrimoireHelp.read_seen(path)).override_failure_message("an old flag has no version: shown once more").is_false()
	cf.set_value("grimoire", "seen_v", GrimoireHelp.SEEN_VERSION)
	cf.save(path)
	assert_bool(GrimoireHelp.read_seen(path)).is_true()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
