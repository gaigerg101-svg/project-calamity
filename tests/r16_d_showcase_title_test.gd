extends GdUnitTestSuite
## Run 16 lane D: the showcase's wrapper (rooms/showcase/title.tscn): a title card, one controls card with the keys as they are bound, "Press
## any key" on each, then the chain. Esc > CHEATS > SHOWCASE opens the title, not the opening fall.

var _t: ShowcaseTitle


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # Run 60 step 0: this suite tests Run 58's title ("any key starts the game"): UI > R59 TITLE pinned OFF (ON by default since Run 59)
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)
	Loadout.test_mode = true  # Run 60 step 0: UI > R59 TITLE is ON by default since Run 59: F2 / H answer only with TEST MODE; this suite presses them as keys
	GameSettings.reset_store()
	Showcase.stop()
	InputPrompts.last = &"key"


func after_test() -> void:
	Loadout.test_mode = false  # Run 60 step 0: restored (pinned in before_test)
	if is_instance_valid(_t):
		_t.queue_free()
	_t = null
	Showcase.stop()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _open() -> ShowcaseTitle:
	_t = (load(Showcase.TITLE_SCENE) as PackedScene).instantiate() as ShowcaseTitle
	add_child(_t)
	await _wait(2)
	return _t


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func test_the_cheats_showcase_opens_the_title() -> void:
	assert_bool(ResourceLoader.exists(Showcase.TITLE_SCENE)).is_true()
	assert_str(Showcase.TITLE_SCENE).is_equal("res://rooms/showcase/title.tscn")
	var t: ShowcaseTitle = await _open()
	assert_str(String(t.card)).is_equal("title")
	assert_bool(Showcase.active).override_failure_message("the chain started before a key was pressed").is_false()


func test_any_key_goes_title_then_controls_then_the_chain() -> void:
	var t: ShowcaseTitle = await _open()
	var went: Array[int] = []
	t.start_handler = func() -> void: went.append(1)
	assert_int(t.press_shown()).is_equal(0)  # the guard: the press that opened the card does not leave it
	t._unhandled_input(_key(KEY_SPACE))
	assert_str(String(t.card)).is_equal("title")
	await _wait(ShowcaseTitle.GUARD_F + 2)
	assert_bool(t.intro_done()).is_false()  # session 4: the title's moment is still playing
	t._unhandled_input(_key(KEY_K))  # any key ends the moment at once: the whole card stands, PRESS ANY KEY shows
	assert_str(String(t.card)).is_equal("title")
	assert_bool(t.intro_done()).is_true()
	assert_int(t.letters_shown()).is_equal(ShowcaseTitle.TITLE_TEXT.length())
	assert_int(t.press_shown()).is_greater(0)
	t._unhandled_input(_key(KEY_K))  # any key
	assert_str(String(t.card)).is_equal("controls")
	assert_array(went).is_empty()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	t._unhandled_input(click)  # still inside the guard
	assert_str(String(t.card)).is_equal("controls")
	await _wait(ShowcaseTitle.GUARD_F + 2)
	t._unhandled_input(click)  # a mouse button counts
	assert_str(String(t.card)).is_equal("go")
	assert_array(went).is_equal([1])
	assert_bool(t.started).is_true()
	await _wait(ShowcaseTitle.GUARD_F + 2)
	t._unhandled_input(_key(KEY_SPACE))  # nothing more to start
	assert_array(went).is_equal([1])


func test_the_controls_card_shows_every_key_as_it_is_bound_and_fits_its_panel() -> void:
	var rows: Array[Array] = ShowcaseTitle.control_rows()
	assert_int(rows.size()).is_equal(ShowcaseTitle.ROWS.size())
	for r: Array in rows:
		assert_str(String(r[1])).override_failure_message("%s has no key" % r[0]).is_not_equal("-")
		assert_str(String(r[1])).is_not_empty()
	assert_str(String(rows[0][2])).override_failure_message("MOVE shows both directions").is_not_empty()
	assert_str(ShowcaseTitle.key_of(&"jump")).is_equal(GameSettings.binding_text(&"jump", &"key"))
	var last_y: float = ShowcaseTitle.PANEL.position.y + 38.0 + float(rows.size() - 1) * 20.0 + 10.0
	assert_float(last_y).override_failure_message("the rows run into the panel's footer").is_less(ShowcaseTitle.PANEL.end.y - 30.0)
	assert_float(ShowcaseTitle.PANEL.end.y).is_less(298.0)  # PRESS ANY KEY sits clear under it
	var t: ShowcaseTitle = await _open()
	t.card = &"controls"
	t._face.queue_redraw()
	await get_tree().process_frame  # the draw path runs without an error
	t.card = &"title"
	t.card_f = 60
	t._face.queue_redraw()
	await get_tree().process_frame


func test_the_title_is_a_moment_under_4_seconds_the_eye_then_the_ribbon_then_the_letters_then_press_any_key() -> void:
	assert_int(ShowcaseTitle.INTRO_F).is_less(240)
	assert_int(ShowcaseTitle.T_SPARK).is_less(ShowcaseTitle.T_CORE)
	assert_int(ShowcaseTitle.T_CORE).is_less(ShowcaseTitle.T_RIBBON)
	assert_int(ShowcaseTitle.T_LETTERS + ShowcaseTitle.TITLE_TEXT.length() * ShowcaseTitle.LETTER_F).is_less_equal(ShowcaseTitle.T_SUB)
	var t: ShowcaseTitle = await _open()
	t.card_f = 4
	assert_int(t.eye_stage()).is_equal(0)  # black
	assert_int(t.ribbon_px()).is_equal(0)
	assert_int(t.letters_shown()).is_equal(0)
	t.card_f = ShowcaseTitle.T_SPARK + 1
	assert_int(t.eye_stage()).is_equal(1)  # the spark
	t.card_f = ShowcaseTitle.T_CORE + 1
	assert_int(t.eye_stage()).is_equal(2)  # the lit core
	assert_int(t.ribbon_px()).is_equal(0)
	t.card_f = ShowcaseTitle.T_RIBBON + ShowcaseTitle.RIBBON_F / 2
	assert_int(t.ribbon_px()).is_between(100, 124)  # half way across
	assert_int(t.letters_shown()).is_equal(0)
	t.card_f = ShowcaseTitle.T_LETTERS + ShowcaseTitle.LETTER_F * 5
	assert_int(t.ribbon_px()).is_equal(ShowcaseTitle.RULE_HALF * 2)  # the rule is drawn before the sixth letter
	assert_int(t.letters_shown()).is_equal(6)
	assert_int(t.press_shown()).is_equal(0)
	t.card_f = ShowcaseTitle.INTRO_F
	assert_bool(t.intro_done()).is_true()
	assert_int(t.press_shown()).is_greater(0)
	for f: int in [22, 30, 50, 90, 130, 160]:  # the draw path runs at every stage without an error
		t.card_f = f
		t._face.queue_redraw()
		await get_tree().process_frame
