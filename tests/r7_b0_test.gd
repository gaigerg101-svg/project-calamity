extends GdUnitTestSuite
## Run 07 B0 (GG, 9 Nov, after playing Run 06): the Esc > CHEATS page (every switch is an F2 row), the thorns finisher off, the Thorn Sigil gone from every
## offer, the bow and the daggers hidden (sword + magic only). Menus still navigate by key and by mouse.

var _hero: Hero
var _menu: PlaytestMenu
var _layer: CanvasLayer
var _pm: PauseMenu
var _showcase_before: bool = true


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	# R58F begin
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)  # Run 58 F: this suite reads Run 57's Esc menu (CHEATS, TO LAB, SAVE LOG for a player); tests/r58_f_flow_test.gd holds FEEL > R58 FLOW's ON side
	# R58F end
	Loadout.reset_to_defaults()
	Loadout.persist = false
	_showcase_before = HeroCombat.showcase_only
	HeroCombat.showcase_only = true
	WeaponTiers.clear_forced()
	HeroHud.enabled = false
	Finisher.log.clear()
	_register_rows()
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
	HeroCombat.showcase_only = _showcase_before
	F2Tunables.end_test()


## The rows the page reads and writes, as the game registers them at start (clear_for_test wiped them).
func _register_rows() -> void:
	Loadout.register_f2()  # the TEST tab, the loadout rows, and CheatsPage.register_f2()
	SkillTree.register_f2()
	Feel.register_f2()  # ARCS ON
	Hero.body_new()  # HERO BODY NEW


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


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _action(a: StringName) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = a
	e.pressed = true
	return e


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# ------------------------------------------------------------------ the CHEATS button and page
func test_the_pause_menu_has_a_cheats_button_after_settings_and_settings_lost_test_mode() -> void:
	_setup_menu()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	assert_array(_pm.item_ids()).is_equal([&"resume", &"settings", &"cheats", &"lab", &"restart", &"quit"])
	assert_array(_pm.rows().map(func(r: Dictionary) -> String: return String(r["label"]))).is_equal(["RESUME", "SETTINGS", "CHEATS", "TO LAB", "SHRINE RESTART", "QUIT"])
	_click(_pm.row_rect(1).get_center())
	assert_str(String(_pm.page)).is_equal("settings")
	assert_int(_row(&"test_mode")).override_failure_message("TEST MODE is still on the Settings page").is_equal(-1)
	assert_int(_row(&"test_tier")).is_equal(-1)
	_click(_pm.back_rect().get_center())
	assert_str(String(_pm.page)).is_equal("main")
	_click(_pm.row_rect(2).get_center())
	assert_str(String(_pm.page)).override_failure_message("a click on CHEATS did not open the page").is_equal("cheats")
	for id: StringName in [&"test_mode", &"god", &"infinite_mana", &"no_cooldowns", &"free_mode", &"showcase", &"ichor", &"hero_body",
			&"rmb_alt", &"dash_mode", &"accessory1", &"accessory2", &"back"]:
		assert_int(_row(id)).override_failure_message("no row %s on the CHEATS page" % id).is_greater_equal(0)
	assert_int(_row(&"test_tier")).override_failure_message("the test rows show only while TEST MODE is on").is_equal(-1)
	_click(_pm.back_rect().get_center())
	assert_str(String(_pm.page)).is_equal("main")
	assert_int(_pm.row_index).override_failure_message("Back should land on the CHEATS button").is_equal(2)


func test_the_cheats_page_by_keys_pad_nav_and_enter() -> void:
	_setup_menu()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	_pm.handle(_action(&"move_down"))
	_pm.handle(_action(&"move_down"))
	assert_str(String(_pm.current()["id"])).is_equal("cheats")
	_pm.handle(_key(KEY_ENTER))
	assert_str(String(_pm.page)).is_equal("cheats")
	var god: int = _row(&"god")
	_pm.row_index = god
	_pm.handle(_key(KEY_ENTER))  # Enter flips a toggle
	assert_bool(F2Tunables.get_b(CheatsPage.GOD, false)).override_failure_message("Enter on GOD MODE did not set the F2 row").is_true()
	assert_str(String(_pm.rows()[god]["value"])).is_equal("ON")
	_pm.handle(_key(KEY_R))  # R: back to the default
	assert_bool(F2Tunables.get_b(CheatsPage.GOD, false)).is_false()
	_pm.handle(_key(KEY_ESCAPE))  # Esc: back to the main page
	assert_str(String(_pm.page)).is_equal("main")
	_pm.handle(_key(KEY_ESCAPE))  # Esc at the top: resume
	assert_bool(_pm.is_open).is_false()


func test_a_click_flips_a_toggle_and_the_arrows_step_a_number_and_go_round_a_cycle() -> void:
	_setup_menu()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	_pm._go(&"cheats")
	_click(_pm.row_rect(_row(&"infinite_mana")).get_center())
	assert_bool(F2Tunables.get_b(CheatsPage.INF_MANA, false)).override_failure_message("a click on INFINITE MANA did not flip the F2 row").is_true()
	_click(_pm.row_rect(_row(&"infinite_mana")).get_center())
	assert_bool(F2Tunables.get_b(CheatsPage.INF_MANA, false)).is_false()
	var ir: Rect2 = _pm.row_rect(_row(&"ichor"))
	var before: int = Loadout.ichor
	_click(MenuWidgets.right_rect(ir).get_center())
	assert_int(Loadout.ichor).override_failure_message("the > arrow of ICHOR").is_equal(before + CheatsPage.ICHOR_STEP)
	_click(MenuWidgets.left_rect(ir).get_center())
	assert_int(Loadout.ichor).is_equal(before)
	var rr: Rect2 = _pm.row_rect(_row(&"rmb_alt"))
	_click(MenuWidgets.right_rect(rr).get_center())
	assert_str(String(Loadout.rmb_of(&"ferrum"))).override_failure_message("the > arrow of ALTERNATE").is_equal("spin_slash")
	assert_str(String(_pm.rows()[_row(&"rmb_alt")]["value"])).is_equal("SPIN SLASH")
	_click(MenuWidgets.left_rect(rr).get_center())
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("")
	_click(MenuWidgets.left_rect(rr).get_center())  # round the other way: the last alternate
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("reaper")


# ------------------------------------------------------------------ every switch reads and writes its F2 row
func test_every_toggle_row_round_trips_through_its_f2_row() -> void:
	_hero_only()
	for r: Dictionary in CheatsPage.ROWS:
		if r["kind"] != &"toggle":
			continue
		var id: StringName = r["id"]
		var fid: StringName = r["f2"]
		var start: bool = bool(CheatsPage.value(id))
		CheatsPage.step(id, 1)
		assert_bool(bool(F2Tunables.value(fid))).override_failure_message("%s: stepping the page did not write F2 row %s" % [id, fid]).is_equal(not start)
		assert_bool(bool(CheatsPage.value(id))).is_equal(not start)
		F2Tunables.set_value(fid, start)  # the F2 menu changes it: the page follows
		assert_bool(bool(CheatsPage.value(id))).override_failure_message("%s: the page did not follow F2 row %s" % [id, fid]).is_equal(start)
		CheatsPage.set_value(id, not start)
		assert_bool(bool(F2Tunables.value(fid))).is_equal(not start)
		CheatsPage.reset(id)
		assert_bool(bool(CheatsPage.value(id))).override_failure_message("%s: R did not return to the default" % id).is_equal(bool(CheatsPage.default_of(id)))


func test_test_mode_god_mana_nocd_unlock_ichor_finishers_arcs_body_rows_reach_the_real_state() -> void:
	_hero_only()
	CheatsPage.set_value(&"test_mode", true)
	assert_bool(Loadout.test_mode).override_failure_message("TEST MODE row did not reach Loadout").is_true()
	CheatsPage.set_value(&"test_mode", false)
	assert_bool(Loadout.test_mode).is_false()
	CheatsPage.set_value(&"free_mode", false)  # Run 11 D: UNLOCK ALL NODES left the page (the Grimoire button); FREE MODE took its place
	assert_bool(Progression.free_mode()).is_false()
	CheatsPage.set_value(&"free_mode", true)
	assert_bool(Progression.free_mode()).is_true()
	CheatsPage.set_value(&"ichor", 40)
	assert_int(Loadout.ichor).is_equal(40)
	CheatsPage.set_value(&"ichor", 5000)
	assert_int(Loadout.ichor).override_failure_message("ICHOR stops at 999 (Run 11 D: was 99)").is_equal(999)
	CheatsPage.set_value(&"hero_body", true)
	assert_bool(Hero.body_new()).is_true()
	CheatsPage.set_value(&"hero_body", false)
	assert_bool(Hero.body_new()).is_false()
	assert_str(CheatsPage.value_text(&"hero_body")).is_equal("OLD")
	CheatsPage.set_value(&"hero_body", true)
	assert_str(CheatsPage.value_text(&"hero_body")).is_equal("NEW")


func test_the_cycle_rows_move_the_loadout_through_their_f2_numbers() -> void:
	_hero_only()
	CheatsPage.step(&"dash_mode", 1)
	assert_str(String(Loadout.selected_dash())).is_equal("blink")
	assert_float(float(F2Tunables.value(Loadout.F2_DASH))).is_equal(1.0)
	CheatsPage.step(&"dash_mode", -1)
	assert_str(String(Loadout.selected_dash())).is_equal("dash")
	CheatsPage.step(&"dash_mode", -1)
	assert_str(String(Loadout.selected_dash())).override_failure_message("the dash modes go round").is_equal("ram")
	CheatsPage.step(&"accessory1", 1)
	assert_str(String(Loadout.accessories()[0])).is_equal("ember_greaves")
	assert_str(CheatsPage.value_text(&"accessory1")).is_equal("EMBER GREAVES")
	CheatsPage.step(&"accessory2", 1)
	assert_str(String(Loadout.accessories()[1])).is_equal("ember_greaves")
	# the F2 numbers move the page: Seraph Wings in slot 2 by the F2 number
	F2Tunables.set_value(Loadout.F2_ACC[1], 2.0)
	assert_str(CheatsPage.value_text(&"accessory2")).is_equal("SERAPH WINGS")
	Loadout.set_value("weapon", &"arcanum")
	CheatsPage.step(&"rmb_alt", 1)
	assert_str(String(Loadout.rmb_of(&"arcanum"))).is_equal("rune_pillar")
	assert_str(CheatsPage.value_text(&"rmb_alt")).is_equal("RUNE PILLAR")


func test_test_mode_shows_tier_and_dummy_rows_and_the_dummy_button_spawns_one() -> void:
	_setup_menu()
	_menu.set_pause_open(true)
	await get_tree().process_frame
	_pm._go(&"cheats")
	_click(_pm.row_rect(_row(&"test_mode")).get_center())
	assert_bool(Loadout.test_mode).is_true()
	assert_int(_row(&"test_tier")).override_failure_message("TEST TIER shows while test mode is on").is_greater_equal(0)
	assert_int(_row(&"test_dummy")).is_greater_equal(0)
	var before: int = get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()
	_pm.row_index = _row(&"test_dummy")  # the last rows are below the 12 that fit: the selection scrolls them in
	_pm._follow()
	assert_bool(_pm.row_rect(_pm.row_index).size.x > 0.0).is_true()
	_click(_pm.row_rect(_row(&"test_dummy")).get_center())
	await _wait(2)
	assert_int(get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()).override_failure_message("SPAWN DUMMY on the CHEATS page spawned nothing").is_equal(before + 1)
	CheatsPage.step(&"test_tier", 1)
	assert_int(TreePages.tier(Loadout.weapon)).is_equal(2)
	# the hotkeys still work while test mode is on
	assert_bool(Loadout.hotkey(KEY_F8).begins_with("DASH: ")).is_true()
	assert_bool(Loadout.hotkey(KEY_F7).begins_with("RIGHT CLICK: ")).is_true()
	_pm.scroll = 0
	_click(_pm.row_rect(_row(&"test_mode")).get_center())
	assert_int(_row(&"test_tier")).is_equal(-1)
	assert_str(Loadout.hotkey(KEY_F8)).override_failure_message("the hotkeys are off with test mode").is_equal("")


func test_every_row_fits_the_page_text_widths() -> void:
	var font: Font = DamageNumber.pixel_font()
	var wide: float = PauseMenu.WIDE_PANEL.size.x
	for r: Dictionary in CheatsPage.ROWS:
		var lw: float = font.get_string_size(String(r["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, PauseMenu.SIZE).x
		assert_float(lw + 10.0).override_failure_message("%s: the label runs into the < arrow" % r["id"]).is_less(wide - 22.0 - MenuWidgets.LEFT_X)
		var dw: float = font.get_string_size(String(r["desc"]), HORIZONTAL_ALIGNMENT_LEFT, -1, PauseMenu.SIZE).x
		assert_float(dw).override_failure_message("%s: the description does not fit the footer" % r["id"]).is_less_equal(wide - 16.0)
	# the longest names the cycles can show
	for w: StringName in [&"ferrum", &"arcanum"]:
		for row: Variant in Loadout.options("rmb_alts:" + String(w)):
			Loadout.set_value("weapon", w)
			Loadout.set_value("rmb_alt:" + String(w), String((row as Dictionary).get("id", "")))
			var t: String = CheatsPage.value_text(&"rmb_alt")
			assert_int(t.length()).override_failure_message("%s is too long for its row" % t).is_less_equal(CheatsPage.MAX_VALUE_CHARS)
			assert_float(font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, PauseMenu.SIZE).x).is_less_equal(MenuWidgets.RIGHT_X - MenuWidgets.ARROW_W - 4.0)
	for a: Variant in Loadout.options("accessories") + [{"id": ""}]:
		Loadout.set_value("accessory:0", String((a as Dictionary).get("id", "")))
		var t2: String = CheatsPage.value_text(&"accessory1")
		assert_int(t2.length()).override_failure_message("%s is too long for its row" % t2).is_less_equal(CheatsPage.MAX_VALUE_CHARS)
		assert_float(font.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, PauseMenu.SIZE).x).is_less_equal(MenuWidgets.RIGHT_X - MenuWidgets.ARROW_W - 4.0)


# ------------------------------------------------------------------ the three cheats act on the hero
func test_god_mode_infinite_mana_and_no_cooldowns_act_on_the_hero_and_put_things_back() -> void:
	_hero_only()
	await _wait(2)
	var dash_cd: int = _hero.tuning.dash_cd_f
	var grap_cd: int = _hero.tuning.grapple_cd_f
	_hero.hp = 2
	CheatsRuntime.apply(_hero)
	assert_bool(_hero.invulnerable).override_failure_message("nothing is on: the hero is touched").is_false()
	assert_int(_hero.hp).is_equal(2)
	CheatsPage.set_value(&"god", true)
	CheatsPage.set_value(&"infinite_mana", true)
	CheatsPage.set_value(&"no_cooldowns", true)
	CheatsRuntime.apply(_hero)
	assert_bool(_hero.invulnerable).is_true()
	assert_int(_hero.hp).is_equal(_hero.max_hp)
	assert_bool(_hero.combat.get_option(&"infinite_mana")).is_true()
	assert_int(_hero.tuning.dash_cd_f).is_equal(0)
	assert_int(_hero.tuning.grapple_cd_f).is_equal(0)
	_hero.combat.mana = 3.0
	CheatsRuntime.apply(_hero)
	_hero.combat._mana_tick()
	assert_float(_hero.combat.mana).override_failure_message("infinite mana did not refill the pool").is_equal(_hero.combat.mana_max)
	CheatsPage.set_value(&"god", false)
	CheatsPage.set_value(&"infinite_mana", false)
	CheatsPage.set_value(&"no_cooldowns", false)
	CheatsRuntime.apply(_hero)
	assert_bool(_hero.invulnerable).is_false()
	assert_bool(_hero.combat.get_option(&"infinite_mana")).is_false()
	assert_int(_hero.tuning.dash_cd_f).override_failure_message("the dash cooldown was not put back").is_equal(dash_cd)
	assert_int(_hero.tuning.grapple_cd_f).is_equal(grap_cd)


func test_loadout_ticks_the_cheats_for_every_hero_in_the_tree() -> void:
	_hero_only()
	await _wait(2)
	CheatsPage.set_value(&"god", true)
	await _wait(3)
	assert_bool(_hero.invulnerable).override_failure_message("Loadout's physics tick never reached the hero").is_true()
	CheatsPage.set_value(&"god", false)
	await _wait(3)
	assert_bool(_hero.invulnerable).is_false()


# ------------------------------------------------------------------ the thorns finisher is off
func test_the_melee_finisher_stays_off_and_no_switch_brings_it_back() -> void:
	_hero_only()
	await _wait(4)
	assert_bool(F2Tunables.has(CheatsPage.FINISHERS)).override_failure_message("FINISHERS is retired (Run 09): no F2 row").is_false()
	assert_bool(CheatsPage.ROWS.any(func(r: Dictionary) -> bool: return r["id"] == &"finishers")).override_failure_message("no CHEATS row").is_false()
	assert_bool(CheatsPage.finishers_on()).is_false()
	var d: AttackData = AttackData.new()
	d.type = &"ferrum"
	d.finisher_fx = &"fin_thorns"
	assert_bool(_hero.is_on_floor()).is_true()
	_hero.combat._on_finisher(d, 1)
	assert_int(Finisher.log.size()).override_failure_message("a finisher fired: %s" % str(Finisher.log)).is_equal(0)
	F2Tunables.persist = true  # a saved value cannot bring it back in play
	F2Tunables.set_value(CheatsPage.FINISHERS, true)
	assert_bool(CheatsPage.finishers_on()).is_false()
	F2Tunables.persist = false


# ------------------------------------------------------------------ Thorn Sigil is gone from every offer
func test_the_thorn_sigil_is_not_offered_anywhere() -> void:
	_hero_only()
	var ids: Array = Loadout.options("accessories").map(func(r: Dictionary) -> String: return String(r["id"]))
	assert_array(ids).is_equal(["ember_greaves", "seraph_wings", "veil_hollow", "storm_choker", "grave_lantern"])
	assert_bool(Loadout.options_all("accessories").any(func(r: Dictionary) -> bool: return r["id"] == "thorn_sigil")).override_failure_message("the data row is retired (Run 09)").is_false()
	# the cycle (F10 and the page) never lands on it
	Loadout.set_value("test_mode", true)
	var seen: Array[StringName] = []
	for i: int in 8:
		seen.append(Loadout.cycle(&"accessory0", _hero))
	assert_bool(seen.has(&"thorn_sigil")).is_false()
	# the skill screen's accessories page and the F2 number
	var nodes: Array[Dictionary] = TreePages.nodes(TreePages.GEAR_PAGE)
	assert_bool(nodes.any(func(n: Dictionary) -> bool: return String(n["id"]) == "acc:thorn_sigil")).is_false()
	assert_float(float(F2Tunables.row(Loadout.F2_ACC[0])["hi"])).is_equal(5.0)
	assert_str(String(F2Tunables.row(Loadout.F2_ACC[0])["desc"])).not_contains("Thorn")
	# a saved loadout that still has it loses it
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	Loadout.save_path = "user://tests/r7_b0_old.cfg"
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value(Loadout.SECTION, "weapon", "umbra")
	cf.set_value(Loadout.SECTION, "accessories", ["thorn_sigil", "storm_choker"])
	cf.save(Loadout.save_path)
	assert_bool(Loadout.load_saved()).is_true()
	assert_str(String(Loadout.weapon)).override_failure_message("an old save with the daggers goes back to the sword").is_equal("ferrum")
	assert_array(Loadout.accessories()).is_equal([&"", &"storm_choker"])


# ------------------------------------------------------------------ the daggers are hidden (Run 09 A1, GG 9 Nov: sword + magic + bow, the bow is back)
func test_the_daggers_are_not_offered_anywhere_and_the_bow_is() -> void:
	_hero_only()
	await _wait(2)
	var src: String = (load("res://game/components/hero_combat.gd") as GDScript).source_code
	assert_bool(src.contains("static var showcase_only: bool = true")).override_failure_message("the shipped default must hide the daggers").is_true()
	assert_array(HeroCombat.shown_types()).is_equal([&"ferrum", &"arcanum", &"sagitta"])
	assert_bool(_hero.combat.select_weapon(&"umbra")).is_false()
	assert_bool(_hero.combat.select_weapon(&"arcanum")).is_true()
	_hero.combat.cycle_weapon(1)
	assert_str(String(_hero.combat.weapon)).override_failure_message("the wheel goes on to the bow").is_equal("sagitta")
	_hero.combat.cycle_weapon(1)
	assert_str(String(_hero.combat.weapon)).override_failure_message("the wheel skips the daggers").is_equal("ferrum")
	_hero.combat.cycle_weapon(-1)
	assert_str(String(_hero.combat.weapon)).is_equal("sagitta")
	assert_bool(_hero.combat.select_weapon(&"sagitta")).is_true()
	# the loadout: three weapons, the F2 number stops at 2
	assert_array(Loadout.shown_weapons()).is_equal([&"ferrum", &"arcanum", &"sagitta"])
	assert_float(float(F2Tunables.row(Loadout.F2_WEAPON)["hi"])).is_equal(2.0)
	F2Tunables.set_value(Loadout.F2_WEAPON, 3.0)
	assert_bool(Loadout.weapon != &"umbra").override_failure_message("the F2 number reached the daggers").is_true()
	# the skill screen never offers the daggers (the bow page is lane C's, with the new Grimoire: game/ui/tree/tree_pages.gd)
	assert_bool(TreePages.pages().has(&"umbra")).is_false()
	assert_bool(TreePages.pages().has(&"sagitta")).override_failure_message("the bow has its own Grimoire page (Run 09 C3)").is_true()
	# showcase off brings the daggers back (the suites that test them turn it off)
	HeroCombat.showcase_only = false
	assert_int(HeroCombat.shown_types().size()).is_equal(4)
	assert_array(Loadout.shown_weapons()).is_equal([&"ferrum", &"arcanum", &"sagitta", &"umbra"])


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
