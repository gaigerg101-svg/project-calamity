extends GdUnitTestSuite
## Run 32 L item 4 (GG: "boss fight still feels clunky"): the Sapheart's worst clunks, fixed. (1) every charge's aim is locked >= 16 ticks
## before it flies (a person reads the lock, then moves); (2) its branch ledges are as wide as their drawings (the contact check; here:
## each at least 97 px). The hurtbox's width (104, its drawn flanks) is read by the balance runs (dealt per swing).


func before_test() -> void:
	F2Tunables.clear_for_test()
	Sapheart._raw = {}


func after_test() -> void:
	F2Tunables.end_test()


func test_every_charge_is_locked_long_enough_to_read() -> void:
	var j: Dictionary = Sapheart.move(&"triple_dash")
	assert_int(int(j["tell_f"]) - int(j["lock_f"])).is_greater_equal(16)
	assert_int(int(j["link_f"]) - int(j["link_lock_f"])).is_greater_equal(16)
	assert_int(int(j["link_f"])).is_greater_equal(30)


func test_the_branch_ledges_are_as_wide_as_drawn() -> void:
	var plats: Array = (load("res://rooms/boss/forest_boss.gd") as GDScript).get_script_constant_map()["WIDE_PLATFORMS"] as Array
	assert_int(plats.size()).is_equal(8)
	for r: Rect2 in plats:
		assert_float(r.size.x).is_greater_equal(97.0)
