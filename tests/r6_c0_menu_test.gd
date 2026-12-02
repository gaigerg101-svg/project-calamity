extends GdUnitTestSuite
## Run 06 C0: the Esc menu answers the mouse. GG (8 Nov): "clicking a button with the mouse does nothing; only Enter works."
## Root cause: the menus called set_anchors_preset(PRESET_FULL_RECT), which keeps the rect (0 x 0 for a new Control) instead of
## stretching it, so the Esc menu (and the F2 menu) had no size, the mouse never reached them and the click landed on whatever lay
## below (in the labs a full-screen background ColorRect). The old tests called _gui_input() / press() directly and never noticed.
## These tests send events through the VIEWPORT (push_input), the same GUI path the operating system's events take, and check the
## rect itself. The real-window version is tools/menu_mouse_window_check.gd (every button and slider, in a real window).

var _hero: Hero
var _menu: PlaytestMenu
var _layer: CanvasLayer
var _pm: PauseMenu
var _restarts: int = 0
var _quits: int = 0
var _labs: int = 0


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	# R58 begin: R58 FLOW (ON by default since Build 1) makes QUIT ask once; this suite proves one click on QUIT quits (OFF side; tests/r58_f_flow_test.gd holds the ON side)
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)  # the value only: no new tab
	# R58 end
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
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_menu = null
	_pm = null
	get_tree().paused = false
	GameSettings.set_value(&"master", 1.0)
	GameSettings.set_value(&"music", 1.0)
	GameSettings.set_value(&"sfx", 1.0)
	GameSettings.reset_store()
	Bridge.playtest = {}
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	F2Tunables.end_test()


## The lab's way: a CanvasLayer (layer 50) holding the PlaytestMenu, with a full-screen STOP ColorRect behind it like the labs' background.
func _setup() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	var bg_layer: CanvasLayer = CanvasLayer.new()
	bg_layer.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.size = Vector2(640, 360)  # the labs' background: mouse_filter left at STOP
	bg_layer.add_child(rect)
	_hero.get_parent().add_child(bg_layer)
	_layer = CanvasLayer.new()
	_layer.layer = 50
	_hero.get_parent().add_child(_layer)
	_menu = PlaytestMenu.new()
	_menu.hero = _hero
	_layer.add_child(_menu)
	_pm = _menu.pause_menu
	_pm.restart_handler = func() -> void: _restarts += 1
	_pm.quit_handler = func() -> void: _quits += 1
	_pm.lab_handler = func() -> void: _labs += 1  # Run 16 D: BACK TO LAB never changes the test runner's scene
	_restarts = 0
	_quits = 0
	_labs = 0
	auto_free(bg_layer)


func _mouse(pos: Vector2, button: MouseButton, pressed: bool, mask: int = 0) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = button
	e.pressed = pressed
	e.button_mask = mask
	return e


## A real click through the viewport's GUI: motion first (the pointer arrives), then press and release.
func _click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var vp: Viewport = _pm.get_viewport()
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	vp.push_input(m, true)
	vp.push_input(_mouse(pos, button, true, 1 << (int(button) - 1)), true)
	vp.push_input(_mouse(pos, button, false), true)


func _center(i: int) -> Vector2:
	return _pm.row_rect(i).get_center()


func _index_of(id: StringName) -> int:
	var rs: Array[Dictionary] = _pm.rows()
	for i: int in rs.size():
		if rs[i]["id"] == id:
			return i
	return -1


func test_menus_have_a_real_rect() -> void:
	_setup()
	await get_tree().process_frame
	assert_float(_pm.size.x).override_failure_message("the Esc menu has no width: the mouse can never reach it").is_greater_equal(640.0)
	assert_float(_pm.size.y).is_greater_equal(360.0)
	assert_float(_menu.size.x).override_failure_message("the F2 menu has no width").is_greater_equal(640.0)
	assert_float(_menu.size.y).is_greater_equal(360.0)
	# the panel is inside that rect, so a position on a button hits the menu
	_menu.set_pause_open(true)
	assert_bool(_pm.get_global_rect().has_point(_center(0))).is_true()


func test_the_five_buttons_by_a_real_click() -> void:
	_setup()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	assert_array(_pm.item_ids()).is_equal([&"resume", &"settings", &"cheats", &"lab", &"restart", &"quit"])  # Run 07 B0: CHEATS after SETTINGS
	_click(_center(1))
	assert_str(String(_pm.page)).override_failure_message("a click on SETTINGS did not open the Settings page").is_equal("settings")
	_click(_pm.back_rect().get_center())
	assert_str(String(_pm.page)).is_equal("main")
	_click(_center(2))
	assert_str(String(_pm.page)).override_failure_message("a click on CHEATS did not open the Cheats page").is_equal("cheats")
	_click(_pm.back_rect().get_center())
	assert_str(String(_pm.page)).is_equal("main")
	_click(_center(3))  # Run 16 D: BACK TO LAB is the fourth button (the handler stands in for the scene change)
	assert_int(_labs).override_failure_message("a click on BACK TO LAB").is_equal(1)
	assert_int(_restarts).is_equal(0)
	_menu.set_pause_open(false)
	_menu.set_pause_open(true)
	_click(_center(4))
	assert_int(_restarts).override_failure_message("a click on RESTART").is_equal(1)
	_menu.set_pause_open(false)
	_menu.set_pause_open(true)
	_click(_center(5))
	assert_int(_quits).override_failure_message("a click on QUIT").is_equal(1)
	_click(_center(0))
	assert_bool(_pm.is_open).override_failure_message("a click on RESUME did not close the menu").is_false()
	assert_bool(get_tree().paused).is_false()


func test_a_click_never_runs_the_row_the_keyboard_picked() -> void:
	_setup()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	# the left button is bound to attack_a: a click that is not taken by the GUI must not activate row 0 (RESUME) either
	_pm.row_index = 0
	var used: bool = _pm.handle(_mouse(Vector2(10, 10), MOUSE_BUTTON_LEFT, true))
	assert_bool(used).is_false()
	assert_bool(_pm.is_open).is_true()
	_menu.set_pause_open(false)
	_menu.set_open(true)
	_menu.row_index = 0
	var before: int = _menu.row_index
	assert_bool(_menu._handle(_mouse(Vector2(10, 10), MOUSE_BUTTON_LEFT, true))).is_false()
	assert_int(_menu.row_index).is_equal(before)


func test_settings_rows_by_a_real_click() -> void:
	_setup()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	_click(_center(1))
	assert_str(String(_pm.page)).is_equal("settings")
	# a number row: click the track at both ends and in the middle
	var i: int = _index_of(&"master")
	var rr: Rect2 = _pm.row_rect(i)
	var tr: Rect2 = MenuWidgets.track_rect(rr)
	_click(Vector2(tr.position.x + 1.0, rr.get_center().y))
	assert_float(float(_pm.value_of(&"master"))).is_equal_approx(0.0, 0.001)
	_click(Vector2(tr.position.x + tr.size.x * 0.5, rr.get_center().y))
	assert_float(float(_pm.value_of(&"master"))).is_equal_approx(0.5, 0.11)
	_click(Vector2(tr.end.x - 1.0, rr.get_center().y))
	assert_float(float(_pm.value_of(&"master"))).is_equal_approx(1.0, 0.001)
	# a drag: press at the right end, move to a quarter, release
	var vp: Viewport = _pm.get_viewport()
	var y: float = rr.get_center().y
	var a: Vector2 = Vector2(tr.end.x - 1.0, y)
	var b: Vector2 = Vector2(tr.position.x + tr.size.x * 0.25, y)
	var m0: InputEventMouseMotion = InputEventMouseMotion.new()
	m0.position = a
	vp.push_input(m0, true)
	vp.push_input(_mouse(a, MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT), true)
	for k: int in 5:
		var mm: InputEventMouseMotion = InputEventMouseMotion.new()
		mm.position = a.lerp(b, float(k + 1) / 5.0)
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(mm, true)
	vp.push_input(_mouse(b, MOUSE_BUTTON_LEFT, false), true)
	assert_float(float(_pm.value_of(&"master"))).override_failure_message("a drag along the slider").is_equal_approx(0.3, 0.11)
	assert_bool(_pm.is_dragging()).is_false()
	# the arrows
	var before: float = float(_pm.value_of(&"master"))
	_click(MenuWidgets.left_rect(rr).get_center())
	assert_float(float(_pm.value_of(&"master"))).is_less(before)
	_click(MenuWidgets.right_rect(rr).get_center())
	assert_float(float(_pm.value_of(&"master"))).is_equal_approx(before, 0.001)
	# a toggle row and MORE
	var sh: int = _index_of(&"shake")
	assert_int(sh).is_greater_equal(0)
	_click(_center(_index_of(&"more")))
	assert_bool(_pm.more_open).is_true()
	var fi: int = _index_of(&"flash_reduction")
	var f0: bool = bool(_pm.value_of(&"flash_reduction"))
	_pm.scroll = _pm.max_scroll()  # Run 35 U: three assist rows push the MORE rows out of the 12-row window: scroll to them
	await get_tree().process_frame
	_click(_center(fi))
	assert_bool(bool(_pm.value_of(&"flash_reduction"))).is_not_equal(f0)
	_click(_center(fi))
	assert_bool(bool(_pm.value_of(&"flash_reduction"))).is_equal(f0)
	_pm.scroll = 0
	await get_tree().process_frame
	_click(_center(_index_of(&"more")))
	assert_bool(_pm.more_open).is_false()


func test_header_back_button_on_scrolling_pages() -> void:
	_setup()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	assert_bool(_pm.back_rect().has_area()).override_failure_message("no < BACK on the top page").is_false()
	_click(_center(1))
	assert_bool(_pm.back_rect().has_area()).is_true()
	_click(_center(_index_of(&"controls")))
	assert_str(String(_pm.page)).is_equal("controls")
	# the key list is longer than the window: its BACK row is out of sight, the header button is not
	assert_bool(_pm.row_rect(_index_of(&"back")).has_area()).is_false()
	assert_bool(_pm.max_scroll() > 0).is_true()
	_click(_pm.back_rect().get_center())
	assert_str(String(_pm.page)).is_equal("settings")
	_click(_pm.back_rect().get_center())
	assert_str(String(_pm.page)).is_equal("main")
	# hover lights it
	_click(_center(1))
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = _pm.back_rect().get_center()
	_pm.get_viewport().push_input(m, true)
	assert_bool(_pm.hover_back).is_true()


func test_a_click_outside_the_buttons_does_nothing_and_does_not_reach_the_game() -> void:
	_setup()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	_click(Vector2(20, 20))
	assert_bool(_pm.is_open).is_true()
	assert_str(String(_pm.page)).is_equal("main")
	_click(Vector2(190, 285))  # inside the panel, below the buttons
	assert_bool(_pm.is_open).is_true()
	_click(_center(2), MOUSE_BUTTON_RIGHT)  # a right click never runs an action
	assert_int(_restarts).is_equal(0)


func test_f2_menu_is_hit_by_the_mouse() -> void:
	_setup()
	_menu.set_open(true)
	await get_tree().process_frame
	var s0: String = _menu.current_section()
	var target: int = -1
	for i: int in F2Tunables.SECTIONS.size():
		if F2Tunables.SECTIONS[i] != s0 and not _menu.pages_in(F2Tunables.SECTIONS[i]).is_empty():
			target = i
			break
	assert_int(target).is_greater_equal(0)
	var c: Vector2 = _menu.section_rect(target).get_center()
	var vp: Viewport = _menu.get_viewport()
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = c
	vp.push_input(m, true)
	vp.push_input(_mouse(c, MOUSE_BUTTON_LEFT, true, 1), true)
	vp.push_input(_mouse(c, MOUSE_BUTTON_LEFT, false), true)
	assert_str(_menu.current_section()).override_failure_message("a click on a section button did nothing").is_not_equal(s0)


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_frame"]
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
