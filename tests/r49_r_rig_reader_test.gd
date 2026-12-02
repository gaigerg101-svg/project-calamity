extends GdUnitTestSuite
## Run 49 lane R: F2 SNOW BOSS > R49 RIG ANIMATION (r49_rig_anim; F registers it, default OFF until the lead flips it). ON: a clip id with a rig twin in
## assets/bosses/rimefang_r49/ (tools/r49r/: the one approved drawing cut into parts and moved offline) is read from there; every clip without a twin keeps its
## Run 47 / 46 drawings; OFF is today's resolution exactly.

const ROW: StringName = &"r49_rig_anim"


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.register_r49()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, false)  # R50: Run 50's twins (rimefang_r50) have their own suite (r50_r_frames_test); this one pins the clips before them
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)  # R51: lane R's rimefang_r51 clips (twins, bridges, one-row re-bakes) have their own suites (r51_r_*); this one pins the clips before them
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _path(c: Dictionary) -> String:
	return (c["texture"] as Texture2D).resource_path


func test_row_off_reads_the_run_47_rake_exactly() -> void:
	F2Tunables.set_value(ROW, false)
	F2Tunables.set_value(&"r47a_leopard_swing", true)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"rake1")
	assert_str(_path(c)).contains("rimefang_r47/rake1.png")
	assert_int(int(c["frames"])).is_equal(25)


func test_row_on_reads_the_rig_rake_and_its_tell_variants() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	for id: String in ["rake1", "rake1_red", "rake1_gold"]:
		var c: Dictionary = RimefangClips.clip(StringName(id))
		assert_str(_path(c)).override_failure_message(id).contains("rimefang_r49/" + id + ".png")
		var ev: Dictionary = c["events"] as Dictionary
		assert_int(int(ev[&"strike_on"])).override_failure_message(id + " strike_on is the first strike drawing").is_equal(int(ev[&"tell_end"]))
		assert_bool(int(ev[&"strike_off"]) > int(ev[&"strike_on"]) and int(ev[&"recover_end"]) >= int(ev[&"strike_off"])).override_failure_message(id + " events in order").is_true()


func test_every_run_46_clip_has_a_rig_twin_when_on_and_reads_the_old_drawings_when_off() -> void:
	var ids: Array[String] = ["rake1", "rake1_red", "rake1_gold", "pounce", "pounce_red", "idle", "roar", "roar_red", "walk", "slam", "slam_red", "stagger", "death", "plea_in", "plea", "ridden",
			"throw", "throw_red", "climb", "climb_red", "cling", "cling_red", "roll", "roll_red", "roll_gold"]
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	for id: String in ids:
		assert_str(_path(RimefangClips.clip(StringName(id)))).override_failure_message("ON: " + id).contains("rimefang_r49/" + id + ".png")
	F2Tunables.set_value(ROW, false)
	RimefangClips.clear_cache()
	for id: String in ids:
		assert_str(_path(RimefangClips.clip(StringName(id)))).override_failure_message("OFF: " + id).not_contains("rimefang_r49")


func test_no_rig_drawing_sinks_below_the_feet_line() -> void:
	# a grounded drawing whose lowest pixel is BELOW ground_y sinks into the floor (tools/r49r/feet_check.py; the clip builder lifts such a drawing by the excess)
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	for id: String in ["rake1", "pounce", "idle", "roar", "walk", "slam", "stagger", "death", "plea_in", "plea", "ridden", "throw", "roll", "roll_land"]:
		var c: Dictionary = RimefangClips.clip(StringName(id))
		var img: Image = (c["texture"] as Texture2D).get_image()
		var cell: Vector2i = c["cell"]
		var g: int = int(c["ground_y"])
		for f: int in int(c["frames"]):
			var below: Image = img.get_region(Rect2i(f * cell.x, g + 1, cell.x, cell.y - g - 1))
			assert_bool(below.is_invisible()).override_failure_message("%s drawing %d has pixels below the feet line (ground_y %d)" % [id, f, g]).is_true()


func test_the_rig_rake_holds_follow_the_craft_rules() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"rake1")
	var h: PackedInt32Array = c["holds"] as PackedInt32Array
	var ev: Dictionary = c["events"] as Dictionary
	var on: int = int(ev[&"strike_on"])
	var off: int = int(ev[&"strike_off"])
	var hit: int = 0
	for i: int in range(on, off):
		hit = maxi(hit, h[i])
	var rec: int = 0
	for i: int in range(off, h.size()):
		rec += h[i]
	# the move table's tell (30 first meeting, 16 learned) is the brain's; the clip's own proportions: recovery is longer than the strike, and at the LEARNED tempo it is the longest phase
	var tempo: Dictionary = c["tempo"] as Dictionary
	var learned: Array = tempo.get("learned", [16, 10, 26]) as Array
	assert_int(int(learned[2])).override_failure_message("recovery %d is the longest phase at the learned tempo %s" % [int(learned[2]), str(learned)]).is_greater_equal(maxi(int(learned[0]), int(learned[1])))
	assert_bool(rec > 10).override_failure_message("recovery %d ticks" % rec).is_true()
	for i: int in range(on, off):
		assert_bool(h[i] <= hit).is_true()  # the hit drawing is held longest of the strike
	for i: int in range(0, h.size() - 2):
		assert_bool(h[i] == h[i + 1] and h[i + 1] == h[i + 2]).override_failure_message("three neighbouring drawings share hold %d at %d" % [h[i], i]).is_false()


func test_row_on_swaps_the_pounce_and_idle_and_off_keeps_run_46s() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	for id: String in ["pounce", "pounce_red", "idle"]:
		assert_str(_path(RimefangClips.clip(StringName(id)))).override_failure_message(id).contains("rimefang_r49/" + id + ".png")
	var p: Dictionary = RimefangClips.clip(&"pounce")
	assert_int(int(p["frames"])).is_equal(28)
	assert_int(int((p["events"] as Dictionary)[&"strike_on"])).is_equal(12)
	F2Tunables.set_value(ROW, false)
	RimefangClips.clear_cache()
	assert_str(_path(RimefangClips.clip(&"pounce"))).contains("rimefang_r46/pounce.png")
	assert_str(_path(RimefangClips.clip(&"idle"))).contains("rimefang_r46/idle.png")


func test_the_rig_ball_spins_in_place_on_the_ground_line() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	for id: String in ["roll", "roll_red", "roll_gold", "roll_land"]:
		assert_str(_path(RimefangClips.clip(StringName(id)))).override_failure_message(id).contains("rimefang_r49/" + id + ".png")
	var c: Dictionary = RimefangClips.clip(&"roll")
	var hr: Array = c["hold"] as Array
	assert_int(int(c["frames"])).is_equal(8 + (int(hr[1]) - int(hr[0]) + 1) + 8)  # the curl-in (8), the spin loop, the curl-in backwards (8)
	assert_int(int(hr[0])).is_equal(int((c["events"] as Dictionary)[&"strike_on"]))
	assert_int(int(hr[1]) + 1).is_equal(int((c["events"] as Dictionary)[&"strike_off"]))
	# the spin loop: every drawing's lowest opaque pixel is ON the ground line (feet origin), and the loop is one closed turn of identical-size drawings
	var img: Image = (c["texture"] as Texture2D).get_image()
	var gy: int = int(c["ground_y"])
	for f: int in range(int(hr[0]), int(hr[1]) + 1):
		var low: int = -1
		for y: int in range(img.get_height() - 1, -1, -1):
			var hit: bool = false
			for x: int in range(f * 256, f * 256 + 256):
				if img.get_pixel(x, y).a > 0.5:
					hit = true
					break
			if hit:
				low = y
				break
		assert_int(low).override_failure_message("spin drawing %d lowest pixel row %d, ground %d" % [f, low, gy]).is_equal(gy)
	# the gold twin keeps the crimson twin's silhouette (same frame count, same holds)
	var g: Dictionary = RimefangClips.clip(&"roll_gold")
	var r: Dictionary = RimefangClips.clip(&"roll_red")
	assert_int(int(g["frames"])).is_equal(int(r["frames"]))
	assert_array(Array(g["holds"] as PackedInt32Array)).is_equal(Array(r["holds"] as PackedInt32Array))


func test_roar_and_walk_are_rig_clips_with_the_old_contract() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	var r: Dictionary = RimefangClips.clip(&"roar")
	assert_str(_path(r)).contains("rimefang_r49/roar.png")
	assert_int(int(r["frames"])).is_equal(37)
	assert_int(int(r["ground_y"])).is_equal(234)  # the tall canvas keeps Run 46's feet line
	assert_array(r["hold"] as Array).is_equal([10, 27])
	assert_int(int((r["events"] as Dictionary)[&"strike_on"])).is_equal(10)
	var w: Dictionary = RimefangClips.clip(&"walk")
	assert_str(_path(w)).contains("rimefang_r49/walk.png")
	assert_int(int(w["total"])).override_failure_message("the rig walk is a 64-tick cycle (no foot slide at 1.4 px/tick)").is_equal(64)
	F2Tunables.set_value(ROW, false)
	RimefangClips.clear_cache()
	assert_str(_path(RimefangClips.clip(&"roar"))).contains("rimefang_r46/roar.png")
	assert_int(int(RimefangClips.clip(&"walk")["total"])).is_equal(104)


func test_slam_stagger_death_and_plea_are_rig_clips_with_the_old_tables() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	var want: Dictionary = {"slam": [40, 6, 30], "stagger": [20, 72, 16], "death": [12, 18, 33], "plea_in": [24, 20, 24]}
	for id: String in want:
		var c: Dictionary = RimefangClips.clip(StringName(id))
		assert_str(_path(c)).override_failure_message(id).contains("rimefang_r49/" + id + ".png")
		var h: PackedInt32Array = c["holds"] as PackedInt32Array
		var ev: Dictionary = c["events"] as Dictionary
		var t: Array = [0, 0, 0]
		for i: int in h.size():
			t[0 if i < int(ev[&"tell_end"]) else (1 if i < int(ev[&"strike_off"]) else 2)] += h[i]
		assert_array(t).override_failure_message(id + " tell/strike/recover ticks " + str(t)).is_equal(want[id])  # the move table's ticks, so the brain's time-warp lands on the same drawings
	assert_array(RimefangClips.clip(&"stagger")["hold"] as Array).is_equal([5, 20])
	assert_int(int(RimefangClips.clip(&"plea")["total"])).is_equal(72)
	assert_int(int(RimefangClips.clip(&"slam")["ground_y"])).is_equal(234)
	F2Tunables.set_value(ROW, false)
	RimefangClips.clear_cache()
	assert_str(_path(RimefangClips.clip(&"slam"))).override_failure_message("OFF reads Run 47 / 46 slam, never the rig").not_contains("rimefang_r49")


func test_ridden_is_a_100_tick_loop_with_the_back_socket_on_the_body() -> void:
	F2Tunables.set_value(ROW, true)
	RimefangClips.clear_cache()
	var c: Dictionary = RimefangClips.clip(&"ridden")
	assert_str(_path(c)).contains("rimefang_r49/ridden.png")
	assert_int(int(c["total"])).is_equal(100)
	assert_int(int(c["frames"])).is_equal(23)
	# the rider's anchor (back_anchor) sits on a drawn pixel of every drawing
	var img: Image = (c["texture"] as Texture2D).get_image()
	for f: int in int(c["frames"]):
		var p: Vector2 = ((c["sockets"] as Array)[f] as Dictionary)[&"back_anchor"] as Vector2
		assert_float(img.get_pixel(f * 256 + int(p.x), int(p.y)).a).override_failure_message("ridden back_anchor off the body at drawing %d" % f).is_greater(0.5)
