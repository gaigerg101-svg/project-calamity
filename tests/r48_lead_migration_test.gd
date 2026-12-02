extends GdUnitTestSuite
## Run 48 lead: MIGRATIONS[10] switches the ending's lying breath and the finale camera settle ON once in a saved file written before
## Run 48 (SAVE_VERSION 10). The flinch is not in it: it stays OFF (GG keeps the freeze).

const FLIPS: Array[StringName] = [&"r48_lying_breath", &"r48_settle"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_version_10_holds_run_48_flips() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(10)
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(10, {}) as Dictionary
	for id: StringName in FLIPS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[10] lacks %s" % id).is_true()
		assert_array(tbl[id] as Array).is_equal([false, true])
	assert_bool(tbl.has(&"r48_flinch")).override_failure_message("the flinch must not migrate ON").is_false()
	assert_bool(F2Tunables.R48_LYING_DEFAULT).is_true()
	assert_bool(F2Tunables.R48_SETTLE_DEFAULT).is_true()
	assert_bool(F2Tunables.R48_FLINCH_DEFAULT).is_false()
