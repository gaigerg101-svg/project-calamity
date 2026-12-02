extends GdUnitTestSuite
## Run 46 lane F: the chain reaches the new fight only with SNOW BOSS > R46 NEW FIGHT ON (SnowPass.boss_scene -> lane R's shaft, whose factory builds RimefangR46),
## and OFF keeps Run 45's hall exactly (the lead's MIGRATIONS[8] decision reads this).


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_den", false)  # Run 49: this suite tests the R46 shaft and its fight (the R49 DEN row is the den's: tests/r49_f_*)
	RimefangR46.register_r46()


func after_test() -> void:
	F2Tunables.end_test()


func test_off_the_chain_goes_to_run_45s_hall() -> void:
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, false)
	assert_str(SnowPass.boss_scene()).is_not_equal(Arena46.SCENE)


func test_on_the_chain_goes_to_the_new_shaft() -> void:
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	assert_str(SnowPass.boss_scene()).is_equal(Arena46.SCENE)
	var b: Rimefang = RimefangR46.make_for(null)
	add_child(b)
	assert_bool(b is RimefangR46).override_failure_message("ON: the factory must build the new fight").is_true()
	b.free()
