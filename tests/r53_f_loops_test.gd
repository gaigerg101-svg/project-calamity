extends GdUnitTestSuite
## Run 53 lane F, leftover 6 (Run 52 NEXT 1): the Wasteland soldiers' slow idle / walk loops play at 10 fps where R53 FLOW acts
## (data/flow_r53/wasteland/clip_fps.json, one R53 hunk in EnemyArt.frame_at); the sheet's own fps everywhere else and with the row OFF.
## Every retimed clip has 4+ drawings (the lead's limit) and is a loop.

var _force0: int = -1


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r53()
	_force0 = R53Scope.force
	R53Scope.force = 1
	R53Flow.reset_for_test()


func after_test() -> void:
	R53Scope.force = _force0
	R53Flow.reset_for_test()
	F2Tunables.end_test()


func test_the_soldiers_loops_play_at_10_fps_on() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	assert_int(R53Flow.clip_fps(&"wl_trooper_r43", &"idle", 8)).is_equal(10)
	assert_int(R53Flow.clip_fps(&"wl_grenadier_r43", &"idle", 6)).is_equal(10)
	assert_int(R53Flow.clip_fps(&"wl_mule_r43", &"walk", 8)).is_equal(8)  # the mule's stride stays
	assert_int(R53Flow.clip_fps(&"wl_trooper_r43", &"lunge", 10)).is_equal(10)  # an attack is never retimed
	assert_int(R53Flow.clip_fps(&"snow_pilgrim", &"idle", 6)).is_equal(6)  # not a Wasteland sheet


func test_off_or_outside_scope_keeps_the_sheet() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	assert_int(R53Flow.clip_fps(&"wl_trooper_r43", &"idle", 8)).is_equal(8)
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	R53Scope.force = 0  # the Hall, the Eye's arena, anywhere else
	assert_int(R53Flow.clip_fps(&"wl_kite", &"idle", 6)).is_equal(6)


func test_every_retimed_clip_is_a_loop_of_4_drawings_or_more() -> void:
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(R53Flow.CLIP_FPS_PATH))
	for id: String in (table as Dictionary).keys():
		if id.begins_with("_"):
			continue
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/%s/%s.json" % [id, id]))
		var clips: Dictionary = (meta as Dictionary).get("clips", {}) as Dictionary
		for c: String in ((table as Dictionary)[id] as Dictionary).keys():
			var cd: Dictionary = clips.get(c, {}) as Dictionary
			assert_bool(bool(cd.get("loop", false))).override_failure_message("%s.%s is not a loop" % [id, c]).is_true()
			var n: Variant = cd.get("frames", 0)
			var count: int = int(n) if not (n is Array) else (n as Array).size()
			assert_int(count).override_failure_message("%s.%s has %d drawings" % [id, c, count]).is_greater_equal(4)
