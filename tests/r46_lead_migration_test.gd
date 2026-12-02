extends GdUnitTestSuite
## Run 46 lead: MIGRATIONS[8] switches the new Snow leopard fight ON once in a saved file written before Run 46 (SAVE_VERSION 8),
## and the row's own default is ON.


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_version_8_holds_the_new_fight() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(8)  # Run 47: 9
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(8, {}) as Dictionary
	assert_bool(tbl.has(&"r46f_new_fight")).is_true()
	assert_array(tbl[&"r46f_new_fight"] as Array).is_equal([false, true])


func test_the_row_defaults_on() -> void:
	RimefangR46.register_r46()
	assert_bool(RimefangR46.on()).is_true()
