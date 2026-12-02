extends GdUnitTestSuite
## Run 03 B1: Esc opens a small pause menu for players (4 items, Settings with sliders and key rebinding), F2 opens the test menu
## in 6 sections of pages (at most 12 rows before ADVANCED), and the mouse works in both: hover highlights, click picks, the arrows
## and a drag on a slider change a number, the wheel scrolls and changes nothing.

var _hero: Hero
var _menu: PlaytestMenu
var _big_ids: Array[StringName] = []
var _log: Array[String] = []

const BIG_ROWS: int = 20
const BIG_ADVANCED_FROM: int = 16


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins UI > R59 TITLE OFF (Run 58's title entries and dev keys F1 / F2 / F3 / F9 / H)
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)
	# R58F begin
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)  # Run 58 F: QUIT closes on one press here (Run 57); tests/r58_f_flow_test.gd holds FEEL > R58 FLOW's ON side (QUIT asks once)
	# R58F end
	_r60_pin_rows()  # Run 60 flip proof
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	_r60_unpin_rows()  # Run 60 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.set_pause_open(false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	GameSettings.reset_to_default_inputs()
	GameSettings.set_value(&"master", 1.0)  # the pause menu tests move the Master bus: put it back
	GameSettings.reset_store()
	Bridge.playtest = {}
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	for id: StringName in _big_ids:
		F2Tunables.advanced.erase(id)
	_big_ids.clear()
	_log.clear()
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


func _button(pos: Vector2, button: MouseButton, pressed: bool = true) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.position = pos
	e.button_index = button
	e.pressed = pressed
	return e


func _motion(pos: Vector2, left_down: bool) -> InputEventMouseMotion:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if left_down else 0
	return e


## One tab per name the section table knows (plus one it does not), and a big SOUND page: 20 number rows, the last 4 marked advanced.
func _setup() -> PlaytestMenu:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	F2Tunables.clear_for_test()
	# R58 begin: this clear wiped before_test's pin, so R58 FLOW (ON by default since Build 1) asked "QUIT AGAIN" here: pin it OFF again
	# (the value only, no register: a registered row adds a tab this suite's tab count reads)
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)
	# R58 end
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)  # Run 60 step 0: the same clear wiped before_test's R59 TITLE pin (ON by default since Run 59: the SETTINGS page's TEST MODE row, F2 only with TEST MODE): pinned OFF again, the value only
	for id_: StringName in _R60_PINNED:  # Run 60 flip proof: the same clear wiped the R60 pins (the value only)
		F2Tunables.set_value(id_, false)
	_r61_pin_rows()  # Run 61 flip proof: the same clear wiped the R61 pins (the value only)
	for tab_name_: Variant in F2Tunables.section_of_tab.keys():
		var tn: String = String(tab_name_)
		if tn in PlaytestMenu.TABS or tn == "SOUND":
			continue
		F2Tunables.add_number(tn, StringName("t_r3_" + tn.to_lower().replace(" ", "_")), "ROW", "a row", 0.0, 10.0, 1.0, 1.0)
	F2Tunables.add_number("A NEW TAB NOBODY PLACED", &"t_r3_unplaced", "ROW", "a row", 0.0, 10.0, 1.0, 1.0)
	for i: int in BIG_ROWS:
		var id: StringName = StringName("t_r3_big_%d" % i)
		_big_ids.append(id)
		F2Tunables.add_number("SOUND", id, "BIG %d" % i, "row %d" % i, 0.0, 100.0, 5.0, 0.0)
		if i >= BIG_ADVANCED_FROM:
			F2Tunables.mark_advanced(id)
	_menu = PlaytestMenu.new()
	_hero.get_parent().add_child(_menu)
	return _menu


func _pause_goto(pm: PauseMenu, id: StringName) -> void:
	var guard: int = 0
	while pm.current()["id"] != id and guard < 40:
		_send(_action(&"move_down"))
		guard += 1
	assert_bool(pm.current()["id"] == id).override_failure_message("pause row %s not reachable on page %s" % [id, pm.page]).is_true()


## A point on a row's label (left of every arrow and slider).
func _label_pos(rect: Rect2) -> Vector2:
	return Vector2(rect.position.x + 40.0, rect.get_center().y)


func _track_pos(rect: Rect2, ratio: float) -> Vector2:
	var t: Rect2 = MenuWidgets.track_rect(rect)
	return Vector2(t.position.x + t.size.x * ratio, t.get_center().y)


# ------------------------------------------------------------------ the Esc pause menu
func test_esc_opens_the_pause_menu_with_exactly_six_items_and_pauses() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_ESCAPE))
	var pm: PauseMenu = m.pause_menu
	assert_bool(pm.is_open).is_true()
	assert_bool(m.is_open).is_false()  # Esc does not open the test menu any more
	assert_bool(get_tree().paused).is_true()
	assert_bool(_hero.input.enabled).is_false()
	assert_array(pm.item_ids()).is_equal([&"resume", &"settings", &"cheats", &"lab", &"restart", &"quit"])  # Run 07 B0: CHEATS after SETTINGS; Run 16 D: BACK TO LAB (GG)
	assert_int(pm.rows().size()).is_equal(6)
	assert_array(pm.rows().map(func(r: Dictionary) -> String: return String(r["label"]))).is_equal(["RESUME", "SETTINGS", "CHEATS", "TO LAB", "SHRINE RESTART", "QUIT"])
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)  # a visible cursor while a menu is open (the mode itself needs a window)
	pm.queue_redraw()
	m.queue_redraw()
	await get_tree().process_frame  # the draw path runs without an error
	_send(_key(KEY_ESCAPE))  # Esc again: back = resume
	assert_bool(pm.is_open).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_bool(_hero.input.enabled).is_true()


func test_resume_settings_restart_and_quit_do_what_they_say() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	var pm: PauseMenu = m.pause_menu
	pm.restart_handler = func() -> void: _log.append("restart")
	pm.quit_handler = func() -> void: _log.append("quit")
	_send(_key(KEY_ESCAPE))
	# Resume
	_send(_action(&"jump"))
	assert_bool(pm.is_open).is_false()
	assert_bool(get_tree().paused).is_false()
	# Settings: volume master / music / sfx, fullscreen, screen shake, controls (key rebinding), more, back
	_send(_key(KEY_ESCAPE))
	_send(_action(&"move_down"))
	_send(_action(&"jump"))
	assert_str(String(pm.page)).is_equal("settings")
	var ids: Array = pm.rows().map(func(r: Dictionary) -> StringName: return r["id"])
	assert_array(ids).is_equal([&"master", &"music", &"sfx", &"fullscreen", &"shake", &"auto_charge_fire", &"damage_taken", &"game_speed", &"aim_help", &"controls", &"more", &"back"])  # Run 11 D: AUTO-FIRE; Run 35 U: the three assist rows
	_send(_key(KEY_ESCAPE))  # back to the top page, still open
	assert_str(String(pm.page)).is_equal("main")
	assert_bool(pm.is_open).is_true()
	# Restart from shrine and Quit call their handlers
	_pause_goto(pm, &"restart")
	_send(_action(&"jump"))
	assert_array(_log).is_equal(["restart"])
	_pause_goto(pm, &"quit")
	_send(_action(&"jump"))
	assert_array(_log).is_equal(["restart", "quit"])
	assert_bool(pm.is_open).is_true()  # a replaced handler leaves the menu up; the real ones resume (restart) or exit (quit)


func test_the_pause_settings_change_the_player_settings() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	var pm: PauseMenu = m.pause_menu
	_send(_key(KEY_ESCAPE))
	_send(_action(&"move_down"))
	_send(_action(&"jump"))
	_pause_goto(pm, &"master")
	_send(_action(&"move_left"))
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.9, 0.0001)
	_pause_goto(pm, &"fullscreen")
	_send(_action(&"jump"))
	assert_bool(bool(GameSettings.value(&"fullscreen"))).is_true()
	_pause_goto(pm, &"shake")
	_send(_action(&"move_left"))
	assert_float(GameSettings.shake_strength()).is_equal(0.75)
	_send(_key(KEY_R))
	assert_float(GameSettings.shake_strength()).is_equal(1.0)
	GameSettings.set_value(&"fullscreen", false)


func test_the_mouse_in_the_pause_menu_hovers_clicks_arrows_drags_and_scrolls() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	var pm: PauseMenu = m.pause_menu
	_send(_key(KEY_ESCAPE))
	# hover highlights a row and picks nothing
	pm._gui_input(_motion(pm.row_rect(2).get_center(), false))
	assert_int(pm.hover_row).is_equal(2)
	assert_int(pm.row_index).is_equal(0)
	# a click on SETTINGS opens the page
	pm._gui_input(_button(pm.row_rect(1).get_center(), MOUSE_BUTTON_LEFT))
	pm._gui_input(_button(pm.row_rect(1).get_center(), MOUSE_BUTTON_LEFT, false))
	assert_str(String(pm.page)).is_equal("settings")
	assert_str(String(pm.current()["id"])).is_equal("master")
	# a click on a slider track sets the number; a drag follows the pointer; after the release the pointer changes nothing
	var r0: Rect2 = pm.row_rect(0)
	pm._gui_input(_button(_track_pos(r0, 0.2), MOUSE_BUTTON_LEFT))
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.2, 0.0001)
	pm._gui_input(_motion(_track_pos(r0, 0.7), true))
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.7, 0.0001)
	pm._gui_input(_button(_track_pos(r0, 0.7), MOUSE_BUTTON_LEFT, false))
	pm._gui_input(_motion(_track_pos(r0, 0.1), true))
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.7, 0.0001)
	# the arrows step by the row's step
	pm._gui_input(_button(MenuWidgets.left_rect(r0).get_center(), MOUSE_BUTTON_LEFT))
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.6, 0.0001)
	pm._gui_input(_button(MenuWidgets.right_rect(r0).get_center(), MOUSE_BUTTON_LEFT))
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.7, 0.0001)
	# a click on a toggle flips it
	var rf: Rect2 = pm.row_rect(3)
	assert_str(String(pm.rows()[3]["id"])).is_equal("fullscreen")
	pm._gui_input(_button(rf.get_center(), MOUSE_BUTTON_LEFT))
	assert_bool(bool(GameSettings.value(&"fullscreen"))).is_true()
	pm._gui_input(_button(rf.get_center(), MOUSE_BUTTON_LEFT))
	assert_bool(bool(GameSettings.value(&"fullscreen"))).is_false()
	# MORE opens five more rows: 14 rows scroll in a window of 12 and the wheel moves the window, not a value (Run 11 D: + AUTO-FIRE)
	pm._gui_input(_button(pm.row_rect(10).get_center(), MOUSE_BUTTON_LEFT))  # Run 35 U: MORE is the 11th row now (three assist rows before it)
	assert_int(pm.rows().size()).is_equal(17)
	assert_int(pm.max_scroll()).is_equal(5)
	var shake_before: float = GameSettings.shake_strength()
	pm._gui_input(_button(pm.row_rect(4).get_center(), MOUSE_BUTTON_WHEEL_DOWN))
	assert_int(pm.scroll).is_equal(1)
	assert_float(GameSettings.shake_strength()).is_equal(shake_before)
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.7, 0.0001)
	pm._gui_input(_button(pm.row_rect(4).get_center(), MOUSE_BUTTON_WHEEL_UP))
	assert_int(pm.scroll).is_equal(0)
	pm.queue_redraw()
	await get_tree().process_frame
	GameSettings.reset_store()


# ------------------------------------------------------------------ the F2 test menu
func test_f2_opens_the_test_menu_with_six_sections_each_with_a_page() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	assert_bool(m.is_open).is_true()
	assert_bool(m.pause_menu.is_open).is_false()
	assert_array(F2Tunables.SECTIONS).is_equal(["PLAYER", "COMBAT", "BOSSES", "WORLD", "SOUND", "CHEATS"])
	var rects: Array[Rect2] = []
	for i: int in F2Tunables.SECTIONS.size():
		var r: Rect2 = m.section_rect(i)
		assert_bool(PlaytestMenu.PANEL.encloses(r)).is_true()
		for o: Rect2 in rects:
			assert_bool(o.intersects(r)).is_false()
		rects.append(r)
		assert_int(m.section_at(r.get_center())).is_equal(i)
		assert_bool(m.pages_in(F2Tunables.SECTIONS[i]).is_empty()).override_failure_message("%s has no page" % F2Tunables.SECTIONS[i]).is_false()
	# the section strip draws, and clicking each section opens a page that belongs to it
	m.queue_redraw()
	await get_tree().process_frame
	for i: int in F2Tunables.SECTIONS.size():
		m.click(m.section_rect(i).get_center())
		assert_str(m.current_section()).is_equal(F2Tunables.SECTIONS[i])


func test_every_registered_tab_lands_in_its_section_and_unknown_ones_in_cheats() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	var seen: int = 0
	for k: int in m.registered_tabs().size():
		var t: int = PlaytestMenu.REG_BASE + k
		var name_: String = m.tab_name(t)
		var want: String = String(F2Tunables.section_of_tab.get(name_, "CHEATS"))
		assert_str(m.section_of_page(t)).override_failure_message("%s is in %s, want %s" % [name_, m.section_of_page(t), want]).is_equal(want)
		assert_bool(m.pages_in(want).has(t)).is_true()
		seen += 1
	assert_int(seen).is_equal(F2Tunables.section_of_tab.size() - PlaytestMenu.TABS.size() + 1)  # every table name but the five built-ins, plus the unplaced one
	assert_str(F2Tunables.section_of("A NEW TAB NOBODY PLACED")).is_equal("CHEATS")
	assert_str(m.section_of_page(PlaytestMenu.REG_BASE + m.registered_tabs().find("A NEW TAB NOBODY PLACED"))).is_equal("CHEATS")
	# the built-in pages: MOVE and RELICS -> PLAYER, WEAPONS -> COMBAT, CHEATS -> CHEATS, WORLD -> WORLD
	assert_str(m.section_of_page(0)).is_equal("PLAYER")
	assert_str(m.section_of_page(1)).is_equal("COMBAT")
	assert_str(m.section_of_page(2)).is_equal("PLAYER")
	assert_str(m.section_of_page(3)).is_equal("CHEATS")
	assert_str(m.section_of_page(4)).is_equal("WORLD")
	# no OPTIONS or controls page in F2 any more (they live in Esc Settings)
	assert_bool(PlaytestMenu.TABS.has("OPTIONS")).is_false()


## Run 04B B6: the cap is PlaytestMenu.MAX_ROWS (9, was 12, so rows are 18 px tall and the page still fits without scrolling),
## and the WORLD page (every room, boss and teleport) lists all its rows and scrolls.
func test_no_page_shows_more_than_max_rows_before_advanced() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_open(true)
	for slot: int in m.tab_count():
		var t: int = m.slot_tab(slot)
		if t in PlaytestMenu.UNCAPPED_TABS:
			continue
		m.set_tab(t)
		var data: int = 0
		for r: Dictionary in m.rows():
			if r["id"] == &"advanced" or r["id"] == &"reset_tab":
				break
			data += 1
		assert_int(data).override_failure_message("page %s shows %d rows before ADVANCED" % [m.tab_name(t), data]).is_less_equal(PlaytestMenu.MAX_ROWS)
		assert_int(m.rows().size()).override_failure_message("page %s shows %d rows collapsed" % [m.tab_name(t), m.rows().size()]).is_less_equal(PlaytestMenu.VIEW_ROWS)
	# the MOVE page keeps its speed-juice rows (10) behind ADVANCED, the planned relics and accessories too
	m.set_tab(0)
	assert_bool(m.rows().any(func(r: Dictionary) -> bool: return r["id"] == &"advanced")).is_true()
	assert_bool(m.rows().any(func(r: Dictionary) -> bool: return r["id"] == &"fx_run_images")).is_false()
	assert_int(m.tab_of(&"fx_run_images")).is_equal(0)  # still on the page, under ADVANCED
	# the big page: MAX_ROWS shown, the rest behind ADVANCED (4 marked + the ones past the cap), then expanding shows them and scrolls
	var hidden: int = BIG_ROWS - PlaytestMenu.MAX_ROWS
	var big: int = PlaytestMenu.REG_BASE + m.registered_tabs().find("SOUND")
	m.set_tab(big)
	assert_int(m.rows().size()).is_equal(PlaytestMenu.MAX_ROWS + 1 + 1)
	assert_str(String(m.rows()[PlaytestMenu.MAX_ROWS]["id"])).is_equal("advanced")
	assert_str(String(m.rows()[PlaytestMenu.MAX_ROWS]["value"])).is_equal("%d MORE >" % hidden)
	m.row_index = PlaytestMenu.MAX_ROWS
	m.activate()
	assert_int(m.rows().size()).is_equal(PlaytestMenu.MAX_ROWS + 1 + hidden + 1)
	assert_str(String(m.rows()[PlaytestMenu.MAX_ROWS]["value"])).is_equal("HIDE <")
	assert_int(m.max_scroll()).is_greater(0)
	assert_int(m.all_rows().size()).is_equal(BIG_ROWS)
	m.activate()  # the same row hides them again
	assert_int(m.rows().size()).is_equal(PlaytestMenu.MAX_ROWS + 2)
	# a row that sits under ADVANCED can be reached by id (the tests and the tape header use it)
	assert_bool(m.goto_row(&"t_r3_big_19")).is_true()
	assert_str(String(m.current()["id"])).is_equal("t_r3_big_19")


func test_the_f2_mouse_hovers_picks_a_row_and_changes_numbers_with_arrows_and_drags() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_open(true)
	m.set_tab(PlaytestMenu.REG_BASE + m.registered_tabs().find("SOUND"))
	var id: StringName = &"t_r3_big_2"
	# hover highlights and picks nothing
	m._gui_input(_motion(_label_pos(m.row_rect(2)), false))
	assert_int(m.hover_row).is_equal(2)
	assert_int(m.row_index).is_equal(0)
	# a click picks the row; on a number row's label it changes nothing
	m._gui_input(_button(_label_pos(m.row_rect(2)), MOUSE_BUTTON_LEFT))
	m._gui_input(_button(_label_pos(m.row_rect(2)), MOUSE_BUTTON_LEFT, false))
	assert_int(m.row_index).is_equal(2)
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(0.0)
	# the > arrow steps +5, the < arrow -5
	m._gui_input(_button(MenuWidgets.right_rect(m.row_rect(2)).get_center(), MOUSE_BUTTON_LEFT))
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(5.0)
	m._gui_input(_button(MenuWidgets.left_rect(m.row_rect(2)).get_center(), MOUSE_BUTTON_LEFT))
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(0.0)
	# a drag on the slider: press at 10 %, move to 90 %, release; later moves change nothing
	var rr: Rect2 = m.row_rect(2)
	m._gui_input(_button(_track_pos(rr, 0.1), MOUSE_BUTTON_LEFT))
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(10.0)
	m._gui_input(_motion(_track_pos(rr, 0.5), true))
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(50.0)
	m._gui_input(_motion(_track_pos(rr, 0.9), true))
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(90.0)
	m._gui_input(_motion(Vector2(rr.end.x + 4.0, rr.get_center().y), true))  # past the end: clamps to the top of the range
	assert_float(F2Tunables.get_f(id, -1.0)).is_less_equal(100.0)
	m._gui_input(_motion(_track_pos(rr, 0.9), true))
	m._gui_input(_button(_track_pos(rr, 0.9), MOUSE_BUTTON_LEFT, false))
	m._gui_input(_motion(_track_pos(rr, 0.2), true))
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(90.0)
	# the right button steps back; a number saved by the menu stays inside the row's range
	m._gui_input(_button(_label_pos(rr), MOUSE_BUTTON_RIGHT))
	assert_float(F2Tunables.get_f(id, -1.0)).is_equal(85.0)
	# a built-in number row (MOVE: RUN SPEED) drags too
	m.set_tab(0)
	assert_bool(m.goto_row(&"run_speed_px_s")).is_true()
	var run_row: Rect2 = m.row_rect(m.row_index)
	m._gui_input(_button(_track_pos(run_row, 0.0), MOUSE_BUTTON_LEFT))
	assert_float(_hero.tuning.run_speed_px_s).is_equal(60.0)
	m._gui_input(_motion(_track_pos(run_row, 1.0), true))
	m._gui_input(_button(_track_pos(run_row, 1.0), MOUSE_BUTTON_LEFT, false))
	assert_float(_hero.tuning.run_speed_px_s).is_equal(400.0)
	m.reset_row()
	assert_float(_hero.tuning.run_speed_px_s).is_equal(240.0)


func test_the_wheel_scrolls_long_pages_and_changes_nothing_else() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_open(true)
	m.set_tab(PlaytestMenu.REG_BASE + m.registered_tabs().find("SOUND"))
	assert_int(m.max_scroll()).is_equal(0)  # collapsed: the page fits the window
	m._gui_input(_button(m.row_rect(3).get_center(), MOUSE_BUTTON_WHEEL_DOWN))
	assert_int(m.scroll).is_equal(0)
	m.row_index = PlaytestMenu.MAX_ROWS
	m.activate()  # expand ADVANCED: 22 rows
	assert_int(m.rows().size()).is_equal(22)
	assert_int(m.max_scroll()).is_equal(22 - PlaytestMenu.VIEW_ROWS)
	var before: Array[float] = []
	for id: StringName in _big_ids:
		before.append(F2Tunables.get_f(id, -1.0))
	for i: int in 3:
		m._gui_input(_button(m.row_rect(4).get_center(), MOUSE_BUTTON_WHEEL_DOWN))
	assert_int(m.scroll).is_equal(3)
	assert_int(m.row_at(m.row_rect(3).get_center())).is_equal(3 + 0)  # scrolled-out rows have no rect: row 3 is the first row on screen
	assert_bool(m.row_rect(2).size == Vector2.ZERO).is_true()
	m._gui_input(_button(m.row_rect(5).get_center(), MOUSE_BUTTON_WHEEL_UP))
	assert_int(m.scroll).is_equal(2)
	for i: int in 20:
		m._gui_input(_button(m.row_rect(m.scroll + 2).get_center(), MOUSE_BUTTON_WHEEL_DOWN))
	assert_int(m.scroll).is_equal(m.max_scroll())  # stops at the end
	for i: int in 20:
		m._gui_input(_button(m.row_rect(m.scroll + 2).get_center(), MOUSE_BUTTON_WHEEL_UP))
	assert_int(m.scroll).is_equal(0)
	var after: Array[float] = []
	for id: StringName in _big_ids:
		after.append(F2Tunables.get_f(id, -1.0))
	assert_array(after).is_equal(before)  # no value moved
	# the keyboard cursor scrolls the window too
	m.row_index = 0
	for i: int in 16:
		m.move_row(1)
	assert_bool(m.row_index >= m.scroll and m.row_index < m.scroll + PlaytestMenu.VIEW_ROWS).is_true()
	m.queue_redraw()
	await get_tree().process_frame


func test_reset_tab_resets_the_advanced_rows_too_and_tape_mouse_commands_drive_the_menus() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_open(true)
	var big: int = PlaytestMenu.REG_BASE + m.registered_tabs().find("SOUND")
	m.set_tab(big)
	F2Tunables.set_value(&"t_r3_big_19", 40.0)  # an advanced row
	F2Tunables.set_value(&"t_r3_big_1", 10.0)
	m.reset_tab()
	assert_float(F2Tunables.get_f(&"t_r3_big_19", -1.0)).is_equal(0.0)
	assert_float(F2Tunables.get_f(&"t_r3_big_1", -1.0)).is_equal(0.0)
	# the tape's menu_events mouse commands: click a number's > arrow, then a drag (down, move, up) on its slider
	var rr: Rect2 = m.row_rect(1)
	var ar: Vector2 = MenuWidgets.right_rect(rr).get_center()
	m.mouse_command("click", "%d,%d" % [int(ar.x), int(ar.y)])
	assert_float(F2Tunables.get_f(&"t_r3_big_1", -1.0)).is_equal(5.0)
	var p0: Vector2 = _track_pos(rr, 0.2)
	var p1: Vector2 = _track_pos(rr, 0.8)
	m.mouse_command("down", "%d,%d" % [int(p0.x), int(p0.y)])
	assert_float(F2Tunables.get_f(&"t_r3_big_1", -1.0)).is_equal(20.0)
	m.mouse_command("mouse", "%d,%d" % [int(p1.x), int(p1.y)])
	assert_float(F2Tunables.get_f(&"t_r3_big_1", -1.0)).is_equal(80.0)
	m.mouse_command("up", "%d,%d" % [int(p1.x), int(p1.y)])
	m.mouse_command("mouse", "%d,%d" % [int(p0.x), int(p0.y)])
	assert_float(F2Tunables.get_f(&"t_r3_big_1", -1.0)).is_equal(80.0)
	assert_float(m.cursor.x).is_equal(float(int(p0.x)))
	# and the same commands reach the pause menu while it is the one that is up
	m.set_open(false)
	m.set_pause_open(true)
	var pm: PauseMenu = m.pause_menu
	var s: Vector2 = pm.row_rect(1).get_center()
	m.mouse_command("click", "%d,%d" % [int(s.x), int(s.y)])
	assert_str(String(pm.page)).is_equal("settings")
	m.set_pause_open(false)
	assert_bool(get_tree().paused).is_false()


func test_the_pad_triggers_change_pages_and_the_shoulders_change_sections() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_open(true)
	m.set_section("PLAYER")
	var pages: Array[int] = m.pages_in("PLAYER")
	assert_int(pages.size()).is_greater(2)
	var trigger: InputEventJoypadMotion = InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	_send(trigger)
	assert_int(m.tab).is_equal(pages[1])
	_send(trigger)  # still held: no new page
	assert_int(m.tab).is_equal(pages[1])
	trigger.axis_value = 0.0
	_send(trigger)
	trigger.axis_value = 1.0
	_send(trigger)
	assert_int(m.tab).is_equal(pages[2])
	var left: InputEventJoypadMotion = InputEventJoypadMotion.new()
	left.axis = JOY_AXIS_TRIGGER_LEFT
	left.axis_value = 1.0
	_send(left)
	assert_int(m.tab).is_equal(pages[1])
	var rb: InputEventJoypadButton = InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	rb.pressed = true
	_send(rb)
	assert_str(m.current_section()).is_equal("COMBAT")


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_frame", &"r60_music", &"r60_sfx"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
	return false
