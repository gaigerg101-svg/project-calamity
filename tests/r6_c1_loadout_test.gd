extends GdUnitTestSuite
## Run 06 C1: the Loadout (data, saving, unlocks, cycling, F2 rows) and the RMB alternates (data/attacks/alt/*.tres with alt_of).
## Nothing here touches the real user://loadout.cfg: the autoload does not persist in a headless run, and the saving test points
## save_path at a temp file first and puts everything back.

const TMP: String = "user://tests/r6_c1_loadout.cfg"


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Loadout.save_path = Loadout.SAVE_PATH
	F2Tunables.clear_for_test()


func after_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Loadout.save_path = Loadout.SAVE_PATH
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	HeroCombat.showcase_only = true
	F2Tunables.end_test()


func test_defaults_are_the_game_before_run_06() -> void:
	assert_str(String(Loadout.weapon)).is_equal("ferrum")
	assert_str(String(Loadout.dash_mode())).is_equal("dash")
	assert_array(Loadout.accessories()).is_equal([&"", &""])
	assert_bool(Loadout.test_mode).is_false()
	for w: StringName in [&"ferrum", &"arcanum", &"umbra", &"sagitta"]:
		assert_str(String(Loadout.rmb_of(w))).is_equal("")
		assert_int(Loadout.tier_of(w)).is_equal(1)
	assert_bool(Loadout.persist).override_failure_message("a headless run must never save the real loadout").is_false()
	assert_bool(Loadout.save()).is_false()


func test_set_value_emits_once_and_ignores_the_same_value() -> void:
	var seen: Array[StringName] = []
	var cb: Callable = func(k: StringName) -> void: seen.append(k)
	Loadout.changed.connect(cb)
	Loadout.set_value("dash_mode", &"blink")
	Loadout.set_value("dash_mode", &"blink")
	Loadout.set_value("accessory:1", &"thorn_sigil")
	Loadout.set_value("rmb_alt:ferrum", &"spin_slash")
	Loadout.changed.disconnect(cb)
	assert_array(seen).is_equal([&"dash_mode", &"accessory:1", &"rmb_alt:ferrum"])
	assert_bool(Loadout.has_accessory(&"thorn_sigil")).is_true()
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("spin_slash")
	assert_str(String(Loadout.dash_mode())).is_equal("blink")


func test_veil_of_the_hollow_makes_the_dash_a_blink() -> void:
	Loadout.set_value("dash_mode", &"hook")
	assert_str(String(Loadout.dash_mode())).is_equal("hook")
	Loadout.set_value("accessory:0", &"veil_hollow")
	assert_str(String(Loadout.dash_mode())).is_equal("blink")
	Loadout.set_value("accessory:0", &"")
	assert_str(String(Loadout.dash_mode())).is_equal("hook")


func test_the_saved_file_round_trips_and_is_not_the_real_one() -> void:
	HeroCombat.showcase_only = false  # Run 07 B0: the daggers are hidden by default; a hidden weapon in a save goes back to the sword (r7_b0_test)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	Loadout.save_path = TMP
	Loadout.persist = true
	Loadout.set_value("weapon", &"umbra")
	Loadout.set_value("dash_mode", &"ram")
	Loadout.set_value("accessory:0", &"ember_greaves")
	Loadout.set_value("accessory:1", &"storm_choker")
	Loadout.set_value("rmb_alt:umbra", &"life_steal")
	Loadout.set_value("tier:umbra", 5)
	Loadout.set_value("path:umbra", &"b")
	Loadout.set_value("test_mode", true)
	assert_bool(FileAccess.file_exists(TMP)).is_true()
	Loadout.reset_to_defaults()
	assert_str(String(Loadout.weapon)).is_equal("ferrum")
	assert_bool(Loadout.load_saved()).is_true()
	assert_str(String(Loadout.weapon)).is_equal("umbra")
	assert_str(String(Loadout.dash_mode())).is_equal("ram")
	assert_array(Loadout.accessories()).is_equal([&"ember_greaves", &"storm_choker"])
	assert_str(String(Loadout.rmb_of(&"umbra"))).is_equal("life_steal")
	assert_int(Loadout.tier_of(&"umbra")).is_equal(5)
	assert_str(String(Loadout.path_of(&"umbra"))).is_equal("b")
	assert_bool(Loadout.test_mode).is_true()
	assert_bool(Loadout.autoapply).is_true()
	# a missing file changes nothing
	Loadout.reset_to_defaults()
	Loadout.save_path = "user://tests/does_not_exist.cfg"
	assert_bool(Loadout.load_saved()).is_false()
	assert_str(String(Loadout.weapon)).is_equal("ferrum")


func test_unlocks_the_relics_stay_unlocks_and_test_mode_opens_all() -> void:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	assert_bool(Loadout.is_unlocked(&"dash_mode", &"dash", hero)).is_true()
	assert_bool(Loadout.is_unlocked(&"dash_mode", &"blink", hero)).is_true()
	assert_bool(Loadout.is_unlocked(&"dash_mode", &"hook", hero)).is_false()
	assert_bool(Loadout.is_unlocked(&"dash_mode", &"ram", hero)).is_false()
	hero.relics.set_from(["line", "rampart"])
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	assert_bool(Loadout.is_unlocked(&"dash_mode", &"hook", hero)).is_true()
	assert_bool(Loadout.is_unlocked(&"dash_mode", &"ram", hero)).is_true()
	hero.relics.set_from([])
	Loadout.set_value("dash_mode", &"hook")
	assert_str(String(Loadout.dash_mode_for(hero))).override_failure_message("locked Hook falls back to the dash").is_equal("dash")
	Loadout.set_value("test_mode", true)
	assert_str(String(Loadout.dash_mode_for(hero))).is_equal("hook")
	assert_bool(Loadout.is_unlocked(&"rmb_alt", &"ferrum:reaper", hero)).is_true()
	MoveKit.drop(hero)


func test_cycle_visits_the_unlocked_options_and_wraps() -> void:
	assert_str(String(Loadout.cycle(&"dash_mode"))).is_equal("blink")
	assert_str(String(Loadout.cycle(&"dash_mode"))).is_equal("dash")  # hook and ram are locked
	Loadout.set_value("test_mode", true)
	assert_str(String(Loadout.cycle(&"dash_mode"))).is_equal("blink")
	assert_str(String(Loadout.cycle(&"dash_mode"))).is_equal("hook")
	assert_str(String(Loadout.cycle(&"dash_mode"))).is_equal("ram")
	assert_str(String(Loadout.cycle(&"dash_mode"))).is_equal("dash")
	assert_str(String(Loadout.cycle(&"rmb_alt"))).is_equal("spin_slash")
	assert_str(String(Loadout.cycle(&"rmb_alt"))).is_equal("charged_cleave")
	assert_str(String(Loadout.cycle(&"rmb_alt"))).is_equal("reaper")
	assert_str(String(Loadout.cycle(&"rmb_alt"))).is_equal("")
	# an accessory slot never offers what the other slot wears
	Loadout.set_value("accessory:1", &"ember_greaves")
	var first: StringName = Loadout.cycle(&"accessory0")
	assert_str(String(first)).is_equal("seraph_wings")
	assert_int(Loadout.options("accessories").size()).override_failure_message("five accessories are offered").is_equal(5)
	assert_int(Loadout.options_all("accessories").size()).override_failure_message("Run 09: the Thorn Sigil is retired, not just hidden: five in all").is_equal(5)


func test_every_alternate_has_a_move_with_alt_of() -> void:
	var seen: int = 0
	for w: StringName in [&"ferrum", &"arcanum", &"umbra", &"sagitta"]:
		var base: Dictionary = SkillTree.special_def(w)
		for row: Variant in Loadout.options("rmb_alts:" + String(w)):
			var r: Dictionary = row as Dictionary
			if String(r["id"]) == "":
				continue
			Loadout.set_value("rmb_alt:" + String(w), StringName(r["id"]))
			var d: AttackData = Loadout.alt_attack(w)
			assert_object(d).override_failure_message("no move for %s %s" % [w, r["id"]]).is_not_null()
			assert_str(String(d.id)).is_equal("%s_%s" % [w, r["id"]])
			assert_str(String(d.alt_of)).override_failure_message("%s alt_of" % d.id).is_equal(String(base["attack"]))
			seen += 1
		Loadout.set_value("rmb_alt:" + String(w), &"")
		assert_object(Loadout.alt_attack(w)).is_null()
	assert_int(seen).is_equal(10)  # 3 sword + 3 magic + 2 daggers + 2 bow


func test_the_equipped_alternate_replaces_the_special_and_launches_directly() -> void:
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	HeroCombat.showcase_only = false
	hero.combat.set_slot(&"a", &"ferrum")
	hero.combat.mana = 100.0
	Loadout.set_value("rmb_alt:ferrum", &"spin_slash")
	Input.action_press(&"attack_b")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"attack_b")
	assert_str(String(hero.combat.runner.data.id)).override_failure_message("the special ran %s" % hero.combat.runner.data.id).is_equal("ferrum_spin_slash")
	assert_str(String(hero.state)).override_failure_message("a direct launch is not a dash").is_not_equal("dash")
	MoveKit.drop(hero)
	# and the base special when no alternate is equipped
	hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	hero.combat.set_slot(&"a", &"ferrum")
	Loadout.set_value("rmb_alt:ferrum", &"")
	hero.combat.mana = 100.0
	Input.action_press(&"attack_b")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"attack_b")
	assert_str(String(hero.combat.runner.data.id)).is_equal("ferrum_dash_slash")
	MoveKit.drop(hero)


func test_apply_to_puts_the_weapon_and_the_accessories_on_the_hero() -> void:
	HeroCombat.showcase_only = false  # Run 07 B0: the bow is hidden by default
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	Loadout.set_value("test_mode", true)
	Loadout.set_value("weapon", &"sagitta")
	Loadout.set_value("accessory:0", &"ember_greaves")
	Loadout.set_value("accessory:1", &"grave_lantern")
	Loadout.apply_to(hero)
	assert_str(String(hero.combat.weapon)).is_equal("sagitta")
	assert_bool(hero.combat.accessories.has_accessory(&"ember_greaves")).is_true()
	assert_bool(hero.combat.accessories.has_accessory(&"grave_lantern")).is_true()
	assert_bool(hero.has_node(^"AccessoryEffects")).is_true()
	Loadout.set_value("accessory:0", &"")
	assert_bool(hero.combat.accessories.has_accessory(&"ember_greaves")).override_failure_message("a change reaches the hero in the group").is_false()
	# the hero's own weapon keys write back
	hero.combat.set_slot(&"a", &"umbra")
	assert_str(String(Loadout.weapon)).is_equal("umbra")
	MoveKit.drop(hero)


func test_f2_rows_follow_the_loadout_and_set_it() -> void:
	Loadout.register_f2()
	for id: StringName in [Loadout.F2_WEAPON, Loadout.F2_RMB, Loadout.F2_DASH, Loadout.F2_ACC[0], Loadout.F2_ACC[1]]:
		assert_bool(F2Tunables.has(id)).override_failure_message("no F2 row %s" % id).is_true()
	assert_bool(F2Tunables.has(Loadout.F2_TEST)).is_true()
	assert_str(F2Tunables.section_of(Loadout.TAB)).is_equal("PLAYER")
	assert_str(F2Tunables.section_of(Loadout.TEST_TAB)).is_equal("CHEATS")
	F2Tunables.set_value(Loadout.F2_DASH, 1.0)
	assert_str(String(Loadout.dash_mode())).is_equal("blink")
	F2Tunables.set_value(Loadout.F2_ACC[1], 4.0)
	assert_str(String(Loadout.accessories()[1])).override_failure_message("Run 07 B0: number 4 is the Storm Choker now (no Thorn Sigil)").is_equal("storm_choker")
	F2Tunables.set_value(Loadout.F2_WEAPON, 1.0)
	assert_str(String(Loadout.weapon)).is_equal("arcanum")
	F2Tunables.set_value(Loadout.F2_RMB, 2.0)
	assert_str(String(Loadout.rmb_of(&"arcanum"))).is_equal("starfall")
	F2Tunables.set_value(Loadout.F2_TEST, true)
	assert_bool(Loadout.test_mode).is_true()
	# and the other way: a cycle moves the rows
	Loadout.set_value("dash_mode", &"hook")
	assert_float(float(F2Tunables.value(Loadout.F2_DASH))).is_equal(2.0)
	# the rows are transient: they never reach f2_tunables.cfg
	assert_bool(F2Tunables.transient.has(Loadout.F2_DASH)).is_true()
	assert_str(String(F2Tunables.row(&"loadout_info_now")["default"])).contains("ARCANUM")


func test_a_saved_loadout_goes_onto_a_hero_that_spawns() -> void:
	Loadout.set_value("accessory:0", &"ember_greaves")
	Loadout.autoapply = true  # what load_saved() sets in live play
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	await get_tree().process_frame
	assert_bool(hero.combat.accessories.has_accessory(&"ember_greaves")).override_failure_message("the saved accessory did not reach the new hero").is_true()
	MoveKit.drop(hero)
	Loadout.autoapply = false
	hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	await get_tree().process_frame
	assert_bool(hero.combat.accessories.has_accessory(&"ember_greaves")).override_failure_message("without a saved file a new hero starts clean").is_false()
	MoveKit.drop(hero)
