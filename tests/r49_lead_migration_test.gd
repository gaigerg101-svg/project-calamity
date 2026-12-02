extends GdUnitTestSuite
## Run 49 lead: MIGRATIONS[12] (SAVE_VERSION 12) switches SNOW BOSS > R49 RIG ANIMATION and R49 DEN ON once in a saved file written before Run 49.

const FLIPS: Array[StringName] = [&"r49_rig_anim", &"r49_den"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_version_12_holds_run_49_flips() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(12)
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(12, {}) as Dictionary
	for id: StringName in FLIPS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[12] lacks %s" % id).is_true()
		assert_array(tbl[id] as Array).is_equal([false, true])
	assert_bool(F2Tunables.R49_RIG_ANIM_DEFAULT).is_true()
	assert_bool(F2Tunables.R49_DEN_DEFAULT).is_true()
