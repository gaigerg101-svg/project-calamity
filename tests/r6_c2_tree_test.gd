extends GdUnitTestSuite
## Run 06 C2: the grimoire skill screen. The model (TreePages: nodes, layout, states, costs, what a click does) and the screen (pages, cursor,
## mouse, keys, the preview window). The picture itself is checked by eye (proofs/r6/tree/).

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	F2Tunables.clear_for_test()
	SkillTree.reset()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	WeaponTiers.clear_forced()
	UpgradePaths.clear_picks()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroCombat.showcase_only = true
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	F2Tunables.end_test()
	SkillTree.reset()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func _click(s: SkillTreeScreen, p: Vector2) -> void:
	var m: InputEventMouseButton = InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	m.position = p
	s._unhandled_input(m)


func _hover(s: SkillTreeScreen, p: Vector2) -> void:
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = p
	s._unhandled_input(m)


func _node(page: StringName, id: StringName) -> Dictionary:
	var n: Dictionary = TreePages.node_by_id(page, id)
	assert_bool(n.is_empty()).override_failure_message("no node %s on page %s" % [id, page]).is_false()
	return n


# ------------------------------------------------------------------ the pages and their nodes
func test_the_pages_are_the_shown_weapons_then_movement_and_gear() -> void:
	assert_array(TreePages.pages()).is_equal([&"ferrum", &"arcanum", &"sagitta", &"arms", &"movement", &"accessories"])  # Run 09 C3: the bow page is back
	HeroCombat.showcase_only = false
	assert_array(TreePages.pages()).is_equal([&"ferrum", &"arcanum", &"sagitta", &"umbra", &"arms", &"movement", &"accessories"])
	assert_str(TreePages.tab_label(&"ferrum")).is_equal("SWORD")
	assert_str(TreePages.tab_label(&"arcanum")).is_equal("MAGIC")


func test_every_plate_fits_the_screen_left_of_the_info_panel_and_none_overlap() -> void:
	for page: StringName in TreePages.pages():
		var seen: Array[Rect2] = []
		for n: Dictionary in TreePages.nodes(page):
			var r: Rect2 = n["rect"]
			assert_bool(Rect2(6, 40, 380, 314).encloses(r)).override_failure_message("%s %s sits at %s" % [page, n["id"], r]).is_true()
			assert_float(r.position.x).is_equal(floorf(r.position.x))
			for o: Rect2 in seen:
				assert_bool(o.intersects(r)).override_failure_message("%s %s overlaps another plate" % [page, n["id"]]).is_false()
			seen.append(r)


# ------------------------------------------------------------------ buying
func test_a_tier_costs_the_purse_and_goes_in_order() -> void:
	assert_int(TreePages.tier(&"ferrum")).is_equal(1)
	assert_int(Loadout.ichor).is_equal(12)
	var t2: Dictionary = _node(&"ferrum", &"tier:2")
	var t3: Dictionary = _node(&"ferrum", &"tier:3")
	assert_str(String(TreePages.state(t2))).is_equal("ready")
	assert_str(String(TreePages.state(t3))).override_failure_message("tier 3 before tier 2").is_equal("locked")
	assert_str(TreePages.needs_text(t3)).contains("TIER 2")
	assert_str(String(TreePages.activate(t3))).is_equal("locked")
	assert_str(String(TreePages.activate(t2))).is_equal("bought")
	assert_int(TreePages.tier(&"ferrum")).is_equal(2)
	assert_int(Loadout.ichor).is_equal(12 - TreePages.cost_of_tier(2))
	assert_str(String(TreePages.state(t2))).is_equal("owned")
	assert_str(String(TreePages.state(t3))).is_equal("ready")


func test_tier_4_picks_the_path_and_the_other_path_switches_for_free() -> void:
	TreePages.set_tier(&"ferrum", 3)
	var b4: Dictionary = _node(&"ferrum", &"tier:4:b")
	var a4: Dictionary = _node(&"ferrum", &"tier:4:a")
	assert_str(String(TreePages.state(b4))).is_equal("ready")
	assert_str(String(TreePages.state(a4))).is_equal("ready")
	var purse: int = Loadout.ichor
	assert_str(String(TreePages.activate(b4))).is_equal("bought")
	assert_int(TreePages.tier(&"ferrum")).is_equal(4)
	assert_str(String(TreePages.chosen_path(&"ferrum"))).is_equal("b")
	assert_int(Loadout.ichor).is_equal(purse - TreePages.cost_of_tier(4))
	assert_str(String(TreePages.state(b4))).is_equal("owned")
	assert_str(String(TreePages.state(a4))).override_failure_message("the path not picked").is_equal("other")
	assert_str(String(TreePages.state(_node(&"ferrum", &"tier:5:b")))).is_equal("ready")
	assert_str(String(TreePages.state(_node(&"ferrum", &"tier:5:a")))).is_equal("locked")
	purse = Loadout.ichor
	assert_str(String(TreePages.activate(a4))).is_equal("switched")
	assert_str(String(TreePages.chosen_path(&"ferrum"))).is_equal("a")
	assert_str(String(UpgradePaths.path_of(&"ferrum"))).override_failure_message("the game follows the pick").is_equal("a")
	assert_int(Loadout.ichor).override_failure_message("switching is free").is_equal(purse)
	assert_int(TreePages.tier(&"ferrum")).is_equal(4)


func test_an_empty_purse_cannot_buy() -> void:
	Loadout.set_value("ichor", 0)
	var t2: Dictionary = _node(&"ferrum", &"tier:2")
	assert_str(String(TreePages.state(t2))).is_equal("short")
	assert_str(TreePages.needs_text(t2)).contains("NEEDS")
	assert_str(String(TreePages.activate(t2))).is_equal("short")
	assert_int(TreePages.tier(&"ferrum")).is_equal(1)


func test_test_mode_makes_everything_free_and_a_click_sets_the_tier_straight() -> void:
	Loadout.set_value("test_mode", true)
	Loadout.set_value("ichor", 0)
	var t7: Dictionary = _node(&"ferrum", &"tier:7:b")
	assert_str(String(TreePages.state(t7))).is_equal("ready")
	assert_str(TreePages.cost_text(t7)).contains("FREE")
	assert_str(String(TreePages.activate(t7))).is_equal("set")
	assert_int(TreePages.tier(&"ferrum")).is_equal(7)
	assert_str(String(TreePages.chosen_path(&"ferrum"))).is_equal("b")
	assert_int(Loadout.ichor).is_equal(0)
	assert_str(String(TreePages.activate(_node(&"ferrum", &"tier:2")))).override_failure_message("test mode also steps back down").is_equal("set")
	assert_int(TreePages.tier(&"ferrum")).is_equal(2)


func test_a_dash_mode_that_needs_a_relic_is_locked_until_test_mode() -> void:
	var hook: Dictionary = _node(&"movement", &"dash:hook")
	var blink: Dictionary = _node(&"movement", &"dash:blink")
	assert_str(String(TreePages.state(hook))).is_equal("locked")
	assert_str(TreePages.needs_text(hook)).contains("LEVIATHAN")
	assert_str(String(TreePages.activate(hook))).is_equal("locked")
	assert_str(String(TreePages.activate(blink))).is_equal("equipped")
	assert_str(String(Loadout.selected_dash())).is_equal("blink")
	Loadout.set_value("test_mode", true)
	assert_str(String(TreePages.activate(hook))).is_equal("equipped")
	assert_str(String(Loadout.selected_dash())).is_equal("hook")


func test_the_movement_relics_still_switch_on_and_off_like_the_old_screen() -> void:
	F2Tunables.set_value(SkillTree.ALL_ID, false)
	var dj: Dictionary = _node(&"movement", &"skill:double_jump")
	var gr: Dictionary = _node(&"movement", &"skill:grapple")
	assert_str(String(TreePages.state(dj))).is_equal("ready")
	assert_str(String(TreePages.state(gr))).is_equal("locked")
	assert_str(String(TreePages.activate(dj))).is_equal("toggled")
	assert_bool(SkillTree.is_unlocked(&"double_jump")).is_true()
	assert_str(String(TreePages.state(gr))).is_equal("ready")
	TreePages.activate(dj)
	assert_bool(SkillTree.is_unlocked(&"double_jump")).is_false()


# ------------------------------------------------------------------ the previews
func test_every_tier_and_every_move_on_every_weapon_page_has_a_real_sheet_to_play() -> void:
	var missing: PackedStringArray = []
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta", &"umbra"]:
		for n: Dictionary in TreePages.nodes(w):
			if n["kind"] in [&"tier", &"alt"] and TreePages.fx_for(n) == &"":
				missing.append("%s %s" % [w, n["id"]])
	assert_array(missing).override_failure_message("no sheet for: %s" % ", ".join(missing)).is_empty()


# ------------------------------------------------------------------ the screen
func test_opening_pauses_the_game_and_locks_the_hero_and_closing_gives_both_back() -> void:
	_open()
	await _wait(2)
	assert_bool(get_tree().paused).is_true()
	assert_bool(_hero.input.is_locked(SkillTreeScreen.LOCK_REASON)).is_true()
	_screen._unhandled_input(_key(KEY_TAB))
	assert_bool(_screen.is_open).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_bool(_hero.input.is_locked()).is_false()


func test_the_screen_opens_on_the_weapon_in_hand_and_pages_turn_and_wrap() -> void:
	Loadout.weapon = &"arcanum"
	var s: SkillTreeScreen = _open()
	assert_str(String(s.page)).is_equal("arcanum")
	s._unhandled_input(_key(KEY_E))
	assert_str(String(s.page)).is_equal("sagitta")  # Run 09 C3: the bow page sits between magic and movement
	s._unhandled_input(_key(KEY_E))
	assert_str(String(s.page)).is_equal("arms")  # Run 12 D
	s._unhandled_input(_key(KEY_E))
	assert_str(String(s.page)).is_equal("movement")
	s._unhandled_input(_key(KEY_E))
	s._unhandled_input(_key(KEY_E))
	assert_str(String(s.page)).is_equal("ferrum")
	s._unhandled_input(_key(KEY_Q))
	assert_str(String(s.page)).is_equal("accessories")
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	s._unhandled_input(wheel)
	assert_str(String(s.page)).is_equal("ferrum")


func test_the_tier_slider_shows_in_test_mode_only_and_its_arrows_click() -> void:
	var s: SkillTreeScreen = _open()
	s.test_tier(1)
	assert_int(TreePages.tier(&"ferrum")).override_failure_message("the slider is test mode only").is_equal(1)
	Loadout.set_value("test_mode", true)
	_click(s, s.tier_button_rect(1).get_center())
	_click(s, s.tier_button_rect(1).get_center())
	assert_int(TreePages.tier(&"ferrum")).is_equal(3)
	s._unhandled_input(_key(KEY_PERIOD))
	assert_int(TreePages.tier(&"ferrum")).is_equal(4)
	s._unhandled_input(_key(KEY_COMMA))
	_click(s, s.tier_button_rect(-1).get_center())
	assert_int(TreePages.tier(&"ferrum")).is_equal(2)
	for i: int in 10:
		s.test_tier(-1)
	assert_int(TreePages.tier(&"ferrum")).override_failure_message("never below 1").is_equal(1)


func test_the_preview_window_plays_the_hovered_effect_at_scale_1_even_while_paused() -> void:
	var s: SkillTreeScreen = _open()
	s.select(&"tier:3")
	var sprite: AnimatedSprite2D = s.get_node(^"Preview/Effect") as AnimatedSprite2D
	assert_bool(sprite.visible).is_true()
	assert_bool(sprite.is_playing()).is_true()
	assert_vector(sprite.scale).is_equal(Vector2.ONE)
	assert_float(sprite.rotation).is_equal(0.0)
	assert_vector((s.get_node(^"Preview") as Control).scale).is_equal(Vector2.ONE)
	assert_bool(get_tree().paused).is_true()
	var f0: int = sprite.frame
	for i: int in 12:
		await get_tree().process_frame
	assert_bool(sprite.frame != f0 or not sprite.is_playing()).override_failure_message("the effect did not move while the game was paused").is_true()
	s.select(&"tier:4:b")
	assert_str(String(sprite.animation)).is_not_equal("")
	assert_int(sprite.sprite_frames.get_frame_count(sprite.animation)).is_greater(3)
	s.select(&"skill:ferrum_upgrade")
	assert_bool(sprite.visible).override_failure_message("a passive has no picture: the window is empty").is_false()


func test_the_preview_shows_the_tier_it_is_about_without_changing_the_hero_tier() -> void:
	var s: SkillTreeScreen = _open()
	assert_int(TreePages.tier(&"ferrum")).is_equal(1)
	s.select(&"tier:6:a")
	assert_int(TreePages.tier(&"ferrum")).override_failure_message("hovering must not change the tier").is_equal(1)
	assert_bool(WeaponTiers.forced.has(&"ferrum")).override_failure_message("forced tier left behind").is_false()
	var sprite: AnimatedSprite2D = s.get_node(^"Preview/Effect") as AnimatedSprite2D
	assert_bool(sprite.visible).is_true()


# ------------------------------------------------------------------ the pad
func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	return e


func test_a_passive_counts_only_when_its_own_switch_is_on_even_with_unlock_all() -> void:
	var keen: Dictionary = _node(&"ferrum", &"skill:ferrum_upgrade")
	assert_bool(SkillTree.unlock_all()).is_true()
	assert_str(String(TreePages.state(keen))).override_failure_message("UNLOCK ALL alone must not show the passive as switched on").is_equal("ready")
	assert_float(SkillTree.mod(&"ferrum", &"hit_refund_add")).is_equal(0.0)
	assert_str(String(TreePages.activate(keen))).is_equal("toggled")
	assert_str(String(TreePages.state(keen))).is_equal("owned")
	assert_float(SkillTree.mod(&"ferrum", &"hit_refund_add")).override_failure_message("the click really turns the mana bonus on").is_equal(2.0)
	TreePages.activate(keen)
	assert_float(SkillTree.mod(&"ferrum", &"hit_refund_add")).is_equal(0.0)
