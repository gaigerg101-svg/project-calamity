extends GdUnitTestSuite
## Run 47 lead: MIGRATIONS[9] switches Desire's three fluid rows and the leopard's swing in-betweens ON once in a saved file written before
## Run 47 (SAVE_VERSION 9).

const FLIPS: Array[StringName] = [&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall", &"r47a_leopard_swing"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_version_9_holds_run_47_flips() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(9)  # Run 48: 10
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(9, {}) as Dictionary
	for id: StringName in FLIPS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[9] lacks %s" % id).is_true()
		assert_array(tbl[id] as Array).is_equal([false, true])
