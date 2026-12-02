extends GdUnitTestSuite
## Night 02 A2: the hero's HUD (health bar, mana bar under it, the flash when a repeat is refused, the free-swing pips), the first-room
## key card (stays 3 s, then any input closes it) and the F2 KEYS tab. Numbers are read from the HUD; the pictures are checked by eye in
## proofs/n2/a2.

var _hero: Hero
var _menu: PlaytestMenu


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 U: this old suite pins Run 33's key card / card text, the OFF side of F2 FEEL > R34 SHORT HINTS (the ON side: tests/r34_u_hints_test.gd)
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F (the final gate): this old suite pins GG's old side of F2 FEEL > R28 CRUNCH (the crunch is tests/r28_f_crunch_test.gd)
	F2Tunables.set_value(&"r28_empty_hands", false)  # and of R28 EMPTY HANDS (no mana or before the awakening: the empty-handed kit, tests/r28_f_unarmed_test.gd)
	HeroHud.enabled = false  # the arena hero gets no HUD of its own: each test attaches one
	HeroHud.card_seen = false
	_r60_pin_rows()  # Run 60 flip proof
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	_r60_unpin_rows()  # Run 60 flip proof
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the defaults for the suites after this one
	F2Tunables.set_value(&"r28_empty_hands", true)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	GameSettings.reset_to_default_inputs()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	HeroHud.card_seen = false
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _hud() -> HeroHud:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return HeroHud.attach(_hero)


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func test_the_bars_are_80_px_wide_and_follow_health_and_mana() -> void:
	var hud: HeroHud = _hud()
	await _wait(3)
	assert_int(hud.layer).is_equal(HeroHud.LAYER_NUMBER)
	assert_int(hud.hp_fill()).is_equal(80)
	assert_int(hud.mana_fill()).is_equal(80)
	_hero.hp = 2
	_hero.combat.mana = 50.0
	assert_int(hud.hp_fill()).is_equal(32)  # 2 of 5
	assert_int(hud.mana_fill()).is_equal(40)  # 50 of 100
	assert_int(hud.special_mark()).override_failure_message("the special's price (25 of 100) sits a quarter of the way along").is_equal(20)
	F2Tunables.set_value(&"mana_max", 200.0)
	await _wait(2)
	assert_int(hud.special_mark()).is_equal(10)


func test_the_mana_bar_flashes_when_a_repeat_is_refused() -> void:
	var hud: HeroHud = _hud()
	await _wait(3)
	assert_bool(hud.flashing()).is_false()
	_hero.position = Vector2(1000.0, MoveKit.FLOOR_Y - 2.0)
	F2Tunables.set_value(&"mana_regen", 0.0)
	_hero.combat.mana = 0.0
	_hero.combat._since_spend = 0
	Input.action_press(&"attack_a")
	var seen_flash: bool = false
	for i: int in 120:
		await _wait(1)
		seen_flash = seen_flash or hud.flashing()
	Input.action_release(&"attack_a")
	assert_int(hud.refusals).override_failure_message("the held swings past the free three were refused on an empty pool").is_greater_equal(1)
	assert_bool(seen_flash).is_true()
	await _wait(HeroHud.FLASH_F + 4)
	assert_bool(hud.flashing()).is_false()
	assert_int(hud.flash_f).is_equal(0)


func test_the_pips_show_the_free_swings_the_hold_has_left() -> void:
	var hud: HeroHud = _hud()
	await _wait(2)
	_hero.combat.hold_swings = 0
	assert_int(hud.free_pips()).is_equal(3)
	_hero.combat.hold_swings = 2
	assert_int(hud.free_pips()).is_equal(1)
	_hero.combat.hold_swings = 5
	assert_int(hud.free_pips()).is_equal(0)


func test_the_key_card_stays_three_seconds_then_any_input_closes_it() -> void:
	var hud: HeroHud = _hud()
	hud.show_card()
	assert_bool(hud.card_on).is_true()
	assert_bool(HeroHud.card_seen).is_true()
	hud._input(_key(KEY_A))  # too early: the card is still up
	assert_bool(hud.card_on).is_true()
	await _wait(HeroHud.CARD_MIN_F + 2)
	assert_bool(hud.card_on).is_true()  # no input yet: it waits
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	hud._input(move)  # a mouse move is not a key
	assert_bool(hud.card_on).is_true()
	hud._input(_key(KEY_A))
	assert_bool(hud.card_on).is_false()


func test_the_key_card_goes_by_itself_after_fifteen_seconds() -> void:
	var hud: HeroHud = _hud()
	hud.show_card()
	hud.card_f = HeroHud.CARD_MAX_F - 2
	await _wait(4)
	assert_bool(hud.card_on).is_false()


func test_the_card_lines_name_the_keys_bound_right_now() -> void:
	HeroCombat.showcase_only = true  # Run 20: the default (a static another suite may leave false in the sharded order)
	var lines: Array[String] = HeroHud.card_lines(25.0)
	assert_int(lines.size()).is_equal(5)
	assert_str(lines[0]).is_equal("LMB ATTACK   HOLD TO KEEP SWINGING")
	assert_str(lines[1]).is_equal("RMB SPECIAL   C ALSO SPECIAL   COSTS 25 MANA")  # Run 11 D: C (and the mouse side buttons) fire it too
	assert_str(lines[2]).is_equal("SPACE JUMP   SHIFT DASH   F PARRY")
	assert_str(lines[3]).contains("E GRAPPLE")
	assert_str(lines[3]).contains("1-3")  # Run 09: sword + magic + bow (GG, 9 Nov), keys 1-3
	assert_str(lines[4]).contains("TAB SKILLS")
	var font: Font = DamageNumber.pixel_font()
	for line: String in lines:  # every line fits the card (372 px wide, 8 px of padding each side)
		assert_float(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, HeroHud.FONT_SIZE).x).override_failure_message(line).is_less(356.0)
	# rebinding changes the card
	InputMap.action_erase_events(&"parry")
	var g: InputEventKey = InputEventKey.new()
	g.physical_keycode = KEY_G
	InputMap.action_add_event(&"parry", g)
	assert_str(HeroHud.card_lines(25.0)[2]).contains("G PARRY")


func test_the_f2_keys_tab_lists_the_keys_as_read_only_rows() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	F2Tunables.clear_for_test()
	HeroHud.register_keys_tab()
	assert_bool(F2Tunables.tab_names().has("KEYS")).is_true()
	var rows: Array = F2Tunables.rows("KEYS")
	assert_int(rows.size()).is_greater_equal(8)
	assert_str(F2Tunables.value_text(&"key_attack")).is_equal("LMB / J")
	assert_str(F2Tunables.value_text(&"key_special")).is_equal("RMB / K")
	assert_str(F2Tunables.value_text(&"key_skills")).is_equal("TAB")
	_menu = PlaytestMenu.new()
	_hero.get_parent().add_child(_menu)
	await _wait(2)
	var t: int = PlaytestMenu.REG_BASE + _menu.registered_tabs().find("KEYS")
	_menu.set_open(true)
	_menu.set_tab(t)
	var shown: Array[Dictionary] = _menu.rows()
	assert_str(String(shown[0]["kind"])).is_equal("info")
	assert_str(String(shown[0]["value"])).is_equal("LMB / J")
	_menu.step(1)  # an info row has nothing to change
	_menu.reset_row()
	assert_str(F2Tunables.value_text(&"key_attack")).is_equal("LMB / J")
	assert_str(_menu.default_line(shown[0])).is_equal("")


func test_the_hero_attaches_a_hud_in_a_real_window_only() -> void:
	HeroHud.enabled = true
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	assert_object(_hero.get_node_or_null("HeroHud")).override_failure_message("headless: no HUD by itself").is_null()
	var hud: HeroHud = HeroHud.attach(_hero)
	await _wait(3)  # it draws without errors
	assert_object(hud.get_node_or_null("Face")).is_not_null()
	assert_object(hud.get_node_or_null("Root")).override_failure_message("Run 10 contract 3: HeroHud/Root holds the drawn HUD").is_not_null()
	assert_int(hud.get_child_count()).is_equal(3)  # Run 10 (lane D): Face (the key card) + Root (the drawn HUD); Run 33 S: + the reticle


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_upgrades"]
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


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_combat", &"r63_three_weapons"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false
