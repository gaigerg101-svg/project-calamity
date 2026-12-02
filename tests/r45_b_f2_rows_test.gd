extends GdUnitTestSuite
## Run 45 lane B (the Run 21 rule: "register F2 rows in setup, never lazily"): the three rows of this lane exist after the bosses' own register functions ran (the loadout's setup calls Sapheart.register_f2(),
## the Snow arena's setup Rimefang.register_f2()), with no arena built, and all three are ON by default (the lead played them on 22 Nov: MIGRATIONS[7] false -> true).


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_the_boss_death_and_serpent_rows_exist_from_the_loadouts_setup() -> void:
	Sapheart.register_f2()
	assert_bool(F2Tunables.has(BossDeath.ROW)).override_failure_message("R45 BOSS DEATH is not registered by Sapheart.register_f2()").is_true()
	assert_bool(F2Tunables.has(RotSerpent.TUBE_ROW)).override_failure_message("R45 SERPENT NEW BODY is not registered by Sapheart.register_f2()").is_true()
	assert_bool(BossDeath.on()).override_failure_message("R45 BOSS DEATH is OFF by default").is_true()
	assert_bool(RotSerpent.tube_on()).override_failure_message("R45 SERPENT NEW BODY is OFF by default").is_true()


func test_the_rimefang_row_exists_from_the_snow_setup() -> void:
	Rimefang.register_f2()
	assert_bool(F2Tunables.has(RimefangR45.NEW_ROW)).override_failure_message("R45 RIMEFANG NEW BODY is not registered by Rimefang.register_f2()").is_true()
	assert_bool(RimefangR45.on()).override_failure_message("R45 RIMEFANG NEW BODY is OFF by default").is_true()
