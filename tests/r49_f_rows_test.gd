extends GdUnitTestSuite
## Run 49 lane F, step 0: the two F2 SNOW BOSS rows (R49 RIG ANIMATION `r49_rig_anim`, R49 DEN `r49_den`) register in SETUP (every entry path shows them, lanes R and A
## read them), default OFF until the lead's look flips them, and re-registering keeps a set value. Also: the fight runner's --arena=49 is a soft failure while the den is missing.


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_both_rows_register_at_startup_in_the_snow_boss_tab_default_on() -> void:
	Loadout.register_f2()  # the startup call (loadout.gd -> F2Tunables.register_r48 -> register_r49)
	for id: StringName in [&"r49_rig_anim", &"r49_den"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s not registered at startup" % id).is_true()
		var r: Dictionary = F2Tunables.row(id)
		assert_bool(bool(r.get("default", false))).override_failure_message("%s defaults ON since Run 49's lead flip (MIGRATIONS[12])" % id).is_true()
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s must read ON at first" % id).is_true()
	var tabs: Array = (F2Tunables.tabs.get("SNOW BOSS", []) as Array)
	var ids: Array[String] = []
	for v: Variant in tabs:
		ids.append(String((v as Dictionary).get("id", "")))
	assert_bool(ids.has("r49_rig_anim") and ids.has("r49_den")).override_failure_message("both rows sit in SNOW BOSS, got %s" % str(ids)).is_true()
	assert_str(String(F2Tunables.row(&"r49_rig_anim").get("label", ""))).is_equal("R49 RIG ANIMATION")
	assert_str(String(F2Tunables.row(&"r49_den").get("label", ""))).is_equal("R49 DEN")


func test_the_rows_are_one_call_away_for_a_test_that_clears_the_table() -> void:
	F2Tunables.register_r49()
	assert_bool(F2Tunables.has(&"r49_den")).is_true()
	F2Tunables.set_value(&"r49_den", true)
	F2Tunables.register_r49()  # re-registering keeps the value
	assert_bool(F2Tunables.get_b(&"r49_den", false)).override_failure_message("re-registering must not reset a set row").is_true()
	F2Tunables.set_value(&"r49_rig_anim", false)
	F2Tunables.register_r49()
	assert_bool(F2Tunables.get_b(&"r49_rig_anim", true)).override_failure_message("re-registering must not reset an OFF row either").is_false()


func test_the_runner_names_the_den_scene_and_its_jump_beat_key() -> void:
	var src: String = FileAccess.get_file_as_string("res://tools/r46f/r46f_fight.gd")
	assert_bool(src.contains("--arena=49") and src.contains("rooms/snow/boss49/arena49.tscn") and src.contains("DEN MISSING")).override_failure_message("the runner must take --arena=49 and fail soft").is_true()
