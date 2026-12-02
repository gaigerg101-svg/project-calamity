extends GdUnitTestSuite
## Run 52 lane R (polish, F2 SNOW BOSS > R52 RIMEFANG): the claws' clearer coil (tools/r52r/rake52.py). With the row ON rake1 (+ its red and gold twins) is read from rimefang_r52: the
## lean reaches its peak over 24 ticks and the peak is held 6 as ONE drawing (key "coil"): the tell is still 30 ticks of the clip, and the strike (9 drawings, 10 ticks) and the recovery
## (25 drawings, 26 ticks) are Run 50's to the tick. OFF: Run 50's clip.


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	F2Tunables.set_value(&"r49_rig_anim", true)
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _clip(id: StringName, on: bool) -> Dictionary:
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, on)
	RimefangClips.clear_cache()
	return RimefangClips.clip(id)


func _sum(h: PackedInt32Array, a: int, b: int) -> int:
	var s: int = 0
	for i: int in range(a, b):
		s += h[i]
	return s


func test_the_tell_holds_its_peak_and_nothing_else_changes() -> void:
	for id: StringName in [&"rake1", &"rake1_red", &"rake1_gold"]:
		var on: Dictionary = _clip(id, true)
		var off: Dictionary = _clip(id, false)
		assert_bool(bool(on.get("r52", false))).override_failure_message("%s: not read from rimefang_r52" % id).is_true()
		assert_bool(bool(off.get("r52", false))).is_false()
		var ev_on: Dictionary = on["events"] as Dictionary
		var ev_off: Dictionary = off["events"] as Dictionary
		var h_on: PackedInt32Array = on["holds"] as PackedInt32Array
		var h_off: PackedInt32Array = off["holds"] as PackedInt32Array
		var t_on: int = int(ev_on["tell_end"])
		var t_off: int = int(ev_off["tell_end"])
		assert_int(_sum(h_on, 0, t_on)).override_failure_message("%s: the tell is still 30 ticks" % id).is_equal(_sum(h_off, 0, t_off))
		assert_int(_sum(h_on, t_on, int(ev_on["strike_off"]))).is_equal(_sum(h_off, t_off, int(ev_off["strike_off"])))
		assert_int(_sum(h_on, int(ev_on["strike_off"]), h_on.size())).is_equal(_sum(h_off, int(ev_off["strike_off"]), h_off.size()))
		assert_array(Array(on["tempo"]["first"] as Array)).is_equal(Array(off["tempo"]["first"] as Array))
		assert_array(Array(on["tempo"]["learned"] as Array)).is_equal(Array(off["tempo"]["learned"] as Array))
		var coil: Array = (on["keys"] as Dictionary).get("coil", []) as Array
		assert_int(coil.size()).is_equal(1)
		assert_int(h_on[int(coil[0])]).override_failure_message("%s: the peak is held 6" % id).is_equal(6)
		assert_int(int(coil[0])).is_equal(t_on - 1)  # the last tell drawing
		for i: int in range(t_on - 1):
			assert_int(h_on[i]).override_failure_message("%s: the lean is on ones (drawing %d)" % [id, i]).is_equal(1)
		assert_bool(on["texture"] == off["texture"]).is_false()


func test_off_is_run_50s_rake() -> void:
	var off: Dictionary = _clip(&"rake1", false)
	assert_int(int(off["frames"])).is_equal(64)
