extends GdUnitTestSuite
## The playtest menu (docs/kickoff/V3_DAY_01.md section 3). Real key, pad and action events go through the menu's own
## input handler; the menu finds the hero by group and talks to it only through public calls.

var _hero: Hero
var _menu: PlaytestMenu


func before_test() -> void:
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE is ON by default: F1 / F2 / F3 answer only with TEST MODE; this suite presses them as keys
	GameSettings.reset_store()


func after_test() -> void:
	Loadout.test_mode = false  # Run 59 flip: restored (pinned in before_test)
	F2Tunables.end_test()
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.set_value(&"frame_step", false, false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	GameSettings.reset_to_default_inputs()
	GameSettings.reset_store()
	Bridge.playtest = {}
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null


func _key(code: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	e.echo = echo
	return e


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	return e


func _action(name_: StringName) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = name_
	e.pressed = true
	return e


func _send(e: InputEvent) -> void:
	_menu._unhandled_input(e)


func _setup() -> PlaytestMenu:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	F2Tunables.clear_for_test()  # Night 02: the hero registers its ANIM rows as an F2 tab; these tests are about the six built-in tabs
	_menu = PlaytestMenu.new()  # no hero set: it finds the hero by group
	_hero.get_parent().add_child(_menu)
	return _menu


## Opens the row's page (expanding ADVANCED when the row sits under it) and selects the row. `on_tab` picks the page for ids every
## page has (reset_tab: its row is the last one).
func _select(id: StringName, on_tab: int = -1) -> void:
	if id == &"reset_tab" and on_tab < 0:
		on_tab = _menu.tab
	if on_tab >= 0:
		_menu.set_tab(on_tab)
		_menu.row_index = _menu.rows().size() - 1
	else:
		assert_bool(_menu.goto_row(id)).override_failure_message("no page has %s" % id).is_true()
	assert_bool(_menu.current()["id"] == id).override_failure_message("row %s not reachable" % id).is_true()


## Walks the pause menu's rows (down key presses) to a row id.
func _pause_goto(pm: PauseMenu, id: StringName) -> void:
	var guard: int = 0
	while pm.current()["id"] != id and guard < 40:
		_send(_action(&"move_down"))
		guard += 1
	assert_bool(pm.current()["id"] == id).override_failure_message("pause row %s not reachable (page %s)" % [id, pm.page]).is_true()



func test_f2_opens_the_test_menu_paused_and_esc_and_pad_start_open_the_pause_menu_instead() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	assert_bool(m.is_open).is_false()
	# F2 is the test menu (Run 03 B1); Esc / pad Start / the pause action are the player pause menu
	_send(_key(KEY_F2))
	assert_bool(m.is_open).is_true()
	assert_bool(m.pause_menu.is_open).is_false()
	assert_bool(get_tree().paused).is_true()  # the game is paused: physics frame counting stops
	assert_object(m.hero).is_same(_hero)
	assert_bool(_hero.input.enabled).is_false()
	_send(_key(KEY_F2, true, true))  # an OS key repeat does nothing
	assert_bool(m.is_open).is_true()
	_send(_key(KEY_F2))  # the same key closes it again (top level: back = close)
	assert_bool(m.is_open).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_bool(_hero.input.enabled).is_true()
	for opener: InputEvent in [_key(KEY_ESCAPE), _pad(JOY_BUTTON_START)]:
		_send(opener)
		assert_bool(m.pause_menu.is_open).override_failure_message("the pause menu did not open on %s" % opener.as_text()).is_true()
		assert_bool(m.is_open).is_false()
		assert_bool(get_tree().paused).is_true()
		assert_bool(_hero.input.enabled).is_false()
		_send(opener)  # the same button closes it again (top page: back = resume)
		assert_bool(m.pause_menu.is_open).is_false()
		assert_bool(get_tree().paused).is_false()
		assert_bool(_hero.input.enabled).is_true()
	_send(_key(KEY_F2))
	_send(_pad(JOY_BUTTON_B))  # pad B goes back (closes the F2 menu at the top level)
	assert_bool(m.is_open).is_false()
	# F2 while the pause menu is up waits; Esc inside F2 closes F2 (it does not open the pause menu)
	_send(_key(KEY_ESCAPE))
	_send(_key(KEY_F2))
	assert_bool(m.is_open).is_false()
	_send(_key(KEY_ESCAPE))
	_send(_key(KEY_F2))
	_send(_key(KEY_ESCAPE))
	assert_bool(m.is_open).is_false()
	assert_bool(m.pause_menu.is_open).is_false()


func test_hero_ticks_stop_while_open_and_run_again_after() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	var t0: int = _hero.tick
	for i: int in 5:
		await get_tree().physics_frame
	assert_int(_hero.tick).is_equal(t0)
	_send(_key(KEY_F2))
	for i: int in 3:
		await get_tree().physics_frame
	assert_int(_hero.tick).is_greater(t0)


func test_q_e_tab_lb_rb_and_1_to_6_switch_sections_and_pages_and_each_page_keeps_its_row() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	# the six built-in pages with no registered tab: PLAYER (MOVE, RELICS), COMBAT (WEAPONS), WORLD (WORLD), CHEATS (CHEATS)
	assert_int(m.tab).is_equal(0)
	assert_str(m.current_section()).is_equal("PLAYER")
	_send(_key(KEY_E))
	assert_int(m.tab).is_equal(1)
	assert_str(m.current_section()).is_equal("COMBAT")
	_send(_key(KEY_Q))
	assert_int(m.tab).is_equal(0)
	_send(_key(KEY_Q))
	assert_str(m.current_section()).is_equal("CHEATS")  # wraps (SOUND and BOSSES have no page here)
	assert_int(m.tab).is_equal(3)
	_send(_pad(JOY_BUTTON_RIGHT_SHOULDER))
	assert_str(m.current_section()).is_equal("PLAYER")
	_send(_pad(JOY_BUTTON_RIGHT_SHOULDER))
	assert_str(m.current_section()).is_equal("COMBAT")
	_send(_pad(JOY_BUTTON_LEFT_SHOULDER))
	assert_str(m.current_section()).is_equal("PLAYER")
	# Tab walks the pages of the section: MOVE -> RELICS -> MOVE; Shift+Tab and PageUp go back
	_send(_key(KEY_TAB))
	assert_int(m.tab).is_equal(2)
	_send(_key(KEY_TAB))
	assert_int(m.tab).is_equal(0)
	_send(_key(KEY_PAGEDOWN))
	assert_int(m.tab).is_equal(2)
	_send(_key(KEY_PAGEUP))
	assert_int(m.tab).is_equal(0)
	# the number keys jump to a section (a section with no page does nothing)
	_send(_key(KEY_2))
	assert_int(m.tab).is_equal(1)
	_send(_key(KEY_3))
	assert_int(m.tab).is_equal(1)
	_send(_key(KEY_6))
	assert_int(m.tab).is_equal(3)
	_send(_key(KEY_4))
	assert_int(m.tab).is_equal(4)
	# the last row of each page is remembered
	_send(_key(KEY_1))
	_send(_action(&"move_down"))
	_send(_action(&"move_down"))
	_send(_key(KEY_6))
	_send(_action(&"move_down"))
	_send(_key(KEY_1))
	assert_int(m.row_index).is_equal(2)
	_send(_key(KEY_6))
	assert_int(m.row_index).is_equal(1)
	# Q and E are menu keys while it is open: the hero did not grapple
	assert_bool(_hero.grapple.phase == Grapple.PHASE_NONE).is_true()


func test_a_row_changes_with_left_right_and_r_or_pad_y_resets_it_and_reset_tab_resets_all() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	_select(&"run_speed_px_s")
	var base: float = _hero.tuning.run_speed_px_s
	_send(_action(&"move_right"))
	_send(_action(&"move_right"))
	assert_float(_hero.tuning.run_speed_px_s).is_equal_approx(base + 12.0, 0.001)
	assert_bool(m.is_default(&"run_speed_px_s")).is_false()
	_send(_key(KEY_R))
	assert_float(_hero.tuning.run_speed_px_s).is_equal_approx(base, 0.001)
	_send(_action(&"move_left"))
	_send(_pad(JOY_BUTTON_Y))
	assert_float(_hero.tuning.run_speed_px_s).is_equal_approx(base, 0.001)
	# the preset row: Crisp is the default (Day 02)
	_select(&"preset")
	assert_str(String(m.current()["value"])).is_equal("CRISP")
	_send(_action(&"move_right"))
	assert_str(_hero.preset_id).is_equal("momentum")
	_select(&"jump_sustain_f")
	_send(_action(&"move_right"))
	_select(&"reset_tab")
	_send(_action(&"jump"))
	assert_str(_hero.preset_id).is_equal(Hero.DEFAULT_PRESET)
	assert_bool(m.is_default(&"jump_sustain_f")).is_true()
	# every value row says its default
	_select(&"run_speed_px_s")
	assert_str(m.default_line(m.current())).is_equal("DEFAULT: 240")


func test_a_relic_toggles_and_planned_rows_are_greyed_with_their_idea() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	_select(&"rampart")
	_send(_action(&"jump"))
	assert_bool(_hero.relics.has(&"rampart")).is_true()
	assert_str(String(m.current()["value"])).is_equal("ON")
	_send(_action(&"attack_a"))
	assert_bool(_hero.relics.has(&"rampart")).is_false()
	_select(&"sigh")
	_send(_action(&"move_right"))
	assert_bool(_hero.has_double_jump).is_true()
	_select(&"talons")  # (Night 02 A2: the wings are built, the glide skill; the talons are still a later block); planned rows sit under ADVANCED
	_send(_action(&"jump"))
	assert_bool(_hero.relics.has(&"talons")).is_false()
	assert_str(String(m.current()["value"])).is_equal("PLANNED")
	assert_str(String(m.current()["desc"])).is_equal("wall grip and wall jump")
	assert_object(m.value_color(m.current())).is_equal(PlaytestMenu.DIM)
	# all 5 relics and the 11 accessories are listed (the full game's list), the planned ones under ADVANCED
	var ids: Array = m.all_rows().map(func(r: Dictionary) -> StringName: return r["id"])
	for id: StringName in RelicSet.IDS:
		assert_bool(ids.has(id)).is_true()
	for a: Array in PlaytestMenu.ACCESSORIES:
		assert_bool(ids.has(a[0])).is_true()


func test_cheats_god_refill_hitboxes_input_overlay() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	_select(&"god")
	_send(_action(&"jump"))
	assert_bool(_hero.invulnerable).is_true()
	_hero.hp = 1
	_select(&"refill_hp")
	_send(_action(&"jump"))
	assert_int(_hero.hp).is_equal(_hero.max_hp)
	_select(&"show_hitboxes")
	_send(_action(&"jump"))
	assert_bool(is_instance_valid(m._overlay)).is_true()
	_select(&"input_overlay")
	_send(_action(&"jump"))
	assert_bool(bool(m.value_of(&"input_overlay"))).is_true()
	_send(_key(KEY_F2))
	for i: int in 3:
		await get_tree().physics_frame
	_hero.invulnerable = false  # another system clears it: god mode puts it back next tick
	await get_tree().physics_frame
	assert_bool(_hero.invulnerable).is_true()
	assert_dict(Bridge.playtest).contains_keys(["god", "show_hitboxes", "input_overlay"])
	assert_dict(Bridge.header()["playtest"] as Dictionary).contains_keys(["god"])
	_send(_key(KEY_F2))
	_select(&"reset_tab", 3)
	_send(_action(&"jump"))
	assert_bool(_hero.invulnerable).is_false()
	assert_bool(is_instance_valid(m._overlay) and not m._overlay.is_queued_for_deletion()).is_false()


func test_hitbox_overlay_finds_the_hero_hurtbox_and_a_live_hitbox() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_value(&"show_hitboxes", true)
	await get_tree().process_frame
	assert_bool(is_instance_valid(m._overlay)).is_true()
	var boxes: Array[Hitbox] = m._overlay.hitboxes()
	assert_bool(boxes.has(_hero.combat.hitbox)).is_true()
	var hurts: Array[Node] = get_tree().get_nodes_in_group(Hurtbox.GROUP)
	assert_bool(hurts.has(_hero.combat.hurtbox)).is_true()
	assert_vector(m._overlay.scale).is_equal(Vector2.ONE)


func test_frame_step_runs_exactly_one_physics_tick_per_press() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	_select(&"frame_step")
	_send(_action(&"jump"))
	_send(_key(KEY_F2))  # closes, but the game stays paused
	assert_bool(get_tree().paused).is_true()
	var t0: int = _hero.tick
	for i: int in 4:
		await get_tree().physics_frame
	assert_int(_hero.tick).is_equal(t0)
	for press: int in 3:
		_send(_key(KEY_F6))
		_send(_key(KEY_F6))  # a second press inside the same tick does not add a tick
		for i: int in 4:
			await get_tree().physics_frame
		assert_int(_hero.tick).override_failure_message("press %d" % press).is_equal(t0 + press + 1)
		assert_bool(get_tree().paused).is_true()
	assert_int(m.pause_ctl.steps).is_equal(3)
	assert_float(Engine.time_scale).is_equal(1.0)
	m.set_value(&"frame_step", false)
	assert_bool(get_tree().paused).is_false()


## Run 03 B1: key rebinding moved from the F2 controls page to the Esc menu (Settings > Controls). Same rules, same GameSettings.
func test_rebind_with_a_conflict_warns_and_r_and_reset_restore_the_defaults() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	var pm: PauseMenu = m.pause_menu
	_send(_key(KEY_ESCAPE))
	assert_bool(pm.is_open).is_true()
	_pause_goto(pm, &"settings")
	_send(_action(&"jump"))
	_pause_goto(pm, &"controls")
	_send(_action(&"jump"))  # Settings > Controls
	assert_str(String(pm.page)).is_equal("controls")
	_pause_goto(pm, &"jump")
	assert_str(String(pm.current()["value"])).is_equal("SPACE / - / PAD A")  # Run 11 D: key / mouse / pad
	_send(_action(&"jump"))
	assert_str(String(pm.waiting_bind)).is_equal("jump")
	_send(_key(KEY_J))  # J is attack A
	assert_str(String(pm.waiting_bind)).is_equal("")
	var keys: Array[int] = []
	for e: InputEvent in InputMap.action_get_events(&"jump"):
		if e is InputEventKey:
			keys.append(int((e as InputEventKey).physical_keycode))
	assert_array(keys).is_equal([int(KEY_J)])
	assert_str(pm.warning).is_equal("J IS ALSO ATTACK")
	# a pad button rebinds the pad side only
	_send(_action(&"jump"))
	_send(_pad(JOY_BUTTON_Y))
	assert_str(String(pm.current()["value"])).is_equal("J / - / PAD Y")  # Run 11 D: key / mouse / pad
	# R: this action back to its defaults
	_send(_key(KEY_R))
	assert_str(String(pm.current()["value"])).is_equal("SPACE / - / PAD A")  # Run 11 D: key / mouse / pad
	# Esc while waiting cancels without a change
	_send(_action(&"jump"))
	_send(_key(KEY_ESCAPE))
	assert_str(String(pm.waiting_bind)).is_equal("")
	assert_bool(pm.is_open).is_true()
	# reset controls, then Esc goes back to Settings, then to the top page, then closes
	_send(_action(&"jump"))
	_send(_key(KEY_K))
	_pause_goto(pm, &"reset_controls")
	_send(_action(&"jump"))
	assert_str(GameSettings.binding_text(&"jump", &"key")).is_equal("SPACE")
	_send(_key(KEY_ESCAPE))
	assert_str(String(pm.page)).is_equal("settings")
	assert_str(String(pm.current()["id"])).is_equal("controls")
	_send(_key(KEY_ESCAPE))
	assert_str(String(pm.page)).is_equal("main")
	_send(_key(KEY_ESCAPE))
	assert_bool(pm.is_open).is_false()
	assert_bool(get_tree().paused).is_false()


## Run 03 B1: the player settings live on the Esc menu's Settings page (the rarely used ones under MORE).
func test_options_are_static_settings_other_systems_read() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	var pm: PauseMenu = m.pause_menu
	assert_float(GameSettings.shake_strength()).is_equal(1.0)
	assert_float(GameSettings.hitstop_strength()).is_equal(1.0)
	assert_bool(GameSettings.flash_reduction()).is_false()
	assert_bool(GameSettings.hold_to_repeat()).is_true()
	_send(_key(KEY_ESCAPE))
	_pause_goto(pm, &"settings")
	_send(_action(&"jump"))
	_pause_goto(pm, &"shake")
	_send(_action(&"move_left"))
	assert_float(GameSettings.shake_strength()).is_equal(0.75)
	_pause_goto(pm, &"more")
	_send(_action(&"jump"))  # MORE opens the rarely used rows
	_pause_goto(pm, &"flash_reduction")
	_send(_action(&"jump"))
	assert_bool(GameSettings.flash_reduction()).is_true()
	_pause_goto(pm, &"hold_repeat")
	_send(_action(&"jump"))
	assert_bool(GameSettings.hold_to_repeat()).is_false()
	assert_bool(_hero.combat.get_option(&"repeat_ferrum")).is_false()  # the default for every type follows
	_pause_goto(pm, &"window_scale")
	assert_str(String(pm.current()["value"])).is_equal("x3  1920x1080")
	assert_bool(GameSettings.live()).is_false()  # headless: nothing is read from or written to user://settings.cfg
	# back to the defaults one row at a time (R)
	for id: StringName in [&"shake", &"flash_reduction", &"hold_repeat"]:
		_pause_goto(pm, id)
		_send(_key(KEY_R))
	assert_float(GameSettings.shake_strength()).is_equal(1.0)
	assert_bool(_hero.combat.get_option(&"repeat_ferrum")).is_true()


func test_a_tape_header_sets_playtest_values_and_the_world_tab_teleports() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.apply_values({"god": true, "slot_a": "arcanum", "run_speed_px_s": 120, "rampart": true, "preset": "crisp"})
	assert_bool(_hero.invulnerable).is_true()
	assert_str(String(_hero.combat.slots[&"a"])).is_equal("arcanum")
	assert_str(_hero.preset_id).is_equal("crisp")
	assert_float(_hero.tuning.run_speed_px_s).is_equal(120.0)  # after the preset, so it sticks
	assert_bool(_hero.relics.has(&"rampart")).is_true()
	assert_dict(m.changes()).contains_keys(["god", "run_speed_px_s"])
	# strips stand on the lab floor (row 28 of the map = y 448)
	for s: Array in PlaytestMenu.STRIPS:
		assert_float(m.strip_floor_y(int(s[2]))).override_failure_message(String(s[1])).is_equal(448.0)
	m._place(Vector2(400.0, 448.0))
	assert_vector(_hero.global_position).is_equal(Vector2(400.0, 448.0))
	assert_vector(_hero.last_safe_pos).is_equal(Vector2(400.0, 448.0))


func test_the_mouse_picks_sections_pages_and_rows() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	m.click(m.tab_rect(2).get_center())  # RELICS is the second page of PLAYER
	assert_int(m.tab).is_equal(2)
	m.click(m.row_rect(0).get_center())  # left click on RAMPART toggles it
	assert_bool(_hero.relics.has(&"rampart")).is_true()
	m.click(m.row_rect(0).get_center(), MOUSE_BUTTON_RIGHT)
	assert_bool(_hero.relics.has(&"rampart")).is_false()
	assert_int(m.row_at(m.row_rect(1).get_center())).is_equal(1)
	m.click(m.section_rect(1).get_center())  # COMBAT
	assert_int(m.tab).is_equal(1)
	assert_str(m.current_section()).is_equal("COMBAT")


func test_every_page_fits_one_screen_in_the_pixel_font_and_palette_colours() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	for t: int in PlaytestMenu.TABS.size():
		m.set_tab(t)
		assert_int(m.per_column()).override_failure_message("tab %d" % t).is_less_equal(PlaytestMenu.VIEW_ROWS)
		var last: Rect2 = m.row_rect(mini(m.rows().size(), PlaytestMenu.VIEW_ROWS) - 1)
		assert_float(last.end.y).is_less_equal(m.desc_top())
		assert_str(String(m.rows()[m.rows().size() - 1]["id"])).is_equal("reset_tab")  # every page has "reset tab"
	assert_bool(PlaytestMenu.PANEL.end.x <= 640.0 and PlaytestMenu.PANEL.end.y <= 360.0).is_true()
	assert_vector(m.scale).is_equal(Vector2.ONE)
	assert_float(m.rotation).is_equal(0.0)
	assert_int(PlaytestMenu.SIZE).is_equal(16)
	var f: FontFile = DamageNumber.pixel_font()
	assert_int(f.antialiasing).is_equal(TextServer.FONT_ANTIALIASING_NONE)
	var pal: Array[String] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	for e: Dictionary in ((parsed as Dictionary)["master"] as Array):
		pal.append(String(e["hex"]).trim_prefix("#").to_lower())
	for c: Color in [PlaytestMenu.INK, PlaytestMenu.BG, PlaytestMenu.DUSK, PlaytestMenu.GOLD, PlaytestMenu.GOLD_LOW,
			PlaytestMenu.CREAM, PlaytestMenu.SOFT, PlaytestMenu.DIM, PlaytestMenu.WARN, HitboxOverlay.HIT,
			HitboxOverlay.HURT, HitboxOverlay.HERO_HURT, PauseMenu.INK, PauseMenu.BG, PauseMenu.DUSK, PauseMenu.GOLD,
			PauseMenu.GOLD_LOW, PauseMenu.CREAM, PauseMenu.SOFT, PauseMenu.DIM, PauseMenu.WARN, MenuWidgets.INK, MenuWidgets.CREAM]:
		assert_bool(pal.has(c.to_html(false).to_lower())).override_failure_message("#%s not in the palette" % c.to_html(false)).is_true()


func test_lab_menu_is_the_playtest_menu() -> void:
	var lm: LabMenu = LabMenu.new()
	assert_bool(lm is PlaytestMenu).is_true()
	lm.free()


# ------------------------------------------------------------------ Day 01 wave-close review fixes
func _stick(value: float, axis: JoyAxis = JOY_AXIS_LEFT_Y) -> InputEventJoypadMotion:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


func _rm(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Review 8: pad B is back AND dash; Space, J and the left click close some rows AND jump or attack. A button held
## through the close must never fire: the menu's lock stays on until every hero action is released.
func test_a_button_held_through_the_close_never_fires() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	for held: StringName in [&"dash", &"jump", &"attack_a"]:
		_send(_key(KEY_F2))
		assert_bool(m.is_open).is_true()
		Input.action_press(held)
		if held == &"dash":
			_send(_pad(JOY_BUTTON_B))
		else:
			_send(_key(KEY_ESCAPE))
		assert_bool(m.is_open).is_false()
		assert_bool(get_tree().paused).is_false()
		assert_bool(_hero.input.enabled).override_failure_message("unlocked while %s is held" % held).is_false()
		for i: int in 3:
			await get_tree().physics_frame
			var st: String = String(_hero.state)
			assert_bool(st in ["dash", "attack", "jumpsquat", "air"]) \
				.override_failure_message("%s fired after the close (state %s)" % [held, st]).is_false()
		Input.action_release(held)
		await get_tree().physics_frame
		await get_tree().physics_frame
		assert_bool(_hero.input.enabled).is_true()
	# input works again: a fresh jump press jumps
	Input.action_press(&"jump")
	var jumped: bool = false
	for i: int in 8:
		await get_tree().physics_frame
		jumped = jumped or _hero.state in [&"jumpsquat", &"air"]
	Input.action_release(&"jump")
	assert_bool(jumped).is_true()


## Review 9: the last row of each page survives a close and a reopen.
func test_the_last_row_survives_a_close_and_a_reopen() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	for i: int in 3:
		_send(_action(&"move_down"))
	_send(_key(KEY_ESCAPE))
	_send(_key(KEY_F2))
	assert_int(m.tab).is_equal(0)
	assert_int(m.row_index).is_equal(3)
	_send(_key(KEY_E))  # COMBAT
	_send(_action(&"move_down"))
	_send(_action(&"move_down"))
	_send(_key(KEY_ESCAPE))
	_send(_key(KEY_F2))
	assert_int(m.tab).is_equal(1)
	assert_int(m.row_index).is_equal(2)
	_send(_key(KEY_Q))  # back to PLAYER, on the page used last
	assert_int(m.tab).is_equal(0)
	assert_int(m.row_index).is_equal(3)


## Review 10: HOLD TO REPEAT off reaches the next hero (a relaunch or WORLD > COMBAT LAB makes a new HeroCombat whose
## repeat_<type> options start on).
func test_hold_to_repeat_off_reaches_a_new_hero_after_a_scene_change() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_value(&"hold_repeat", false)
	assert_bool(_hero.combat.get_option(&"repeat_ferrum")).is_false()
	m.queue_free()
	_menu = null
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	var m2: PlaytestMenu = _setup()
	await get_tree().physics_frame
	assert_bool(GameSettings.hold_to_repeat()).is_false()
	for t: StringName in [&"ferrum", &"sagitta", &"arcanum"]:
		var rid: StringName = StringName("repeat_" + String(t))
		assert_bool(_hero.combat.get_option(rid)).override_failure_message("%s still repeats" % rid).is_false()
		assert_bool(m2.is_default(rid)).is_true()  # the Weapons rows do not read "(CHANGED)"


## Review 11: saving and loading for real (a persisting ConfigStore on disk), and frame step is never saved.
func test_settings_and_playtest_values_survive_a_relaunch() -> void:
	var sp: String = "user://test_settings.cfg"
	var pp: String = "user://test_playtest.cfg"
	_rm(sp)
	_rm(pp)
	GameSettings.reset_store(ConfigStore.new(sp, true))
	GameSettings.set_value(&"shake", 0.5)
	GameSettings.rebind(&"jump", _key(KEY_J))
	assert_bool(FileAccess.file_exists(sp)).is_true()
	GameSettings.reset_store(ConfigStore.new(sp, true))  # a relaunch: a fresh store reads the file
	assert_float(GameSettings.shake_strength()).is_equal(0.5)
	InputMap.action_erase_events(&"jump")
	for e: InputEvent in GameSettings.default_events(&"jump"):
		InputMap.action_add_event(&"jump", e)
	assert_str(GameSettings.binding_text(&"jump", &"key")).is_equal("SPACE")
	GameSettings.set_inputs_from_config()
	assert_str(GameSettings.binding_text(&"jump", &"key")).is_equal("J")
	GameSettings.reset_to_default_inputs()
	GameSettings.reset_store()
	# the playtest values
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	var m: PlaytestMenu = PlaytestMenu.new()
	m.store = ConfigStore.new(pp, true)
	_hero.get_parent().add_child(m)
	await get_tree().physics_frame
	m.set_value(&"rampart", true)
	m.set_value(&"frame_step", true)
	assert_bool(m.store.has_section_key("playtest", "rampart")).is_true()
	assert_bool(m.store.has_section_key("playtest", "frame_step")).is_false()
	m.set_value(&"frame_step", false, false)
	m.queue_free()
	await get_tree().physics_frame
	_hero.relics.set_on(&"rampart", false)
	_menu = PlaytestMenu.new()
	_menu.store = ConfigStore.new(pp, true)
	_hero.get_parent().add_child(_menu)
	await get_tree().physics_frame
	assert_bool(_hero.relics.has(&"rampart")).is_true()
	assert_bool(bool(_menu.value_of(&"frame_step"))).is_false()
	_menu.store = null
	_rm(sp)
	_rm(pp)


## Review 14: one stick flick (one motion event per value change) moves exactly one row; a second push moves one more.
func test_one_stick_flick_moves_one_row() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_send(_key(KEY_F2))
	var r0: int = m.row_index
	for v: float in [0.2, 0.55, 0.7, 0.9, 1.0]:
		_send(_stick(v))
	assert_int(m.row_index).is_equal(r0 + 1)
	_send(_stick(0.0))
	_send(_stick(0.8))
	assert_int(m.row_index).is_equal(r0 + 2)
	for v: float in [0.3, -0.4, -0.7, -1.0]:
		_send(_stick(v))
	assert_int(m.row_index).is_equal(r0 + 1)


## Review 15a: an F9 tape carries every non-default menu value except Options, so it replays with the same weapons and
## accessories.
func test_a_recorded_tape_round_trips_slot_a_and_the_brooch() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	assert_bool(m._has_option(&"brooch")).override_failure_message("the Brooch is not built in the lab hero").is_true()
	m.set_value(&"slot_a", &"sagitta", false)
	m.set_value(&"brooch", true, false)
	m.set_value(&"repeat_arcanum", false, false)
	var ch: Dictionary = m.changes()
	assert_str(String(ch.get("slot_a", ""))).is_equal("sagitta")
	assert_bool(bool(ch.get("brooch", false))).is_true()
	assert_bool(ch.has("repeat_arcanum")).is_true()
	assert_bool(ch.has("shake")).is_false()  # Options are the player's own settings, never in a tape
	assert_dict(Bridge.header()["playtest"] as Dictionary).contains_keys(["slot_a", "brooch"])
	var back: Dictionary = JSON.parse_string(JSON.stringify(ch)) as Dictionary
	m.queue_free()
	_menu = null
	MoveKit.drop(_hero)
	await get_tree().physics_frame
	var m2: PlaytestMenu = _setup()
	await get_tree().physics_frame
	assert_str(String(_hero.combat.slots[&"a"])).is_equal("ferrum")
	m2.apply_values(back)
	assert_str(String(_hero.combat.slots[&"a"])).is_equal("sagitta")
	assert_bool(_hero.combat.get_option(&"brooch")).is_true()
	assert_bool(_hero.combat.get_option(&"repeat_arcanum")).is_false()


## Day 02 showcase cut (GG, 7 Nov): sword + magic only. Sagitta and Umbra are not offered by the weapon slots or the Weapons tab and
## slot B starts on Arcanum; the code, the attack data and set_slot() still take them (the tests and tapes need them).
## Run 09 A1 (GG, 9 Nov: sword + magic + bow): the bow is back; only the daggers stay hidden.
func test_the_showcase_hides_umbra_from_the_slots_and_rows() -> void:
	HeroCombat.showcase_only = true  # Night 02 A4: the bow and the daggers are back by default; the showcase switch still hides them
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	assert_array(HeroCombat.shown_types()).is_equal([&"ferrum", &"arcanum", &"sagitta"])
	assert_array(m.choices(&"slot_a")).is_equal([&"ferrum", &"arcanum", &"sagitta"])
	assert_int(m.tab_of(&"slot_b")).is_equal(-1)  # Night 02 A2: one weapon in hand, no second slot row
	# the weapon keys (weapon_1..4 in HeroCombat, tests/a2_mana_test.gd): sword and magic are offered, the bow and daggers are not
	assert_bool(_hero.combat.select_weapon(&"arcanum")).is_true()
	assert_bool(_hero.combat.select_weapon(&"umbra")).is_false()
	assert_str(String(_hero.combat.slots[&"a"])).is_equal("arcanum")
	assert_bool(_hero.combat.select_weapon(&"sagitta")).is_true()
	assert_bool(_hero.combat.select_weapon(&"ferrum")).is_true()
	assert_str(String(_hero.combat.slots[&"a"])).is_equal("ferrum")
	# no bow or dagger rows on any tab
	for id: StringName in [&"repeat_umbra"]:
		assert_int(m.tab_of(id)).override_failure_message("%s is still in the menu" % id).is_equal(-1)
	assert_int(m.tab_of(&"repeat_ferrum")).is_greater_equal(0)
	assert_int(m.tab_of(&"repeat_arcanum")).is_greater_equal(0)
	# the code stays: a test or a tape can still put a bow or daggers in a slot
	_hero.combat.set_slot(&"a", &"sagitta")
	assert_str(String(_hero.combat.slots[&"a"])).is_equal("sagitta")
	HeroCombat.showcase_only = false


## Review 15b: a rebind onto a lab hotkey warns too (G toggles awakened, F9 records a tape while the menu is closed).
func test_a_rebind_onto_a_lab_hotkey_warns() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	var pm: PauseMenu = m.pause_menu
	_send(_key(KEY_ESCAPE))
	_pause_goto(pm, &"settings")
	_send(_action(&"jump"))
	_pause_goto(pm, &"controls")
	_send(_action(&"jump"))
	_pause_goto(pm, &"jump")
	_send(_action(&"jump"))
	_send(_key(KEY_H))
	assert_str(pm.warning).is_equal("H IS ALSO AWAKENED")  # Run 12 D: the lab's awakened key moved off G (the skill key)
	assert_array(GameSettings.conflicts(&"jump", _key(KEY_F9))).contains([&"TAPE RECORD"])
	assert_array(GameSettings.conflicts(&"jump", _key(KEY_2))).contains([&"SLOT A SAGITTA"])
	assert_array(GameSettings.conflicts(&"pause", _key(KEY_F2))).is_empty()


