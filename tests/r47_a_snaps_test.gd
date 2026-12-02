extends GdUnitTestSuite
## Run 47 lane A: F2 SNOW BOSS > R47 SWING IN-BETWEENS (ON by default since 17:25; every test sets the row it needs): the leopard's rake reads assets/bosses/rimefang_r47/ (three drawn in-betweens between the cocked paw
## and the lunged paw, 1 tick each, instead of a one-tick snap) through RimefangClips; every clip without a twin stays Run 46's; OFF is Run 46's clips exactly.

const ROW: StringName = &"r47a_leopard_swing"


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.set_value(&"r49_rig_anim", false)  # R49: this suite pins Run 47's clips; the rig twins (rimefang_r49) have their own suite (r49_r_*)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, false)  # R50: Run 50's twins (rimefang_r50) have their own suite (r50_r_frames_test); this one pins the clips before them
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)  # R51: lane R's rimefang_r51 clips (twins, bridges, one-row re-bakes) have their own suites (r51_r_*); this one pins the clips before them
	RimefangClips.clear_cache()
	RimefangClips.register_r47()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _path(c: Dictionary) -> String:
	return (c["texture"] as Texture2D).resource_path


func _sum(h: PackedInt32Array, a: int, b: int) -> int:
	var t: int = 0
	for i: int in range(a, b + 1):
		t += h[i]
	return t


func test_row_off_reads_run_46s_clips_exactly() -> void:
	F2Tunables.set_value(ROW, false)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"rake1")
	assert_str(_path(c)).contains("rimefang_r46/rake1.png")
	assert_int(int(c["frames"])).is_equal(22)
	assert_int(int((c["events"] as Dictionary)[&"strike_on"])).is_equal(8)


func test_row_on_swaps_the_rake_and_its_tell_variants_only() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	for id: String in ["rake1", "rake1_red", "rake1_gold"]:
		var c: Dictionary = RimefangClips.clip(StringName(id))
		assert_str(_path(c)).override_failure_message(id).contains("rimefang_r47/" + id + ".png")
		assert_int(int(c["frames"])).override_failure_message(id + " frames").is_equal(25)
		assert_int(int((c["events"] as Dictionary)[&"strike_on"])).is_equal(11)
	assert_str(_path(RimefangClips.clip(&"pounce"))).contains("rimefang_r46/pounce.png")  # no twin in r47: Run 46's
	assert_str(_path(RimefangClips.clip(&"roar"))).contains("rimefang_r46/roar.png")


func test_the_swing_is_three_one_tick_drawings_and_the_tell_keeps_its_ticks() -> void:
	F2Tunables.set_value(ROW, false)
	RimefangClips.clear_cache()
	var old: Dictionary = RimefangClips.clip(&"rake1")
	var oh: PackedInt32Array = old["holds"] as PackedInt32Array
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"rake1")
	var h: PackedInt32Array = c["holds"] as PackedInt32Array
	for i: int in range(8, 11):
		assert_int(h[i]).override_failure_message("in-between %d holds %d ticks" % [i, h[i]]).is_equal(1)
	# Run 46's tell (cocked frames 0-7) is 30 ticks, and so is the new one (frames 0-10): the swing is cut from the tell, never added to it
	assert_int(_sum(h, 0, 10)).is_equal(_sum(oh, 0, 7))
	assert_int(int((c["total"] as int))).is_equal(int((old["total"] as int)))
	# the recock range (the cocked paw's hold) is the same frames
	assert_array(c["recock"] as Array).is_equal(old["recock"] as Array)


func test_the_in_between_drawings_are_drawn_bodies_with_sockets() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"rake1")
	var img: Image = (c["texture"] as Texture2D).get_image()
	for f: int in range(8, 11):
		var r: Rect2 = RimefangClips.region(c, f)
		var opaque: int = 0
		for y: int in range(int(r.position.y), int(r.end.y), 2):
			for x: int in range(int(r.position.x), int(r.end.x), 2):
				if img.get_pixel(x, y).a > 0.5:
					opaque += 1
		assert_int(opaque).override_failure_message("in-between %d has %d sampled opaque pixels" % [f, opaque]).is_greater(1500)
		var s: Vector2 = RimefangClips.socket(c, f, &"back_anchor", false)
		assert_bool(s.length() < 400.0).is_true()


func test_the_slam_strike_loses_its_painted_floor_splash_and_nothing_else_changes() -> void:
	F2Tunables.set_value(ROW, false)
	RimefangClips.clear_cache()
	var old: Dictionary = RimefangClips.clip(&"slam")
	var oi: Image = (old["texture"] as Texture2D).get_image()
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"slam")
	assert_str(_path(c)).contains("rimefang_r47/slam.png")
	assert_int(int(c["frames"])).is_equal(int(old["frames"]))
	assert_array(Array(c["holds"] as PackedInt32Array)).is_equal(Array(old["holds"] as PackedInt32Array))
	var ni: Image = (c["texture"] as Texture2D).get_image()
	var splash: Color = Color8(208, 200, 255)
	var strike: int = int((c["events"] as Dictionary)[&"strike_on"]) + 1  # the drawing under the paws
	var r: Rect2 = RimefangClips.region(c, strike)
	var n_old: int = 0
	var n_new: int = 0
	var changed_elsewhere: int = 0
	for y: int in range(int(r.position.y), int(r.end.y)):
		for x: int in range(int(r.position.x), int(r.end.x)):
			if oi.get_pixel(x, y) == splash and y >= int(r.position.y) + 200:
				n_old += 1
			if ni.get_pixel(x, y) == splash and y >= int(r.position.y) + 200:
				n_new += 1
	assert_int(n_old).override_failure_message("Run 46's strike drawing has its splash").is_greater(150)
	assert_bool(n_new * 3 < n_old).override_failure_message("the splash is gone: %d of %d light pixels left (the paws' own highlights stay)" % [n_new, n_old]).is_true()
	# every other drawing is Run 46's, pixel for pixel
	for f: int in int(c["frames"]):
		if f == strike:
			continue
		var rr: Rect2 = RimefangClips.region(c, f)
		for y: int in range(int(rr.position.y), int(rr.end.y), 3):
			for x: int in range(int(rr.position.x), int(rr.end.x), 3):
				if oi.get_pixel(x, y) != ni.get_pixel(x, y):
					changed_elsewhere += 1
	assert_int(changed_elsewhere).is_equal(0)


func test_the_row_is_on_by_default() -> void:
	assert_bool(F2Tunables.get_b(ROW, false)).is_true()
	RimefangClips.clear_cache()
	assert_str(_path(RimefangClips.clip(&"rake1"))).contains("rimefang_r47/rake1.png")
