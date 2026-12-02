extends GdUnitTestSuite
## Run 35 lane U, item 2 (GG 19 Nov: "show better what type you're currently using, not with text"; rule U5, mock docs/goal35/ui/hud_mock_*.png): the HUD shows the weapon in hand
## as one big framed picture with its special as a round glass that fills with mana, a short pop on a switch, and 0 words (no key digit, no name tag). F2 SKILLS > R35 WEAPON HUD OFF = Run 34's.

var _hero: Hero = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	R35Hud.register_f2()
	Kit.reset_for_test()
	HeroHud.enabled = false  # the arena hero gets no HUD of its own: each test attaches one
	HeroHud.card_seen = true


func after_test() -> void:
	get_tree().paused = false
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.reset_for_test()
	HeroHud.enabled = true
	HeroHud.card_seen = false
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _hud() -> HeroHud:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return HeroHud.attach(_hero)


func test_a_the_row_is_on_and_the_glass_fills_with_mana_over_the_specials_price() -> void:
	assert_bool(R35Hud.on()).is_true()
	assert_float(R35Hud.fill_frac(0.0, 25.0)).is_equal(0.0)
	assert_float(R35Hud.fill_frac(10.0, 25.0)).is_equal_approx(0.4, 0.001)
	assert_float(R35Hud.fill_frac(60.0, 25.0)).is_equal(1.0)  # never over the top
	assert_int(R35Hud.liquid_rows(0.0)).is_equal(0)
	assert_int(R35Hud.liquid_rows(1.0)).is_equal(2 * (R35Hud.GLASS_R - 1))
	assert_int(R35Hud.liquid_rows(0.5)).is_equal(R35Hud.GLASS_R - 1)


func test_b_the_hud_has_the_weapon_part_and_it_follows_the_story_kit() -> void:
	var hud: HeroHud = _hud()
	await _wait(2)
	assert_bool(hud.parts.has(&"R35Weapon")).is_true()
	Kit.force_active = 1  # BEGIN with nothing: no weapon, no picture
	Kit.reset_for_test()
	Kit.force_active = 1
	assert_bool(HeroHud.part_shown(&"R35Weapon")).is_false()
	Kit.unlock(&"weapon")
	assert_bool(HeroHud.part_shown(&"R35Weapon")).is_true()


func test_c_a_weapon_switch_pops_the_frame_for_a_few_ticks_with_no_name() -> void:
	var hud: HeroHud = _hud()
	await _wait(4)
	assert_int(hud.pop_f).is_equal(0)
	_hero.combat.select_weapon(&"arcanum")
	await _wait(2)
	assert_int(hud.pop_f).override_failure_message("pop_f %d after a switch" % hud.pop_f).is_greater(0)
	assert_int(R35Hud.hop(R35Hud.pop_ticks())).is_equal(R35Hud.pop_px())  # it lifts at the start
	assert_int(R35Hud.hop(1)).is_equal(0)  # and settles
	await _wait(R35Hud.pop_ticks() + 4)
	assert_int(hud.pop_f).is_equal(0)


func test_d_the_hud_piece_has_no_words() -> void:
	# the picture is drawn from rects, textures and discs: no UiStyle.text, no draw_string, no key digit
	var src: String = FileAccess.get_file_as_string("res://game/ui/r35_hud.gd")
	assert_bool("UiStyle.text(" in src or "draw_string" in src).is_false()
	assert_int(CombatConfig.get_i("r35u", "hud_max_words", -1)).is_equal(0)
	# and the old slots with their key digit and the name tag are not drawn while it is ON: the hooks in the HUD read the same row
	var hud_src: String = FileAccess.get_file_as_string("res://game/ui/hero_hud.gd")
	assert_bool("if not R35Hud.on() and tag_f > 0" in hud_src).is_true()
	assert_bool("if not R35Hud.on():\n\t\t\t\t_draw_weapon(c)" in hud_src).is_true()


func test_e_the_off_side_is_the_old_hud() -> void:
	F2Tunables.set_value(R35Hud.ROW, false)
	assert_bool(R35Hud.on()).is_false()
	var hud: HeroHud = _hud()
	await _wait(2)
	assert_bool(hud.parts.has(&"WeaponIcon") and hud.parts.has(&"SpecialIcon")).is_true()  # the old slots are still built
