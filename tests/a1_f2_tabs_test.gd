extends GdUnitTestSuite
## Night 02 A1, step 0a (Run 03 B1: regrouped into sections): the F2 playtest menu shows every tab other lanes register through
## F2Tunables as a page of its section, after the built-in pages (section and page cycling, the strips, the mouse, rows step / reset,
## "reset tab", the description line).

var _hero: Hero
var _menu: PlaytestMenu
var _hits: Array[float] = []


func before_test() -> void:
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE is ON by default: F1 / F2 / F3 answer only with TEST MODE; this suite presses them as keys
	GameSettings.reset_store()
	F2Tunables.clear_for_test()  # also switches saving off: GG's user://f2_tunables.cfg is never touched by a test


## The tabs two other lanes might register (the hero also registers its own ANIM rows when it spawns, so this runs after the hero).
func _register() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.add_number("LIGHT", &"t_light_rim", "RIM WIDTH", "rim light width in pixels", 0.0, 4.0, 1.0, 1.0)
	F2Tunables.add_toggle("LIGHT", &"t_light_on", "LIGHT ON", "turn the light off", true)
	F2Tunables.add_number("FOREST BOSS", &"t_golem_hp", "GOLEM HP", "golem hit points", 100.0, 900.0, 50.0, 300.0,
		func(v: Variant) -> void: _hits.append(float(v)))
	F2Tunables.add_number("FOREST BOSS", &"t_golem_speed", "FIST SPEED", "fist speed scale", 0.5, 2.0, 0.25, 1.0)


func after_test() -> void:
	Loadout.test_mode = false  # Run 59 flip: restored (pinned in before_test)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	GameSettings.reset_to_default_inputs()
	GameSettings.reset_store()
	Bridge.playtest = {}
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_hits.clear()
	F2Tunables.end_test()


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func _action(name_: StringName) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = name_
	e.pressed = true
	return e


func _send(e: InputEvent) -> void:
	_menu._unhandled_input(e)


func _setup(register: bool = true) -> PlaytestMenu:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	if register:
		_register()
	else:
		F2Tunables.clear_for_test()  # the hero's own ANIM tab is gone too: the old six tabs
	_menu = PlaytestMenu.new()
	_hero.get_parent().add_child(_menu)
	return _menu


func test_registered_tabs_land_in_their_sections_after_the_built_in_pages() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	assert_int(m.tab_count()).is_equal(PlaytestMenu.TABS.size() + 2)
	assert_array(m.registered_tabs()).contains_exactly(["LIGHT", "FOREST BOSS"])
	assert_str(m.tab_name(PlaytestMenu.REG_BASE)).is_equal("LIGHT")
	assert_str(m.tab_name(PlaytestMenu.REG_BASE + 1)).is_equal("FOREST BOSS")
	# Run 03 B1: LIGHT is a WORLD page (after the built-in WORLD page), GOLEM a BOSSES page
	assert_str(m.section_of_page(PlaytestMenu.REG_BASE)).is_equal("WORLD")
	assert_str(m.section_of_page(PlaytestMenu.REG_BASE + 1)).is_equal("BOSSES")
	assert_array(m.pages_in("WORLD")).is_equal([4, PlaytestMenu.REG_BASE])
	assert_array(m.pages_in("BOSSES")).is_equal([PlaytestMenu.REG_BASE + 1])
	# a built-in tab keeps its index
	assert_int(m.slot_tab(2)).is_equal(2)
	assert_int(m.slot_tab(PlaytestMenu.TABS.size())).is_equal(PlaytestMenu.REG_BASE)
	# the page buttons of the current section fit inside the panel in the pixel font and do not overlap
	m.set_open(true)
	m.set_section("WORLD")
	var last_x: float = -1.0
	for t: int in m.pages_in("WORLD"):
		var r: Rect2 = m.tab_rect(t)
		assert_float(r.position.x).is_greater(last_x)
		assert_float(r.end.x).is_less_equal(PlaytestMenu.PANEL.end.x)
		last_x = r.position.x
		var font: Font = DamageNumber.pixel_font()
		assert_float(font.get_string_size(m.tab_label(t, font), HORIZONTAL_ALIGNMENT_LEFT, -1, PlaytestMenu.SIZE).x).is_less_equal(r.size.x)


func test_q_e_move_sections_tab_moves_pages_and_numbers_jump_to_a_section() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	assert_str(m.current_section()).is_equal("PLAYER")
	# sections with a page, in order: PLAYER (MOVE, RELICS), COMBAT (WEAPONS), BOSSES (GOLEM), WORLD (WORLD, LIGHT), CHEATS (CHEATS)
	# (SOUND has no page here and is skipped)
	var order: Array[String] = []
	for i: int in 5:
		_send(_key(KEY_E))
		order.append(m.current_section())
	assert_array(order).is_equal(["COMBAT", "BOSSES", "WORLD", "CHEATS", "PLAYER"])  # wraps
	_send(_key(KEY_Q))
	assert_str(m.current_section()).is_equal("CHEATS")
	# Tab and Shift+Tab walk the pages of one section and wrap
	_send(_key(KEY_4))
	assert_str(m.current_section()).is_equal("WORLD")
	assert_int(m.tab).is_equal(4)
	_send(_key(KEY_TAB))
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE)
	_send(_key(KEY_TAB))
	assert_int(m.tab).is_equal(4)
	var shift: InputEventKey = _key(KEY_TAB)
	shift.shift_pressed = true
	_send(shift)
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE)
	# a section remembers its page
	_send(_key(KEY_3))
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE + 1)
	_send(_key(KEY_4))
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE)
	# SOUND has no page here: its number key does nothing
	_send(_key(KEY_5))
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE)


func test_a_registered_tab_lists_its_rows_with_reset_tab_last_and_a_description() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	m.set_tab(PlaytestMenu.REG_BASE)  # LIGHT
	var rs: Array[Dictionary] = m.rows()
	assert_int(rs.size()).is_equal(3)  # RIM WIDTH, LIGHT ON, reset tab (nothing advanced: no ADVANCED row)
	assert_str(String(rs[0]["id"])).is_equal("t_light_rim")
	assert_str(String(rs[0]["label"])).is_equal("RIM WIDTH")
	assert_str(String(rs[0]["desc"])).is_equal("rim light width in pixels")
	assert_str(String(rs[0]["value"])).is_equal("1")
	assert_str(String(rs[1]["value"])).is_equal("ON")
	assert_str(String(rs[2]["id"])).is_equal("reset_tab")
	assert_str(m.tab_title(m.tab)).is_equal("LIGHT")
	assert_str(String(m.current()["desc"])).is_equal("rim light width in pixels")
	assert_int(m.tab_of(&"t_golem_hp")).is_equal(PlaytestMenu.REG_BASE + 1)
	assert_int(m.tab_of(&"t_light_on")).is_equal(PlaytestMenu.REG_BASE)
	assert_int(m.per_column()).is_less_equal(PlaytestMenu.VIEW_ROWS)
	var last: Rect2 = m.row_rect(rs.size() - 1)
	assert_float(last.end.y).is_less_equal(m.desc_top())
	m.queue_redraw()  # the draw path (section strip, page strip, row, description) runs without an error
	await get_tree().process_frame


func test_rows_step_reset_and_reset_tab_change_the_registered_values() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	_send(_key(KEY_3))  # the BOSSES section: GOLEM
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE + 1)
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(300.0)
	_send(_action(&"move_right"))  # +50
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(350.0)
	_send(_action(&"move_right"))
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(400.0)
	assert_str(String(m.current()["value"])).is_equal("400")
	assert_bool(m.is_default(&"t_golem_hp")).is_false()
	_send(_action(&"move_left"))
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(350.0)
	_send(_key(KEY_R))  # this row back to its default
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(300.0)
	assert_bool(m.is_default(&"t_golem_hp")).is_true()
	# the setter the lane gave when it registered the row ran with every change
	assert_float(_hits[_hits.size() - 1]).is_equal(300.0)
	assert_bool(_hits.has(350.0)).is_true()
	# the second row steps by 0.25 and shows two decimals
	_send(_action(&"move_down"))
	_send(_action(&"move_right"))
	assert_float(F2Tunables.get_f(&"t_golem_speed", 0.0)).is_equal(1.25)
	assert_str(String(m.current()["value"])).is_equal("1.25")
	# clamps at the row's limits
	for i: int in 10:
		_send(_action(&"move_right"))
	assert_float(F2Tunables.get_f(&"t_golem_speed", 0.0)).is_equal(2.0)
	# reset tab: every row of this tab back to its default
	_send(_action(&"move_up"))
	_send(_action(&"move_right"))
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(350.0)
	m.reset_tab()
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(300.0)
	assert_float(F2Tunables.get_f(&"t_golem_speed", 0.0)).is_equal(1.0)
	# a toggle on the LIGHT page flips with right and with activate
	m.set_tab(PlaytestMenu.REG_BASE)
	_send(_action(&"move_down"))
	assert_str(String(m.current()["id"])).is_equal("t_light_on")
	_send(_action(&"move_right"))
	assert_bool(F2Tunables.get_b(&"t_light_on", true)).is_false()
	_send(_action(&"jump"))
	assert_bool(F2Tunables.get_b(&"t_light_on", false)).is_true()
	# a tape header can set a registered row too (never saved by the menu)
	m.apply_values({"t_light_rim": 3.0})
	assert_float(F2Tunables.get_f(&"t_light_rim", 0.0)).is_equal(3.0)


func test_the_mouse_clicks_sections_registered_pages_and_rows() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	m.click(m.section_rect(2).get_center())  # BOSSES -> its only page, GOLEM
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE + 1)
	m.click(m.section_rect(3).get_center())  # WORLD -> the built-in WORLD page, LIGHT beside it on the page strip
	assert_int(m.tab).is_equal(4)
	assert_int(m.tab_at(m.tab_rect(PlaytestMenu.REG_BASE).get_center())).is_equal(PlaytestMenu.REG_BASE)
	assert_int(m.tab_at(m.tab_rect(4).get_center())).is_equal(4)
	m.click(m.tab_rect(PlaytestMenu.REG_BASE).get_center())
	assert_int(m.tab).is_equal(PlaytestMenu.REG_BASE)
	m.click(m.section_rect(2).get_center())
	m.click(m.row_rect(0).get_center())  # the label of a number row only picks it
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(300.0)
	m.click(MenuWidgets.right_rect(m.row_rect(0)).get_center())  # the > arrow steps +1
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(350.0)
	m.click(m.row_rect(0).get_center(), MOUSE_BUTTON_RIGHT)  # right click steps -1
	assert_float(F2Tunables.get_f(&"t_golem_hp", 0.0)).is_equal(300.0)
	m.click(m.section_rect(0).get_center())  # a built-in page still opens from the strips
	assert_int(m.tab).is_equal(0)
	# the last row of a registered tab is remembered like any other tab's
	m.set_tab(PlaytestMenu.REG_BASE + 1)
	_send(_action(&"move_down"))
	m.set_tab(0)
	m.set_tab(PlaytestMenu.REG_BASE + 1)
	assert_int(m.row_index).is_equal(1)


func test_without_registered_tabs_the_menu_has_only_the_built_in_pages() -> void:
	var m: PlaytestMenu = _setup(false)
	await get_tree().physics_frame
	assert_int(m.tab_count()).is_equal(PlaytestMenu.TABS.size())
	_send(_key(KEY_F2))
	assert_array(m.pages_in("PLAYER")).is_equal([0, 2])
	assert_array(m.pages_in("BOSSES")).is_empty()
	_send(_key(KEY_3))  # BOSSES has no page: its key does nothing
	assert_int(m.tab).is_equal(0)
	m.set_tab(PlaytestMenu.REG_BASE)  # a stale registered index falls back to a built-in tab
	assert_bool(m.tab < PlaytestMenu.TABS.size()).is_true()
