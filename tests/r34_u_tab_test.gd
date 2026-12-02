extends GdUnitTestSuite
## Run 34 lane U, item 3 (class playtest 18 Nov, note 17: "the Tab skill tree is confusing"): the simple Tab lists only the powers he has (icon, name, key, <= 6 words),
## locked powers hidden, and the one or two upgrades his Ichor can buy; Tab / Esc close it. F2 FEEL > R34 SIMPLE TAB OFF = Run 33's Grimoire.

var _hero: Hero = null
var _screen: SkillTreeScreen = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	Kit.reset_for_test()
	HintTable.reload()
	SimpleTab.register_f2()
	SimpleTab.headless_on = true
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	SimpleTab.headless_on = false
	Kit.reset_for_test()
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return _hero


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func _ids() -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in SimpleTab.powers(_hero):
		out.append(String(r["id"]))
	return out


func test_a_begin_kit_lists_only_the_powers_he_owns_each_in_six_words_or_fewer() -> void:
	_arena()
	Kit.force_active = 1  # a BEGIN run with nothing but the start kit
	assert_array(_ids()).is_equal(["attack", "jump"])  # bare hands and the jump
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump"]:
		Kit.unlock(k)
	var ids: Array[String] = _ids()
	assert_bool(ids.has("parry") and ids.has("dash") and ids.has("double_jump")).override_failure_message("owned powers missing: %s" % [ids]).is_true()
	assert_bool(ids.has("grapple") or ids.has("float") or ids.has("wings")).override_failure_message("locked powers shown: %s" % [ids]).is_false()
	for r: Dictionary in SimpleTab.powers(_hero):
		assert_int(HintTable.word_count(String(r["text"]))).override_failure_message("%s: '%s'" % [r["id"], r["text"]]).is_less_equal(SimpleTab.max_words())
		assert_int(HintTable.word_count(String(r["name"]))).is_between(1, 3)
		assert_bool((r["keys"] as Array).size() >= 1).is_true()
		assert_bool(ResourceLoader.exists(String(r["icon"]))).override_failure_message("%s: no icon %s" % [r["id"], r["icon"]]).is_true()
	Kit.force_active = 0  # everything open (the Hall): the rest of the kit shows too
	assert_bool(_ids().has("grapple")).is_true()


func test_every_power_in_the_table_is_short_and_has_an_icon() -> void:
	assert_int(SimpleTab.max_words()).is_equal(6)
	var tab: Dictionary = HintTable.section("tab")
	assert_bool((tab["powers"] as Array).size() >= 6).is_true()
	assert_array(HintTable.problems()).override_failure_message("table: %s" % [HintTable.problems()]).is_empty()


func test_the_tab_opens_the_simple_screen_and_tab_or_esc_closes_it() -> void:
	_screen = SkillTreeScreen.attach(_arena())
	_screen.open()
	assert_bool(_screen.simple_on).is_true()
	assert_bool(_screen._simple.visible).is_true()
	assert_bool(_screen._face.visible).is_false()  # the old pages are not drawn
	assert_bool(get_tree().paused).is_true()
	_screen._unhandled_input(_key(KEY_TAB))
	assert_bool(_screen.is_open).is_false()
	assert_bool(_screen._simple.visible).is_false()
	_screen.open()
	_screen._unhandled_input(_key(KEY_ESCAPE))
	assert_bool(_screen.is_open).is_false()


func test_test_mode_and_the_off_side_keep_the_full_grimoire() -> void:
	_screen = SkillTreeScreen.attach(_arena())
	Loadout.set_value("test_mode", true)
	_screen.open()
	assert_bool(_screen.simple_on).is_false()
	assert_bool(_screen._face.visible).is_true()
	_screen.close()
	Loadout.set_value("test_mode", false)
	F2Tunables.set_value(SimpleTab.ROW, false)
	_screen.open()
	assert_bool(_screen.simple_on).is_false()
	assert_bool(_screen._face.visible).is_true()


func test_enter_buys_the_one_upgrade_his_ichor_can_pay() -> void:
	_screen = SkillTreeScreen.attach(_arena())
	Kit.force_active = 1
	Kit.unlock(&"weapon")
	Kit.unlock(&"ichor")
	Loadout.add_ichor(30)
	var tier0: int = TreePages.tier(Loadout.weapon)
	var purse0: int = Inventory.ichor()
	_screen.open()
	var ups: Array[Dictionary] = _screen._simple.upgrades(_hero)
	assert_bool(ups.size() >= 1 and ups.size() <= SimpleTab.MAX_UPGRADES).override_failure_message("upgrades: %d" % ups.size()).is_true()
	assert_bool(bool(ups[0]["can_pay"])).override_failure_message("cannot pay %s (cost %s, purse %d)" % [ups[0]["id"], ups[0]["cost"], Inventory.ichor()]).is_true()
	_screen._unhandled_input(_key(KEY_ENTER))
	assert_str(String(_screen._simple.last_result)).override_failure_message("buy answered %s for %s" % [_screen._simple.last_result, ups[0]["id"]]).is_equal("bought")
	assert_int(Inventory.ichor()).override_failure_message("purse %d -> %d, tier %d -> %d" % [purse0, Inventory.ichor(), tier0, TreePages.tier(Loadout.weapon)]).is_less(purse0)
