extends GdUnitTestSuite
## Run 11 lane D (quality of life and controls): the Grimoire's UNLOCK ALL button (test mode), the Chapter 1 progression switch (FREE MODE,
## the one-line gates, the SHOWCASE start), the controls (specials on C and the mouse side buttons, the pad's bumpers cycle specials, the
## d-pad picks weapons, a mouse column to rebind, old saved bindings migrated), AUTO-FIRE AT FULL CHARGE in Settings, prompts that follow
## the last device, the hidden gear rows and the two bow items folded into the bow page, the quick iris.

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 U: this old suite pins Run 33's key card / card text, the OFF side of F2 FEEL > R34 SHORT HINTS (the ON side: tests/r34_u_hints_test.gd)
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	HeroHud.enabled = false
	InputPrompts.last = &"key"
	Loadout.register_f2()  # the TEST tab with CheatsPage and Progression rows


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	InputPrompts.last = &"key"
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return _hero


func _pad_button(b: JoyButton) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	return e


func _has(action: StringName, e: InputEvent) -> bool:
	for x: InputEvent in InputMap.action_get_events(action):
		if GameSettings.same_input(x, e):
			return true
	return false


# ------------------------------------------------------------------ 1. UNLOCK ALL is a button at the bottom right of the Grimoire (test mode)
func test_unlock_all_button_owns_every_node_and_keeps_the_equipped_specials() -> void:
	_screen = SkillTreeScreen.attach(_arena())
	_screen.open()
	var r: Rect2 = _screen.unlock_all_rect()
	assert_float(r.end.x).is_less_equal(624.0)
	assert_float(r.position.x).is_greater(540.0)  # bottom right
	assert_float(r.position.y).is_greater(330.0)
	assert_float(r.size.x * r.size.y).override_failure_message("a small button").is_less(80.0 * 16.0)
	# not in test mode: a click there does nothing
	Loadout.set_value("test_mode", false)
	_screen.press(r.get_center())
	assert_bool(Progression.all_skills_owned()).is_false()
	Loadout.set_value("test_mode", true)
	var before: StringName = Loadout.rmb_of(&"ferrum")
	_screen.press(r.get_center())
	assert_str(String(_screen.last_result)).is_equal("unlocked_all")
	assert_bool(Progression.all_skills_owned()).override_failure_message("a node is still not owned").is_true()
	assert_str(String(Loadout.rmb_of(&"ferrum"))).override_failure_message("the equipped sword special changed").is_equal(String(before))
	assert_int(_screen.unlock_all()).is_equal(0)  # a second press: nothing new


func test_the_cheats_page_has_free_mode_and_showcase_and_no_unlock_all_row() -> void:
	var ids: Array = CheatsPage.rows().map(func(r: Dictionary) -> StringName: return r["id"])
	assert_array(ids).contains([&"free_mode", &"showcase"])
	assert_array(ids).not_contains([&"unlock_all"])


# ------------------------------------------------------------------ 6. progression
func test_free_mode_is_on_by_default_and_opens_everything() -> void:
	assert_bool(Progression.free_mode()).is_true()
	for k: StringName in [&"magic", &"bow", &"grapple", &"double_jump", &"wings", &"dash_warp", &"arcanum", &"sagitta"]:
		assert_bool(Progression.unlocked(k)).override_failure_message(String(k)).is_true()


func test_free_mode_off_starts_with_the_sword_and_the_steps_unlock_one_by_one() -> void:
	F2Tunables.set_value(Progression.FREE_ID, false)
	assert_bool(Progression.unlocked(&"ferrum")).is_true()
	assert_bool(Progression.unlocked(&"dash")).is_true()
	assert_bool(Progression.unlocked(&"jump")).is_true()
	for k: StringName in Progression.steps():
		assert_bool(Progression.unlocked(k)).override_failure_message("%s open at the start" % k).is_false()
	assert_array(Progression.steps()).is_equal([&"grapple", &"arcanum", &"double_jump", &"sagitta", &"wings", &"dash_warp", &"float"])  # PROGRESSION.md order (Run 12: float, lane A)
	Progression.grant(&"magic")  # an alias
	assert_bool(Progression.unlocked(&"arcanum")).is_true()
	assert_bool(Progression.unlocked(&"sagitta")).is_false()
	Loadout.set_value("test_mode", true)
	assert_bool(Progression.unlocked(&"sagitta")).override_failure_message("test mode opens everything").is_true()


func test_the_gates_sit_where_a_weapon_or_move_is_chosen() -> void:
	var h: Hero = _arena()
	F2Tunables.set_value(Progression.FREE_ID, false)
	assert_bool(h.combat.select_weapon(&"arcanum")).override_failure_message("magic picked before it is owned").is_false()
	assert_bool(h.combat.select_weapon(&"ferrum")).is_true()
	assert_int(h.air_jump_max()).is_equal(0)
	Progression.grant(&"arcanum")
	assert_bool(h.combat.select_weapon(&"arcanum")).is_true()
	F2Tunables.set_value(Progression.FREE_ID, true)
	assert_bool(h.combat.select_weapon(&"sagitta")).is_true()


func test_the_showcase_start_gives_200_ichor_every_weapon_and_survives_a_loadout_sync() -> void:
	F2Tunables.set_value(Progression.FREE_ID, false)
	Loadout.set_value("test_mode", true)
	Progression.start_showcase(get_tree(), false)
	assert_int(Inventory.ichor()).is_equal(200)
	assert_bool(Loadout.test_mode).override_failure_message("the showcase has real prices").is_false()
	for k: StringName in Progression.steps():
		assert_bool(Progression.unlocked(k)).override_failure_message(String(k)).is_true()
	Loadout.sync_f2()  # Run 11 D: the F2 ICHOR row used to stop at 99 and cut the purse back on every sync
	Loadout.register_f2()
	assert_int(Inventory.ichor()).override_failure_message("the purse was cut by the F2 row").is_equal(200)


# ------------------------------------------------------------------ 5. hidden gear and the two bow items as bow skill nodes
func test_hidden_gear_is_kept_as_data_but_never_offered_and_the_bow_nodes_carry_its_effect() -> void:
	for id: StringName in [&"grave_lantern", &"quick_draw_cord", &"ropemakers_fletching"]:
		assert_bool(Inventory.item(id).is_empty()).override_failure_message("%s data gone" % id).is_false()
		assert_array(GearPanel.grid_items()).not_contains([id])
	assert_float(Inventory.stat(&"draw_speed_mult", 1.0)).is_equal(1.0)
	assert_float(Inventory.stat(&"pierce", 0.0)).is_equal(0.0)
	Loadout.ichor = 20
	assert_bool(SkillNodes.buy(&"bow_quick_draw")).is_true()
	assert_bool(SkillNodes.buy(&"bow_fletching")).is_true()
	assert_float(Inventory.stat(&"draw_speed_mult", 1.0)).is_equal_approx(1.25, 0.0001)
	assert_float(Inventory.stat(&"pierce", 0.0)).is_equal(1.0)
	var h: Hero = _arena()
	assert_float(h.combat.draw_speed_mult()).is_equal_approx(1.25, 0.0001)
	# a worn hidden cord (an old save) adds nothing on top
	Inventory.buy(&"quick_draw_cord")
	Inventory.equip(&"quick_draw_cord", &"acc1")
	assert_float(Inventory.stat(&"draw_speed_mult", 1.0)).is_equal_approx(1.25, 0.0001)


# ------------------------------------------------------------------ 2-3. controls
func test_specials_are_on_c_and_the_mouse_side_buttons_and_the_pad_layout_follows_the_brief() -> void:
	var c: InputEventKey = InputEventKey.new()
	c.physical_keycode = KEY_C
	assert_bool(_has(&"attack_b", c)).is_true()
	for b: MouseButton in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		var m: InputEventMouseButton = InputEventMouseButton.new()
		m.button_index = b
		assert_bool(_has(&"attack_b", m)).override_failure_message("mouse %d" % b).is_true()
	assert_bool(_has(&"special_next", _pad_button(JOY_BUTTON_RIGHT_SHOULDER))).is_true()
	assert_bool(_has(&"special_prev", _pad_button(JOY_BUTTON_LEFT_SHOULDER))).is_true()
	assert_bool(_has(&"weapon_1", _pad_button(JOY_BUTTON_DPAD_LEFT))).is_true()
	assert_bool(_has(&"weapon_2", _pad_button(JOY_BUTTON_DPAD_UP))).is_true()
	assert_bool(_has(&"weapon_3", _pad_button(JOY_BUTTON_DPAD_RIGHT))).is_true()
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		for b2: JoyButton in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			assert_bool(_has(a, _pad_button(b2))).override_failure_message("%s still on the d-pad" % a).is_false()
	# one pad input, one action (the bumpers are only the specials' cycle now)
	for b3: JoyButton in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_BACK]:
		var users: Array[StringName] = []
		for a2: StringName in GameSettings.REBIND_ACTIONS:
			if _has(a2, _pad_button(b3)):
				users.append(a2)
		assert_int(users.size()).override_failure_message("pad %d: %s" % [b3, users]).is_equal(1)


func test_the_pad_bumpers_cycle_the_specials_of_the_weapon_in_hand() -> void:
	var h: Hero = _arena()
	Loadout.ichor = 20
	assert_bool(SkillNodes.buy(&"sword_spin")).is_true()
	var start: StringName = Loadout.rmb_of(&"ferrum")
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"special_next"
	ev.pressed = true
	h.combat._unhandled_input(ev)
	assert_int(h.combat.special_cycles).is_equal(1)
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_not_equal(String(start))
	ev.action = &"special_prev"
	h.combat._unhandled_input(ev)
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal(String(start))


func test_a_mouse_button_can_be_rebound_in_its_own_column() -> void:
	GameSettings.reset_store(ConfigStore.new("", false))
	assert_str(GameSettings.binding_text(&"attack_b", &"mouse")).is_equal("MOUSE R")
	var side: InputEventMouseButton = InputEventMouseButton.new()
	side.button_index = MOUSE_BUTTON_XBUTTON1
	side.pressed = true
	GameSettings.rebind(&"grapple", side)
	assert_str(GameSettings.binding_text(&"grapple", &"mouse")).is_equal("MOUSE BACK")
	assert_str(GameSettings.binding_text(&"grapple", &"key")).is_equal("E")  # the key column is untouched
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	assert_object(GameSettings._clean(wheel)).override_failure_message("the wheel is the specials' cycle, never bound").is_null()
	GameSettings.reset_to_default_inputs()
	assert_str(GameSettings.binding_text(&"grapple", &"mouse")).is_equal("MOUSE MID")


func test_bindings_saved_before_run_11_get_the_new_defaults_and_keep_ggs_own() -> void:
	var store: ConfigStore = ConfigStore.new("", false)
	GameSettings.reset_store(store)
	var k: InputEventKey = InputEventKey.new()
	k.physical_keycode = KEY_K
	var rmb: InputEventMouseButton = InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	var a_key: InputEventKey = InputEventKey.new()
	a_key.physical_keycode = KEY_A
	store.set_config(GameSettings.INPUT_SECTION, "attack_b", [k, rmb, GameSettings.event_of(["pad", JOY_BUTTON_Y])])
	store.set_config(GameSettings.INPUT_SECTION, "move_left", [a_key, GameSettings.event_of(["pad", JOY_BUTTON_DPAD_LEFT])])
	var changed: Array[StringName] = GameSettings.migrate_inputs()
	assert_array(changed).contains_exactly_in_any_order([&"attack_b", &"move_left"])
	var ab: Array = store.get_config(GameSettings.INPUT_SECTION, "attack_b", [])
	var got: Array[String] = []
	for e: Variant in ab:
		got.append(InputNames.short(e as InputEvent))
	assert_array(got).is_equal(["K", "MOUSE R", "PAD Y", "C", "MOUSE BACK", "MOUSE FWD"])
	var ml: Array = store.get_config(GameSettings.INPUT_SECTION, "move_left", [])
	assert_int(ml.size()).override_failure_message("GG's A kept, the d-pad gone").is_equal(1)
	assert_int(int(store.get_config(GameSettings.INPUT_META, "version", 0))).is_equal(GameSettings.INPUT_VERSION)
	assert_array(GameSettings.migrate_inputs()).is_empty()  # once


# ------------------------------------------------------------------ settings: AUTO-FIRE AT FULL CHARGE (lane A's behaviour, GG's switch)
func test_auto_fire_is_a_settings_row_and_the_combat_code_reads_it() -> void:
	GameSettings.reset_store(ConfigStore.new("", false))
	var pm: PauseMenu = PauseMenu.new()
	add_child(pm)
	pm.show_menu(true)
	pm._go(&"settings")
	var ids: Array = pm.rows().map(func(r: Dictionary) -> StringName: return r["id"])
	assert_array(ids).contains([&"auto_charge_fire"])
	assert_bool(HeroCombat.auto_charge()).is_true()  # default ON
	pm.row_index = ids.find(&"auto_charge_fire")
	pm.activate()
	assert_bool(bool(GameSettings.value(&"auto_charge_fire"))).is_false()
	assert_bool(HeroCombat.auto_charge()).is_false()
	pm.queue_free()


# ------------------------------------------------------------------ prompts follow the last device
func test_prompts_follow_the_last_device_used() -> void:
	assert_str(HeroHud.binding(&"parry")).is_equal("F")
	assert_str(InputPrompts.cap("Q")).is_equal("Q")
	InputPrompts.note(_pad_button(JOY_BUTTON_A))
	assert_bool(InputPrompts.pad()).is_true()
	assert_str(HeroHud.binding(&"parry")).is_equal("LT")
	assert_str(InputPrompts.cap("Q")).is_equal("DPAD DOWN")
	assert_str(HeroHud.card_lines(25.0)[1]).contains("RB SWAP SPECIAL")
	var k: InputEventKey = InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	InputPrompts.note(k)
	assert_bool(InputPrompts.pad()).is_false()
	assert_str(HeroHud.binding(&"parry")).is_equal("F")


# ------------------------------------------------------------------ 4. the quick iris
func test_the_quick_iris_is_about_half_a_second() -> void:
	RoomIris.register_f2()
	var total: int = 0
	for p: StringName in [&"close", &"breathe", &"shut", &"black", &"black", &"open"]:  # black twice: shut, then the wait after the load
		total += RoomIris.frames(p)
	assert_int(total).override_failure_message("%d frames" % total).is_between(26, 33)
	# Run 22 (R22-L12): QUICK IRIS retired (always quick): the Run 10 OFF side is gone


# ------------------------------------------------------------------ 4. Grimoire tooltips with numbers
func test_every_special_says_its_damage_cost_and_range() -> void:
	for n: Dictionary in SkillNodes.all():
		if n["kind"] != &"special":
			continue
		var ls: Array[String] = SkillNumbers.lines(n["id"])
		var all: String = " | ".join(ls)
		assert_str(all).override_failure_message("%s: %s" % [n["id"], all]).contains("DMG ")
		assert_str(all).contains("MANA 25")
		for l: String in ls:  # each line fits the info box without wrapping
			assert_int(UiStyle.width(l)).override_failure_message(l).is_less_equal(137)
		assert_str(all).contains("RANGE ")
	assert_array(SkillNumbers.lines(&"bow_quick_draw")).contains(["DRAW SPEED X1.25"])
	F2Tunables.set_value(&"mana_special_cost", 30.0)
	assert_str(" ".join(SkillNumbers.lines(&"sword_spin"))).contains("MANA 30")  # read live, never a copy


func test_a_door_prompt_written_with_q_shows_the_rebound_key() -> void:
	GameSettings.reset_store(ConfigStore.new("", false))
	var t: InputEventKey = InputEventKey.new()
	t.physical_keycode = KEY_T
	t.pressed = true
	GameSettings.rebind(&"interact", t)
	assert_str(InputPrompts.cap("Q")).is_equal("T")
	assert_str(InputPrompts.cap("ZZ")).is_equal("ZZ")  # not a key of any action: as written
	GameSettings.reset_to_default_inputs()
	assert_str(InputPrompts.cap("Q")).is_equal("Q")


# ------------------------------------------------------------------ the pacing fix: one sheet read per session
func test_a_drawing_cut_from_the_cached_sheet_is_the_same_as_its_own_get_image() -> void:
	var h: Hero = _arena()
	var sf: SpriteFrames = h.visual.sprite.sprite_frames
	assert_object(sf).is_not_null()
	var checked: int = 0
	for anim: StringName in sf.get_animation_names():
		var tex: Texture2D = sf.get_frame_texture(anim, 0)
		if not (tex is AtlasTexture):
			continue
		var a: Image = HeroWarmup.frame_image(tex)
		var b: Image = tex.get_image()
		if b.is_compressed():
			b.decompress()
		assert_object(a).is_not_null()
		assert_bool(a.get_size() == b.get_size()).override_failure_message("%s: %s vs %s" % [anim, a.get_size(), b.get_size()]).is_true()
		if b.get_format() != a.get_format():
			b.convert(a.get_format())
		assert_bool(a.get_data() == b.get_data()).override_failure_message(String(anim)).is_true()
		checked += 1
		if checked >= 6:
			break
	assert_int(checked).is_greater(0)
