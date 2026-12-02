extends GdUnitTestSuite
## Run 06 C3: test mode. Esc > CHEATS > TEST MODE (Run 07 B0: it was under Settings; a row you can click), the two rows that appear under it (TEST TIER, SPAWN DUMMY), the F2 TEST
## tab, and the hotkeys that cycle the right-click alternate, the dash mode and the accessories while playing. Test mode makes every node, alternate,
## dash mode and accessory available and every upgrade free (the tree itself is tested in r6_c2_tree_test).

var _hero: Hero
var _menu: PlaytestMenu
var _layer: CanvasLayer
var _pm: PauseMenu


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	# R58F begin
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)  # Run 58 F: this suite reads Run 57's Esc menu (CHEATS, TO LAB, SAVE LOG for a player); tests/r58_f_flow_test.gd holds FEEL > R58 FLOW's ON side
	# R58F end
	Loadout.reset_to_defaults()
	Loadout.persist = false
	WeaponTiers.clear_forced()
	HeroHud.enabled = false
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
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
	GameSettings.reset_store()
	for d: Node in get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP):
		d.queue_free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.persist = false
	Loadout.save_path = Loadout.SAVE_PATH
	Loadout.reset_to_defaults()
	WeaponTiers.clear_forced()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _hero_only() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return _hero


func _setup_menu() -> void:
	_hero_only()
	_layer = CanvasLayer.new()
	_layer.layer = 50
	_hero.get_parent().add_child(_layer)
	_menu = PlaytestMenu.new()
	_menu.hero = _hero
	_layer.add_child(_menu)
	_pm = _menu.pause_menu


func _click(pos: Vector2) -> void:
	var vp: Viewport = _pm.get_viewport()
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	vp.push_input(m, true)
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = 1 if pressed else 0
		vp.push_input(e, true)


func _row(id: StringName) -> int:
	var rs: Array[Dictionary] = _pm.rows()
	for i: int in rs.size():
		if rs[i]["id"] == id:
			return i
	return -1


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# ------------------------------------------------------------------ Esc > CHEATS > TEST MODE (Run 07 B0: it moved out of Settings; r7_b0_test covers the page)
func test_the_test_mode_row_is_on_the_cheats_page_and_a_click_turns_it_on_and_off() -> void:
	_setup_menu()
	Loadout.register_f2()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	_click(_pm.row_rect(2).get_center())  # CHEATS
	assert_str(String(_pm.page)).is_equal("cheats")
	var i: int = _row(&"test_mode")
	assert_int(i).override_failure_message("no TEST MODE row on the CHEATS page").is_greater_equal(0)
	assert_str(String(_pm.rows()[i]["value"])).is_equal("OFF")
	assert_int(_row(&"test_tier")).override_failure_message("the test rows show only while test mode is on").is_equal(-1)
	_click(_pm.row_rect(i).get_center())
	assert_bool(Loadout.test_mode).override_failure_message("a click on the TEST MODE row did not turn it on").is_true()
	assert_str(String(_pm.rows()[i]["value"])).is_equal("ON")
	assert_int(_row(&"test_tier")).is_greater_equal(0)
	assert_int(_row(&"test_dummy")).is_equal(_row(&"test_tier") + 1)
	_click(_pm.row_rect(i).get_center())
	assert_bool(Loadout.test_mode).is_false()
	assert_int(_row(&"test_tier")).is_equal(-1)


func test_the_test_tier_row_sets_the_tier_of_the_weapon_in_hand_and_the_dummy_row_spawns_one() -> void:
	_setup_menu()
	Loadout.register_f2()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	_pm._go(&"cheats")
	_pm.set_value(&"test_mode", true)
	var it: int = _row(&"test_tier")
	assert_int(it).is_greater_equal(0)
	assert_str(String(_pm.rows()[it]["value"])).is_equal("1")
	# the < > arrows of the choice row step the tier
	_pm.row_index = it
	_pm.step(1)
	_pm.step(1)
	assert_int(TreePages.tier(Loadout.weapon)).is_equal(3)
	assert_str(String(_pm.rows()[it]["value"])).is_equal("3")
	_pm.reset_row()
	assert_int(TreePages.tier(Loadout.weapon)).is_equal(1)
	# SPAWN DUMMY: a click on the row (the last rows scroll in with the selection)
	var before: int = get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()
	_pm.row_index = _row(&"test_dummy")
	_pm._follow()
	_click(_pm.row_rect(_row(&"test_dummy")).get_center())
	await _wait(2)
	assert_int(get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()).override_failure_message("the SPAWN DUMMY row spawned nothing").is_equal(before + 1)


# ------------------------------------------------------------------ the hotkeys
func test_the_hotkeys_do_nothing_outside_test_mode() -> void:
	_hero_only()
	await _wait(2)
	assert_str(Loadout.hotkey(KEY_F7)).is_equal("")
	assert_str(Loadout.hotkey(KEY_F8)).is_equal("")
	assert_str(Loadout.hotkey(KEY_F5)).is_equal("")
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("")
	assert_int(get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()).is_equal(0)


func test_f7_cycles_the_right_click_alternates_of_the_weapon_in_hand() -> void:
	_hero_only()
	Loadout.set_value("test_mode", true)
	var seen: Array[StringName] = []
	for i: int in 5:
		assert_bool(Loadout.hotkey(KEY_F7).begins_with("RIGHT CLICK: ")).is_true()
		seen.append(Loadout.rmb_of(&"ferrum"))
	assert_array(seen).is_equal([&"spin_slash", &"charged_cleave", &"reaper", &"", &"spin_slash"])
	Loadout.set_value("weapon", &"arcanum")
	Loadout.hotkey(KEY_F7)
	assert_str(String(Loadout.rmb_of(&"arcanum"))).is_equal("rune_pillar")


func test_f8_cycles_every_dash_mode_in_test_mode_and_f10_the_two_accessory_slots() -> void:
	_hero_only()
	Loadout.set_value("test_mode", true)
	var modes: Array[StringName] = []
	for i: int in 5:
		Loadout.hotkey(KEY_F8)
		modes.append(Loadout.selected_dash())
	assert_array(modes).override_failure_message("the hook and the ram open in test mode").is_equal([&"blink", &"hook", &"ram", &"dash", &"blink"])
	Loadout.hotkey(KEY_F10)
	assert_str(String(Loadout.accessories()[0])).is_equal("ember_greaves")
	assert_str(String(Loadout.accessories()[1])).is_equal("")
	assert_bool(Loadout.hotkey(KEY_F10, true).begins_with("ACCESSORY 2: ")).is_true()
	assert_str(String(Loadout.accessories()[1])).override_failure_message("slot 2 may not repeat slot 1").is_not_equal("ember_greaves")
	Loadout.hotkey(KEY_F10, true)
	assert_bool(Loadout.accessories()[0] != Loadout.accessories()[1]).is_true()


func test_f5_puts_a_dummy_in_front_of_the_hero_and_only_the_last_three_stay() -> void:
	_hero_only()
	Loadout.set_value("test_mode", true)
	await _wait(2)
	var d: Node2D = Loadout.spawn_dummy()
	assert_object(d).is_not_null()
	assert_float(d.position.x).is_between(_hero.position.x + 60.0, _hero.position.x + 130.0)
	assert_float(d.position.y).is_equal(_hero.position.y)
	for i: int in 4:
		Loadout.hotkey(KEY_F5)
	await _wait(2)
	assert_int(get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()).override_failure_message("only the last 3 dummies stay").is_equal(Loadout.DUMMY_KEEP)


func test_a_real_key_event_reaches_the_hotkey() -> void:
	_hero_only()
	Loadout.set_value("test_mode", true)
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = KEY_F7
	e.pressed = true
	Loadout._unhandled_key_input(e)
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("spin_slash")


func test_the_toast_says_what_the_key_did() -> void:
	_hero_only()
	Loadout.set_value("test_mode", true)
	Loadout.hotkey(KEY_F8)
	var t: TestToast = get_tree().root.get_node_or_null(^"TestToast") as TestToast
	assert_object(t).is_not_null()
	assert_str(t.text).is_equal("DASH: BLINK")


# ------------------------------------------------------------------ F2 > TEST
func test_the_f2_test_tab_has_the_tier_the_dummy_button_the_purse_and_the_hotkey_list() -> void:
	_hero_only()
	Loadout.register_f2()
	for id: StringName in [Loadout.F2_TEST, Loadout.F2_TEST_TIER, Loadout.F2_DUMMY, Loadout.F2_ICHOR, &"loadout_test_keys"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("F2 TEST has no row %s" % id).is_true()
	F2Tunables.set_value(Loadout.F2_TEST_TIER, 5.0)
	assert_int(TreePages.tier(&"ferrum")).is_equal(5)
	F2Tunables.set_value(Loadout.F2_ICHOR, 40.0)
	assert_int(Loadout.ichor).is_equal(40)
	Loadout.set_value("ichor", 7)
	assert_float(float(F2Tunables.value(Loadout.F2_ICHOR))).is_equal(7.0)
	await _wait(2)
	F2Tunables.set_value(Loadout.F2_DUMMY, true)
	await _wait(2)
	assert_int(get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()).override_failure_message("the F2 SPAWN DUMMY row spawned nothing").is_equal(1)
	assert_bool(bool(F2Tunables.value(Loadout.F2_DUMMY))).override_failure_message("the dummy row springs back off").is_false()


# ------------------------------------------------------------------ the HUD names the move in hand
func test_the_hud_names_the_equipped_right_click_move_not_the_weapons_own_one() -> void:
	assert_str(HeroHud.rmb_name(&"ferrum", "DASH SLASH")).is_equal("DASH SLASH")
	Loadout.set_value("rmb_alt:ferrum", "spin_slash")
	assert_str(HeroHud.rmb_name(&"ferrum", "DASH SLASH")).is_equal("SPIN SLASH")
	assert_str(HeroHud.rmb_name(&"arcanum", "ARCANE BEAM")).override_failure_message("another weapon keeps its own").is_equal("ARCANE BEAM")


# ------------------------------------------------------------------ the purse
func test_the_purse_pays_is_saved_and_is_free_in_test_mode() -> void:
	assert_int(Loadout.ichor).is_equal(12)
	assert_bool(Loadout.spend(5)).is_true()
	assert_int(Loadout.ichor).is_equal(7)
	assert_bool(Loadout.spend(8)).override_failure_message("cannot pay more than the purse holds").is_false()
	assert_int(Loadout.ichor).is_equal(7)
	Loadout.add_ichor(10)
	assert_int(Loadout.ichor).is_equal(17)
	Loadout.set_value("test_mode", true)
	assert_bool(Loadout.can_afford(500)).is_true()
	assert_bool(Loadout.spend(500)).is_true()
	assert_int(Loadout.ichor).override_failure_message("test mode takes nothing").is_equal(17)
	Loadout.set_value("test_mode", false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	Loadout.save_path = "user://tests/r6_c3_purse.cfg"
	Loadout.persist = true
	Loadout.set_value("ichor", 33)
	Loadout.reset_to_defaults()
	assert_int(Loadout.ichor).is_equal(12)
	assert_bool(Loadout.load_saved()).is_true()
	assert_int(Loadout.ichor).override_failure_message("the purse is saved with the loadout").is_equal(33)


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
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
