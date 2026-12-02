extends GdUnitTestSuite
## Run 50 lead: MIGRATIONS[13] (SAVE_VERSION 13) switches every R50 row the lead turned ON once in a saved file written before Run 50.

const ON_ROWS: Array[StringName] = [&"r50_frames", &"r50_telegraphs", &"r50_new_attacks"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_version_13_holds_run_50_flips() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(13)
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(13, {}) as Dictionary
	for id: StringName in ON_ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[13] lacks %s" % id).is_true()
		assert_array(tbl[id] as Array).is_equal([false, true])
	assert_bool(F2Tunables.R50_FRAMES_DEFAULT).is_true()
	assert_bool(F2Tunables.R50_TELEGRAPHS_DEFAULT).is_true()
	assert_bool(F2Tunables.R50_NEW_ATTACKS_DEFAULT).is_true()
