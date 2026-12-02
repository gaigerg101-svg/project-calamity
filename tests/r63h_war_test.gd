extends GdUnitTestSuite
## Run 63 H (B3, docs/goal63/MOMENTS_procession.md s. 3 + 3v2, BOSSES > R63 WAR + HALL BOSS pinned ON and OFF): the Iron Procession's row numbers laid
## over its data (R63BossData): OFF = Run 62's numbers exactly; ON = P2 / P3 faster, the lead shot (never drawn by weight), the big rings, the plates.

func before_test() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()
	R57Boss.reset_for_test()


func after_test() -> void:
	R57Boss.reset_for_test()
	F2Tunables.clear_for_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R63Scope.ROW_BOSS_WH, on)
	R57Boss.reset_for_test()
	assert_bool(R63Scope.boss_wh()).is_equal(on)


func test_off_is_run_62s_numbers() -> void:
	_row(false)
	assert_array(R57Boss.data().get("gap_f") as Array).is_equal([54.0, 44.0, 37.0])
	assert_bool(R57Boss.move_data(&"lead_shot").is_empty()).is_true()
	assert_float(float(R57Boss.move_data(&"leap_slam").get("wave_px", 0))).is_equal(80.0)
	assert_bool(R57Boss.data().has("r63_plate_lines")).is_false()


func test_on_lays_the_block_over() -> void:
	_row(true)
	assert_array(R57Boss.data().get("gap_f") as Array).is_equal([46.0, 27.0, 23.0])  # readings 1-4 (docs/goal63/MOMENTS_procession.md s. 5)
	assert_array(R57Boss.data().get("walk_px_tick") as Array).is_equal([1.2, 1.6, 3.5])
	assert_array(R57Boss.data().get("r63_plate_lines") as Array).is_equal([0.867, 0.733, 0.6])
	assert_float(float(R57Boss.data().get("r63_p1_chip", 0.0))).is_equal(0.35)
	var ls: Dictionary = R57Boss.move_data(&"lead_shot")
	assert_int(int(ls.get("tell_f", 0))).is_greater_equal(46)
	assert_str(String(ls.get("owner", ""))).is_equal("turret")
	var leap: Dictionary = R57Boss.move_data(&"leap_slam")
	assert_float(float(leap.get("wave_px", 0))).is_equal(160.0)  # 2x Run 62's reach
	assert_int(int(leap.get("ring2_f", 0))).is_greater_equal(34)  # one hop cannot clear both rings
	assert_int(int(leap.get("tell_f", 0))).is_equal(36)  # a key the block does not name is Run 62's


func test_no_tell_is_shorter_with_the_row() -> void:
	_row(false)
	var off: Dictionary = (R57Boss.data().get("moves") as Dictionary).duplicate(true)
	_row(true)
	for k: Variant in off.keys():
		var a: int = int((off[k] as Dictionary).get("tell_f", 0))
		var b: int = int(R57Boss.move_data(StringName(String(k))).get("tell_f", 0))
		assert_int(b).override_failure_message("%s's tell shortened by the row" % String(k)).is_greater_equal(a)


func test_the_reader_names_the_lead_mark() -> void:
	var tells: Dictionary = R57Boss.data().get("tells", {}) as Dictionary
	assert_bool(tells.has("lead_mark")).is_true()
	assert_str(String((tells["lead_mark"] as Dictionary).get("kind", ""))).is_equal("red")  # never gold: gold = the ram's end and the bolt only
