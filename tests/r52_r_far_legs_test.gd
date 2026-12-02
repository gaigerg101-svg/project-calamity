extends GdUnitTestSuite
## Run 52 lane R (F2 SNOW BOSS > R52 RIMEFANG, item 1): the gallop on the REAL far legs. With the row ON the gallop (and its red twin) is read from
## assets/bosses/rimefang_r52/ (tools/r52r/gallop52.py: the same 24 drawings on ones, the same events and sockets as Run 51's, only the far legs' pixels are
## their own drawing); OFF it is Run 51's clip exactly.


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


func test_gallop_reads_the_far_leg_sheet_when_on() -> void:
	for id: StringName in [&"gallop", &"gallop_red"]:
		var on: Dictionary = _clip(id, true)
		assert_bool(on.is_empty()).is_false()
		assert_bool(bool(on.get("r52", false))).override_failure_message("%s: not read from rimefang_r52" % id).is_true()
		var off: Dictionary = _clip(id, false)
		assert_bool(bool(off.get("r52", false))).is_false()
		assert_bool(bool(off.get("r51", false))).override_failure_message("%s: OFF must be Run 51's clip" % id).is_true()
		assert_object(on["texture"]).is_not_same(off["texture"])


func test_the_contract_is_run_51s() -> void:
	for id: StringName in [&"gallop", &"gallop_red"]:
		var on: Dictionary = _clip(id, true)
		var off: Dictionary = _clip(id, false)
		assert_int(int(on["frames"])).is_equal(int(off["frames"]))
		assert_array(Array(on["holds"])).is_equal(Array(off["holds"]))
		assert_dict(on["events"] as Dictionary).is_equal(off["events"] as Dictionary)
		assert_int(int(on["ground_y"])).is_equal(int(off["ground_y"]))
		assert_int(int(on["anchor_x"])).is_equal(int(off["anchor_x"]))
		var so: Array = on["sockets"] as Array
		var sf: Array = off["sockets"] as Array
		assert_int(so.size()).is_equal(sf.size())
		for i: int in so.size():  # the head, back and tail do not move: only the far legs are redrawn (a 1-2 px feet-line shift of a whole drawing is allowed)
			for k: StringName in RimefangClips.SOCKETS:
				var d: Vector2 = ((so[i] as Dictionary)[k] as Vector2) - ((sf[i] as Dictionary)[k] as Vector2)
				assert_float(absf(d.x) + absf(d.y)).override_failure_message("%s drawing %d socket %s moved %s" % [id, i, k, str(d)]).is_less_equal(3.0)


func test_far_legs_are_not_a_copy_of_the_near_legs() -> void:
	# Run 50's far legs were the near legs' own pixels shifted 7 px and darkened; the new far legs are their own drawing, so the sheet differs from Run 51's
	var on: Dictionary = _clip(&"gallop", true)
	var off: Dictionary = _clip(&"gallop", false)
	var a: Image = (on["texture"] as Texture2D).get_image()
	var b: Image = (off["texture"] as Texture2D).get_image()
	assert_int(a.get_width()).is_equal(b.get_width())
	var changed: int = 0
	for y: int in range(0, a.get_height(), 2):
		for x: int in range(0, a.get_width(), 2):
			var pa: Color = a.get_pixel(x, y)
			var pb: Color = b.get_pixel(x, y)
			if pa != pb:
				changed += 1
	assert_int(changed).override_failure_message("the R52 gallop is pixel-identical to Run 51's: the far legs were not redrawn").is_greater(400)
