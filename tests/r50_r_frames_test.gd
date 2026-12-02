extends GdUnitTestSuite
## Run 50 lane R: F2 SNOW BOSS > R50 FRAMES (r50_frames; the lead registers it, OFF until his per-tick look). ON: a clip id with a twin in
## assets/bosses/rimefang_r50/ (tools/r50r/: the gallop on the leap drawing's jointed rig, its entry and its skid, ...) is read from there;
## lane N's n_* clips keep their own line; OFF is Run 49's resolution exactly (no rimefang_r50 file is ever read).

const DIR_R50: String = "res://assets/bosses/rimefang_r50/"


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, false)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)  # R51: lane R's rimefang_r51 clips (twins, bridges, one-row re-bakes) have their own suites (r51_r_*); this one pins the clips before them
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _path(c: Dictionary) -> String:
	return (c["texture"] as Texture2D).resource_path


func test_row_off_reads_no_run_50_clip() -> void:
	F2Tunables.set_value(F2Tunables.R50_FRAMES, false)
	RimefangClips.clear_cache()
	for id: String in ["gallop", "gallop_in", "skid", "coil", "flight"]:
		assert_bool(RimefangClips.clip(StringName(id)).is_empty()).override_failure_message(id + " must not exist with the row OFF").is_true()
	for id2: String in ["walk", "pounce", "rake1", "idle"]:
		var c: Dictionary = RimefangClips.clip(StringName(id2))
		if not c.is_empty():
			assert_str(_path(c)).override_failure_message(id2).not_contains("rimefang_r50")


func test_row_on_reads_the_gallop_set() -> void:
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	RimefangClips.clear_cache()
	for id: String in ["gallop", "gallop_in", "skid", "coil", "coil_red", "flight", "flight_red", "pounce", "pounce_red", "rake1", "rake1_red", "rake1_gold"]:
		var c: Dictionary = RimefangClips.clip(StringName(id))
		assert_bool(c.is_empty()).override_failure_message(id + " missing with the row ON").is_false()
		if c.is_empty():
			continue
		assert_str(_path(c)).contains("rimefang_r50/" + id + ".png")


func test_gallop_contract_for_the_distance_gait() -> void:
	# lane T drives the gallop by distance: phase = (distance mod stride_px) / stride_px; every drawing with a planted paw is on ONES
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR_R50 + "gallop.json"))
	assert_bool(raw is Dictionary).is_true()
	var d: Dictionary = raw as Dictionary
	assert_float(float(d.get("stride_px", 0.0))).is_greater(100.0)
	assert_str(String(d.get("kind", ""))).is_equal("loop")
	var total: int = 0
	for h: Variant in d["holds"] as Array:
		total += int(h)
		assert_int(int(h)).is_less_equal(2)
	assert_int(total).is_between(20, 28)
	assert_float(float(d["stride_px"]) / float(total)).is_equal_approx(6.5, 0.01)
	assert_int((d["holds"] as Array).size()).is_greater_equal(18)


func test_gait_drawings_stand_on_the_feet_line() -> void:
	for id: String in ["gallop", "gallop_in", "skid"]:
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR_R50 + id + ".json"))
		var d: Dictionary = raw as Dictionary
		var img: Image = (load(DIR_R50 + id + ".png") as Texture2D).get_image()
		var cw: int = int((d["cell"] as Array)[0])
		var g: int = int(d["ground_y"])
		for f: int in int(d["frames"]):
			var low: int = -1
			for y: int in range(img.get_height() - 1, -1, -1):
				for x: int in range(f * cw, (f + 1) * cw):
					if img.get_pixel(x, y).a > 0.5:
						low = y
						break
				if low >= 0:
					break
			assert_int(low).override_failure_message("%s drawing %d lowest row %d vs ground %d" % [id, f, low, g]).is_less_equal(g + 1)
			assert_int(low).override_failure_message("%s drawing %d floats (lowest row %d)" % [id, f, low]).is_greater_equal(g - 12)


func _json(id: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR_R50 + id + ".json"))
	return raw as Dictionary if raw is Dictionary else {}


func test_the_pounce_tell_ends_in_the_coil_and_the_flight_loops() -> void:
	# lane T holds the coil (keys.coil inside the hold range, all inside the tell) and loops the flight's middle (hold range inside the strike)
	var p: Dictionary = _json("pounce")
	var ev: Dictionary = p["events"] as Dictionary
	var coil: Array = (p["keys"] as Dictionary)["coil"] as Array
	var hold: Array = p["hold"] as Array
	assert_int(coil.size()).is_greater_equal(6)
	assert_int(int(hold[0])).is_equal(int(coil[0]))
	assert_int(int(hold[1])).is_equal(int(coil[coil.size() - 1]))
	assert_int(int(coil[coil.size() - 1])).is_equal(int(ev["tell_end"]) - 1)
	var f: Dictionary = _json("flight")
	var fh: Array = f["hold"] as Array
	assert_int(int(fh[1]) - int(fh[0]) + 1).is_between(6, 8)
	assert_int(int(fh[0])).is_equal(int((f["events"] as Dictionary)["tell_end"]))
	var c: Dictionary = _json("coil")
	assert_str(String(c["kind"])).is_equal("loop")
	assert_int(((c["keys"] as Dictionary)["coil"] as Array).size()).is_equal(int(c["frames"]))


func test_the_rake_keeps_its_contract() -> void:
	# the brain reads rake1's segments by events, recock is carried over (Run 49 [4, 7] = the same ticks)
	var r: Dictionary = _json("rake1")
	var ev: Dictionary = r["events"] as Dictionary
	assert_int(int(ev["strike_on"])).is_equal(int(ev["tell_end"]))
	assert_int(int(ev["recover_end"])).is_equal(int(r["frames"]) - 1)
	assert_int((r["recock"] as Array).size()).is_equal(2)
	for h: Variant in r["holds"] as Array:
		assert_int(int(h)).is_less_equal(2)


func test_a_run_50_clip_never_skips_a_drawing_on_a_float_boundary() -> void:
	# k * total lands on x.999 when a segment's holds sum to the table's ticks (18 / 26 * 26 = 17.999...): R46Look._a_frame then shows one drawing twice
	# and skips the next. A clip read from rimefang_r50 carries "r50" and gets the guard; Run 49's clips keep their exact behaviour.
	var look: R46Look = R46Look.new()
	var holds: Array = []
	for i: int in 26:
		holds.append(1)
	var a: Dictionary = {"frames": 26, "holds": holds, "events": {"tell_end": 0, "strike_on": 0, "strike_off": 0, "recover_end": 25}, "r50": true}
	var seen: Array = []
	for t: int in 26:
		seen.append(look._a_frame(a, &"recover", float(t) / 26.0))
	for t2: int in 26:
		assert_int(int(seen[t2])).override_failure_message("tick %d shows drawing %d" % [t2, int(seen[t2])]).is_equal(t2)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	RimefangClips.clear_cache()
	assert_bool(bool(RimefangClips.clip(&"rake1").get("r50", false))).is_true()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, false)
	RimefangClips.clear_cache()
	assert_bool(bool(RimefangClips.clip(&"rake1").get("r50", false))).is_false()
