extends GdUnitTestSuite
## Run 60 lane M: the OST director (game/audio/music_ost.gd) on its virtual clock (no player is played; the same decisions).
## Pins MUSIC > R60 MUSIC on both sides. (1) OFF = no node, ON = one node; (2) the same track across rooms never restarts; (3) an area
## change is an equal-power crossfade (the power never dips under -1.5 dB nor rises over +0.5 dB of one voice); (4) back within 60 s
## resumes, later = the loop start; (5) 10 loops: every seam lands on loop_start, the power at the seam within 1.5 dB; (6) the Forest's
## danger swell in 0.8 s and back after 4 + 3 s; (7) home + town start in ambience, the town tune after 20 s; (8) the offline seams
## (prep.py, the decoded OGGs): no loop dips more than 6 dB; (9) every track's gain by kind and its file.

const DT: float = 0.05
var ost: MusicOst = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	MusicOst.register_f2()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	# R61M begin: Run 60's map and moments are proven with the Run 61 rows that change them pinned OFF (R61 SONGS: r61_m_songs_test; R61 NO CHOICE:
	# r61_m_nochoice_test), so a default flip of either never turns this proof red (Run 54 lesson 4)
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, false)
	# R61M end
	# R63S begin: and lane S's Run 63 rows pinned OFF (R63 SMOOTH / SONGS / SFX: tests/r63s_*)
	R63Scope.register_f2()
	for r63s_id: StringName in [R63Scope.ROW_SMOOTH, R63Scope.ROW_SONGS, R63Scope.ROW_SFX]:
		F2Tunables.set_value(r63s_id, false)
	# R63S end
	ost = MusicOst.new()
	ost.virtual = true
	add_child(ost)
	ost.set_process(false)


func after_test() -> void:
	if ost != null and is_instance_valid(ost):
		ost.free()
	ost = null
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	if Music.ost != null:
		Music._r60m_ost_switch()


func _run(zone: StringName, seconds: float) -> void:
	ost.place_override = zone
	var n: int = roundi(seconds / DT)
	for i: int in n:
		ost.step(DT)


func _starts(track: String) -> int:
	var n: int = 0
	for e: Dictionary in ost.track_log:
		if e["track"] == track and e["how"] in ["start", "resume", "loop_start"]:
			n += 1
	return n


func test_off_means_no_node_on_means_one() -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	Music._r60m_ost_switch()
	assert_object(Music.ost).is_null()
	await get_tree().process_frame  # Run 60 flip proof: with the row ON by default the boot's MusicOst exists; queue_free lands next frame
	assert_int(Music.find_children("MusicOst", "", false, false).size()).is_equal(0)
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	Music._r60m_ost_switch()
	assert_object(Music.ost).is_not_null()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	Music._r60m_ost_switch()
	assert_object(Music.ost).is_null()


func test_same_track_across_rooms_never_restarts() -> void:
	_run(&"forest", 30.0)
	_run(&"deep", 30.0)  # the Deep: the same track through a low-pass
	_run(&"forest_boss", 20.0)  # the arena's mouth before the fight: still the area track
	assert_int(_starts("ost_15_forest_explore")).is_equal(1)
	_run(&"yard", 30.0)
	_run(&"yard", 30.0)
	assert_int(_starts("ost_06_yard")).is_equal(1)


func test_area_change_is_equal_power() -> void:
	_run(&"snow", 10.0)
	ost.place_override = &"wasteland"
	var one: float = pow(ost.gain_lin(&"ost_18_snow_explore"), 2.0)
	var lo: float = 9.0
	var hi: float = -9.0
	for i: int in 60:
		ost.step(DT)
		var p: float = ost.power()
		if p > 0.0:
			lo = minf(lo, 10.0 * log(p / one) / log(10.0))
			hi = maxf(hi, 10.0 * log(p / one) / log(10.0))
	assert_float(lo).override_failure_message("dip %.2f dB" % lo).is_greater(-1.5)
	assert_float(hi).override_failure_message("rise %.2f dB" % hi).is_less(0.5)
	assert_str(String(ost.state()["bed"])).is_equal("ost_20_wasteland_explore")


func test_resume_under_60s_else_loop_start() -> void:
	_run(&"yard", 25.0)
	_run(&"waking", 30.0)
	_run(&"yard", 5.0)
	var last: Dictionary = {}
	for e: Dictionary in ost.track_log:
		if e["track"] == "ost_06_yard":
			last = e
	assert_str(String(last["how"])).is_equal("resume")
	assert_float(float(last["from"])).is_between(24.0, 29.0)
	_run(&"snow", 70.0)
	_run(&"yard", 5.0)
	for e: Dictionary in ost.track_log:
		if e["track"] == "ost_06_yard":
			last = e
	assert_str(String(last["how"])).is_equal("loop_start")
	assert_float(float(last["from"])).is_equal_approx(ost.loop_start(&"ost_06_yard"), 0.01)


func test_ten_loops_seam_at_loop_start() -> void:
	var tr: StringName = &"ost_06_yard"
	var span: float = ost.loop_end(tr) - ost.loop_start(tr)
	ost.place_override = &"yard"
	var one: float = pow(ost.gain_lin(tr), 2.0)
	var lo: float = 9.0
	var t: float = 0.0
	while t < ost.loop_end(tr) + span * 10.0:
		ost.step(DT)
		t += DT
		if t > 3.0:
			lo = minf(lo, 10.0 * log(maxf(1e-9, ost.power()) / one) / log(10.0))
	var loops: int = 0
	for e: Dictionary in ost.track_log:
		if e["how"] == "loop":
			loops += 1
			assert_float(float(e["from"])).is_equal_approx(ost.loop_start(tr), 0.01)
	assert_int(loops).is_greater_equal(10)
	assert_float(lo).override_failure_message("seam dip %.2f dB" % lo).is_greater(-1.5)


func test_forest_danger_swells_and_returns() -> void:
	ost.aware_override = 0
	_run(&"forest", 10.0)
	var st: Dictionary = ost.state()
	assert_str(String(st["bed"])).is_equal("ost_15_forest_explore")
	ost.aware_override = 1
	_run(&"forest", 1.0)
	st = ost.state()
	assert_bool(bool(st["danger_on"])).is_true()
	for v: Array in (st["voices"] as Array):
		if v[0] == "ost_16_forest_danger":
			assert_float(float(v[1])).is_equal_approx(1.0, 0.01)
		if v[0] == "ost_15_forest_explore":
			assert_float(float(v[1])).is_equal_approx(0.0, 0.01)
	ost.aware_override = 0
	_run(&"forest", 3.5)
	assert_bool(bool(ost.state()["danger_on"])).is_true()  # 4 s with none aware before it turns back
	_run(&"forest", 4.0)
	st = ost.state()
	assert_bool(bool(st["danger_on"])).is_false()
	for v: Array in (st["voices"] as Array):
		if v[0] == "ost_15_forest_explore":
			assert_float(float(v[1])).is_greater(0.9)
	assert_int(_starts("ost_15_forest_explore")).is_equal(1)


func test_forest_first_room_quiet_then_explore() -> void:
	_run(&"road", 10.0)
	_run(&"forest", 3.0)
	assert_str(String(ost.state()["bed"])).is_equal("")
	_run(&"forest", 2.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_15_forest_explore")


func test_home_starts_in_ambience_then_the_town_tune() -> void:
	_run(&"title", 5.0)
	_run(&"title_out", 2.0)
	_run(&"home", 15.0)
	assert_str(String(ost.state()["bed"])).is_equal("")
	_run(&"home", 6.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_05_town")


func test_short_stretches_carry_the_last_tune_6db_down() -> void:
	_run(&"yard", 30.0)
	_run(&"evening", 9.0)  # O's cut: the evening is ~9 s for a walker
	var st: Dictionary = ost.state()
	assert_str(String(st["bed"])).is_equal("ost_06_yard")
	_run(&"road", 31.0)  # the card + the road
	assert_str(String(ost.state()["bed"])).is_equal("ost_06_yard")
	assert_float(ost.power()).is_equal_approx(pow(ost.gain_lin(&"ost_06_yard") * 0.501, 2.0), 0.0005)
	_run(&"forest", 3.0)
	assert_str(String(ost.state()["bed"])).is_equal("")
	_run(&"forest", 2.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_15_forest_explore")
	assert_int(_starts("ost_05_town")).is_equal(0)
	assert_int(_starts("ost_09_road")).is_equal(0)


func test_a_lingering_player_gets_the_stretch_tune() -> void:
	_run(&"yard", 30.0)
	_run(&"evening", 21.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_05_town")
	_run(&"road", 41.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_09_road")


func test_offline_seams_never_dip_6db() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/music/ost_measure.json")) as Dictionary
	var n: int = 0
	for k: String in (m["tracks"] as Dictionary):
		if k.ends_with("_el1") or k.ends_with("_el2"):
			continue  # Run 61 M: GG's five new songs (two takes each) are counted in tests/r61_m_songs_test.gd
		var lw: Dictionary = ((m["tracks"] as Dictionary)[k] as Dictionary)["loop_window"]
		if bool(lw["loop"]):
			n += 1
			assert_float(float(lw["seam_min_db_vs_body"])).override_failure_message(k).is_greater(-6.0)
			assert_float(float(lw["loop_end"]) - float(lw["loop_start"])).is_greater(25.0)
	assert_int(n).is_equal(14)


func test_every_track_gain_and_file() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/music/ost.json")) as Dictionary
	var want: Dictionary = {"calm": -9.0, "area": -7.0, "danger": -5.0}
	var n60: int = 0
	for k: String in (d["tracks"] as Dictionary):
		n60 += 0 if bool(((d["tracks"] as Dictionary)[k] as Dictionary).get("r61", false)) or bool(((d["tracks"] as Dictionary)[k] as Dictionary).get("r63", false)) else 1  # R63S: + GG's six Run 63 takes ("r63": true), counted in tests/r63s_songs_test.gd
	assert_int(n60).is_equal(18)  # Run 61 M: + GG's ten new takes ("r61": true), counted in tests/r61_m_songs_test.gd
	for k: String in (d["tracks"] as Dictionary):
		var t: Dictionary = (d["tracks"] as Dictionary)[k]
		assert_float(float(t["gain_db"])).is_equal(float(want[String(t["kind"])]))
		assert_bool(ResourceLoader.exists(String(t["file"]))).override_failure_message(String(t["file"])).is_true()
		assert_float(float(t["lufs"])).is_between(-16.5, -15.5)
		assert_float(float(t["tp"])).is_less(-1.4)
	for z: String in (d["zones"] as Dictionary):
		var tr: String = String(((d["zones"] as Dictionary)[z] as Dictionary).get("track", ""))
		if tr != "":
			assert_bool((d["tracks"] as Dictionary).has(tr)).override_failure_message(z).is_true()


func test_story_lullaby_calls_give_way_only_with_the_row_on() -> void:
	var was: bool = Story.active
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	Music._r60m_ost_switch()
	Story.active = true
	assert_bool(Music.r60m_story_owned(&"intro")).is_false()  # OFF: today's calls exactly
	assert_bool(Music.r60m_story_owned(&"awaken_ignite")).is_false()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	Music._r60m_ost_switch()
	assert_bool(Music.r60m_story_owned(&"intro")).is_true()
	assert_bool(Music.r60m_story_owned(&"awaken_hush")).is_true()
	assert_bool(Music.r60m_story_owned(&"awaken_ignite")).is_true()
	assert_bool(Music.r60m_story_owned(&"a")).is_false()  # the finale's sections are never skipped
	Story.active = false
	assert_bool(Music.r60m_story_owned(&"intro")).is_false()  # OPENING / the finale (no story): the conductor exactly
	Story.active = was
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	Music._r60m_ost_switch()
