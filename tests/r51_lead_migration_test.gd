extends GdUnitTestSuite
## Run 51 lead: MIGRATIONS[14] (SAVE_VERSION 14) switches every R51 row the lead turned ON once in a saved file written before Run 51.

const ON_ROWS: Array[StringName] = [&"r51_strings", &"r51_fixes", &"r51_transitions"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_version_14_holds_run_51_flips() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(14)
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(14, {}) as Dictionary
	for id: StringName in ON_ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[14] lacks %s" % id).is_true()
		assert_array(tbl[id] as Array).is_equal([false, true])
	assert_bool(F2Tunables.R51_STRINGS_DEFAULT).is_true()
	assert_bool(F2Tunables.R51_FIXES_DEFAULT).is_true()
	assert_bool(F2Tunables.R51_TRANSITIONS_DEFAULT).is_true()


func test_every_flipped_default_has_its_migration() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(14, {}) as Dictionary
	assert_bool(tbl.has(F2Tunables.R51_TRANSITIONS)).is_equal(F2Tunables.R51_TRANSITIONS_DEFAULT)
