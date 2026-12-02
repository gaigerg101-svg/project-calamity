extends GdUnitTestSuite
## Run 48 lead: MIGRATIONS[11] (SAVE_VERSION 11) switches AIR > R48 NO WINGS ON once in a saved file written before it (GG 24 Nov: "remove wings in this game").


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_version_11_removes_the_wings() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(11)
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(11, {}) as Dictionary
	assert_bool(tbl.has(&"r48w_no_wings")).override_failure_message("MIGRATIONS[11] lacks r48w_no_wings").is_true()
	assert_array(tbl[&"r48w_no_wings"] as Array).is_equal([false, true])
