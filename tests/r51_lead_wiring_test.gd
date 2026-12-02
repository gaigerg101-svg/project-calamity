extends GdUnitTestSuite
## Run 51 lead (step 0 item 7): the three R51 rows exist at their defaults (OFF); the R51 STRINGS overlay (bit 16, lane T's file laid over AFTER the
## R50 files) follows the row and comes back when it goes OFF; RimefangClips.resolve returns the id with R51 TRANSITIONS OFF; the move's tempo index
## reaches the look.

const TMP: String = "user://tests/r51_lead_overlay.json"
var _old_path: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	for id: StringName in [F2Tunables.R51_TRANSITIONS, F2Tunables.R51_STRINGS, F2Tunables.R51_FIXES]:
		F2Tunables.set_value(id, false)
	_old_path = RimefangR46.r51_data_path
	RimefangR46._r50_cached_key = -1
	DirAccess.make_dir_recursive_absolute("user://tests")


func after_test() -> void:
	RimefangR46.r51_data_path = _old_path
	RimefangR46._r50_cached_key = -1
	F2Tunables.end_test()


func test_rows_registered_at_their_defaults() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r51()
	assert_bool(F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, not F2Tunables.R51_TRANSITIONS_DEFAULT)).is_equal(F2Tunables.R51_TRANSITIONS_DEFAULT)
	assert_bool(F2Tunables.get_b(F2Tunables.R51_STRINGS, not F2Tunables.R51_STRINGS_DEFAULT)).is_equal(F2Tunables.R51_STRINGS_DEFAULT)
	assert_bool(F2Tunables.get_b(F2Tunables.R51_FIXES, not F2Tunables.R51_FIXES_DEFAULT)).is_equal(F2Tunables.R51_FIXES_DEFAULT)


func test_r48_startup_registers_r51() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()
	assert_bool(F2Tunables.get_b(F2Tunables.R51_STRINGS, not F2Tunables.R51_STRINGS_DEFAULT)).is_equal(F2Tunables.R51_STRINGS_DEFAULT)


func test_strings_overlay_follows_the_row() -> void:
	var f: FileAccess = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify({"floors": {"tell_learned": 77}, "_note": "x"}))
	f.close()
	RimefangR46.r51_data_path = TMP
	var before: int = int((RimefangR46.r46_data()["floors"] as Dictionary).get("tell_learned", -1))
	assert_int(before).is_not_equal(77)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
	assert_int(RimefangR46.r50_key() & 16).is_equal(16)
	assert_int(int((RimefangR46.r46_data()["floors"] as Dictionary)["tell_learned"])).is_equal(77)
	assert_int(int((RimefangR46.r49_data()["floors"] as Dictionary)["tell_learned"])).is_equal(77)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)
	assert_int(int((RimefangR46.r46_data()["floors"] as Dictionary)["tell_learned"])).is_equal(before)


func test_resolve_returns_id_with_the_row_off() -> void:
	for t: int in 3:
		assert_str(RimefangClips.resolve("pounce", t, "gallop")).is_equal("pounce")
		assert_str(RimefangClips.resolve("rake1", t, "")).is_equal("rake1")


func test_pick_with_the_row_off_is_run_50() -> void:
	var look: R46Look = R46Look.new()
	look.r51_tempo = 2
	look.r51_prev = "gallop"
	var a: Dictionary = look.pick("pounce", &"tell", 0.5)
	look.r51_tempo = 0
	look.r51_prev = ""
	var b: Dictionary = look.pick("pounce", &"tell", 0.5)
	assert_int(int(a.get("frame", -1))).is_equal(int(b.get("frame", -2)))
	assert_str(String((a.get("clip", {}) as Dictionary).get("id", "a"))).is_equal(String((b.get("clip", {}) as Dictionary).get("id", "b")))
