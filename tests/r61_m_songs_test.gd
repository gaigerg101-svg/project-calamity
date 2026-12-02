extends GdUnitTestSuite
## Run 61 lane M (MUSIC > R61 SONGS, R61Scope.songs()): GG's five new songs in the OST director (game/audio/music_ost.gd), on its virtual
## clock (no player is played; the same decisions). Pins R60 MUSIC ON and R61 SONGS on both sides from the first commit.
## (1) OFF = Run 60 exactly: the same scripted tour through main's ost.json (the R61 block and the ten takes cut out) and through today's file
##     with the row OFF gives the same track log, zone log and voices at every second; (2) the Deep plays 17, no low-pass; (3) Snow: a near
##     enemy for 0.5 s swells 19 in over 1.0 s, it holds >= 4 s on and leaves after 3 s calm over 3 s, the explore song never restarts and the
##     danger song is never started twice; (4) the Wasteland: 21; (5) a boss zone never swells; (6) the Trials play 23; (7) a shrine rest: 11 over
##     the faded area, the area back where it was, the Run 60 -9 dB duck gives way; (8) the exam yard: 23 over the Snow; (9) each _el2 is ONE
##     string; (10) the ten takes: gain by kind, -16 LUFS, peaks, seams; (11) OFF never queues a new song, ON queues the five defaults only.

const DT: float = 0.05
const MAIN_FIXTURE: String = "user://tests/r61m_ost_run60.json"
const EL2_FIXTURE: String = "user://tests/r61m_ost_el2.json"
var ost: MusicOst = null
var _keep: Array[MusicOst] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	R61Scope.register_f2()
	MusicOst.register_f2()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	# R63S begin: Run 61's songs are proven with lane S's Run 63 rows pinned OFF (R63 SMOOTH / SONGS / SFX: tests/r63s_*), so their flip
	# never turns this proof red (Run 54 lesson 4)
	R63Scope.register_f2()
	for r63s_id: StringName in [R63Scope.ROW_SMOOTH, R63Scope.ROW_SONGS, R63Scope.ROW_SFX]:
		F2Tunables.set_value(r63s_id, false)
	# R63S end
	MusicOst.data_path = MusicOst.DATA_PATH
	ost = _make()


func after_test() -> void:
	for o: MusicOst in _keep:
		if o != null and is_instance_valid(o):
			o.free()
	_keep.clear()
	ost = null
	MusicOst.data_path = MusicOst.DATA_PATH
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	if Music.ost != null:
		Music._r60m_ost_switch()


func _make() -> MusicOst:
	var o: MusicOst = MusicOst.new()
	o.virtual = true
	add_child(o)
	o.set_process(false)
	o.shrine_override = 0
	_keep.append(o)
	return o


func _run(o: MusicOst, zone: StringName, seconds: float) -> void:
	o.place_override = zone
	for i: int in roundi(seconds / DT):
		o.step(DT)


func _count(o: MusicOst, track: String, hows: Array) -> int:
	var n: int = 0
	for e: Dictionary in o.track_log:
		if e["track"] == track and String(e["how"]) in hows:
			n += 1
	return n


func _fade(o: MusicOst, track: String) -> float:
	var f: float = -1.0
	for v: Array in (o.state()["voices"] as Array):
		if v[0] == track:
			f = maxf(f, float(v[1]))
	return f


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(MusicOst.DATA_PATH)) as Dictionary


func _write(path: String, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute("user://tests")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " "))
	f.close()


## The tour both directors play: every Run 60 zone the row touches, enemies near and far, a shrine (Run 60's duck), back and forth.
func _tour(o: MusicOst) -> Array:
	var snaps: Array = []
	var script: Array = [[&"forest", 0, 12.0], [&"forest", 1, 6.0], [&"forest", 0, 9.0], [&"deep", 0, 20.0], [&"deep", 1, 8.0], [&"deep", 0, 9.0],
		[&"forest_boss", 0, 6.0], [&"snow", 0, 15.0], [&"snow", 1, 9.0], [&"snow", 0, 10.0], [&"snow_boss", 1, 8.0], [&"wasteland", 1, 12.0],
		[&"wasteland", 0, 10.0], [&"cairnspire", 0, 6.0]]
	for row: Array in script:
		o.aware_override = int(row[1])
		o.shrine_override = 1 if row[0] == &"snow" and int(row[1]) == 0 else 0
		o.place_override = row[0] as StringName
		for i: int in roundi(float(row[2]) / DT):
			o.step(DT)
			if i % 20 == 0:
				snaps.append(o.state())
	return snaps


func test_off_is_run60_exactly() -> void:
	var d: Dictionary = _data()
	d.erase("r61")
	var tr: Dictionary = d["tracks"] as Dictionary
	for k: String in tr.keys():
		if bool((tr[k] as Dictionary).get("r61", false)) or bool((tr[k] as Dictionary).get("r63", false)):  # R63S: Run 63's six takes are not Run 60's
			tr.erase(k)
	assert_int(tr.size()).is_equal(18)
	_write(MAIN_FIXTURE, d)
	MusicOst.data_path = MAIN_FIXTURE
	var a: MusicOst = _make()
	MusicOst.data_path = MusicOst.DATA_PATH
	var b: MusicOst = ost
	b.load_data()
	var sa: Array = _tour(a)
	var sb: Array = _tour(b)
	assert_int(a.track_log.size()).is_greater(5)
	assert_str(JSON.stringify(b.track_log)).is_equal(JSON.stringify(a.track_log))
	assert_str(JSON.stringify(b.zone_log)).is_equal(JSON.stringify(a.zone_log))
	assert_str(JSON.stringify(sb)).is_equal(JSON.stringify(sa))
	assert_str(JSON.stringify(b.zone_spec(&"deep"))).is_equal(JSON.stringify(a.zone_spec(&"deep")))
	assert_bool(b.zone_spec(&"trials").is_empty()).is_true()
	assert_str(String(b.r61_state()["over"])).is_equal("")
	for e: Dictionary in b.track_log:
		assert_bool(String(e["track"]).ends_with("_el1") or String(e["track"]).ends_with("_el2")).override_failure_message(str(e)).is_false()
	# the same tour with the row ON is NOT the same (the comparison above is not empty)
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	var c: MusicOst = _make()
	_tour(c)
	assert_str(JSON.stringify(c.track_log)).is_not_equal(JSON.stringify(a.track_log))


func test_deep_plays_17_without_the_lowpass() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 0
	_run(ost, &"forest", 10.0)
	_run(ost, &"deep", 6.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_17_deep_forest_el1")
	assert_float(_fade(ost, "ost_17_deep_forest_el1")).is_equal_approx(1.0, 0.01)
	assert_float(float(ost.state()["lp_world"])).is_greater(19000.0)
	assert_float(_fade(ost, "ost_15_forest_explore")).is_equal(-1.0)  # crossfaded out (2 s) and gone
	assert_int(_count(ost, "ost_17_deep_forest_el1", ["start", "loop_start"])).is_equal(1)
	_run(ost, &"deep", 60.0)
	assert_int(_count(ost, "ost_17_deep_forest_el1", ["start", "loop_start"])).is_equal(1)


func test_snow_danger_swells_in_1s_holds_and_never_restarts() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 0
	_run(ost, &"snow", 10.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_18_snow_explore")
	ost.aware_override = 1
	_run(ost, &"snow", 0.3)
	assert_bool(bool(ost.state()["danger_on"])).override_failure_message("a passing enemy (0.3 s) swells it").is_false()
	_run(ost, &"snow", 2.3)  # armed at 0.5 s, then the explore song's next bar line (one 3/4 bar of 18 is 1.93 s)
	assert_bool(bool(ost.state()["danger_on"])).is_true()
	_run(ost, &"snow", 1.1)
	assert_float(_fade(ost, "ost_19_snow_danger_el1")).is_equal_approx(1.0, 0.02)
	assert_float(_fade(ost, "ost_18_snow_explore")).is_equal_approx(0.0, 0.02)  # still a voice: playing at 0, keeps its place
	ost.aware_override = 0
	_run(ost, &"snow", 4.5)  # on 6.0 s, calm 4.5 s: stays (calm_s 5, the lead's flap check)
	assert_bool(bool(ost.state()["danger_on"])).is_true()
	_run(ost, &"snow", 0.7)  # calm 5.2 s: leaves
	assert_bool(bool(ost.state()["danger_on"])).is_false()
	_run(ost, &"snow", 3.1)
	assert_float(_fade(ost, "ost_18_snow_explore")).is_equal_approx(1.0, 0.02)
	assert_float(_fade(ost, "ost_19_snow_danger_el1")).is_equal_approx(0.0, 0.02)  # runs on silent
	# a short brush: >= 4 s on even when the enemy is near only 1 s
	ost.aware_override = 1
	_run(ost, &"snow", 1.0)
	ost.aware_override = 0
	_run(ost, &"snow", 4.8)  # the swell landed 0.5-2.5 s into the brush: calm since then < 5 s
	assert_bool(bool(ost.state()["danger_on"])).override_failure_message("left before 5 s calm").is_true()
	_run(ost, &"snow", 3.0)
	assert_bool(bool(ost.state()["danger_on"])).is_false()
	_run(ost, &"snow", 120.0)
	assert_int(int(ost.r61_state()["swells"])).is_equal(2)
	assert_int(_count(ost, "ost_18_snow_explore", ["start", "loop_start"])).is_equal(1)
	assert_int(_count(ost, "ost_19_snow_danger_el1", ["start", "loop_start", "resume"])).is_equal(1)


func test_wasteland_danger_is_21() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 0
	_run(ost, &"wasteland", 6.0)
	ost.aware_override = 1
	_run(ost, &"wasteland", 3.0)  # arm 0.5 s + at most one bar of 20 (2.0 s) + the 0.4 s crossfade
	assert_str(String(ost.r61_state()["danger_track"])).is_equal("ost_21_wasteland_danger_el1")
	assert_float(_fade(ost, "ost_21_wasteland_danger_el1")).is_equal_approx(1.0, 0.02)
	assert_float(_fade(ost, "ost_20_wasteland_explore")).is_equal_approx(0.0, 0.02)


func test_boss_zones_never_swell() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 1
	for z: StringName in [&"snow_boss", &"wasteland_boss", &"final_boss", &"forest_boss"]:
		_run(ost, z, 6.0)
		assert_bool(bool(ost.state()["danger_on"])).override_failure_message(String(z)).is_false()
	for e: Dictionary in ost.track_log:
		assert_bool(String(e["track"]) in ["ost_19_snow_danger_el1", "ost_21_wasteland_danger_el1"]).override_failure_message(str(e)).is_false()


func test_trials_play_23() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	assert_bool(ost._r61_is_trials("res://rooms/trials/trials_room.tscn")).is_true()
	assert_bool(ost._r61_is_trials("res://rooms/snow/ridge.tscn")).is_false()
	_run(ost, &"trials", 4.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_23_trials_el1")
	assert_float(_fade(ost, "ost_23_trials_el1")).is_equal_approx(1.0, 0.01)


func test_shrine_rest_plays_11_and_the_area_returns_where_it_was() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 0
	_run(ost, &"snow", 20.0)
	ost.r61_over_override = &"shrine"
	ost.shrine_override = 1
	_run(ost, &"snow", 2.6)
	assert_float(_fade(ost, "ost_11_shrine_el1")).is_equal_approx(1.0, 0.02)
	assert_float(_fade(ost, "ost_18_snow_explore")).is_equal_approx(0.0, 0.02)
	_run(ost, &"snow", 1.0)
	assert_float(float(ost.state()["duck_db"])).is_equal_approx(0.0, 0.01)  # Run 60's -9 dB shrine duck gives way to 11
	ost.r61_over_override = &""
	ost.shrine_override = 0
	_run(ost, &"snow", 2.6)
	assert_float(_fade(ost, "ost_18_snow_explore")).is_equal_approx(1.0, 0.02)
	assert_float(_fade(ost, "ost_11_shrine_el1")).is_equal(-1.0)
	assert_int(_count(ost, "ost_18_snow_explore", ["start", "loop_start", "resume"])).is_equal(1)
	assert_bool(ost.moments.any(func(m: String) -> bool: return m.begins_with("over_shrine@"))).is_true()


func test_exam_yard_plays_23_over_the_snow() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 1
	_run(ost, &"snow", 10.0)
	ost.r61_over_override = &"exam"
	_run(ost, &"snow", 2.1)
	assert_float(_fade(ost, "ost_23_trials_el1")).is_equal_approx(1.0, 0.02)
	assert_float(_fade(ost, "ost_18_snow_explore")).is_equal_approx(0.0, 0.02)
	assert_float(_fade(ost, "ost_19_snow_danger_el1")).is_equal_approx(0.0, 0.02)
	ost.r61_over_override = &""
	_run(ost, &"snow", 3.1)
	assert_float(_fade(ost, "ost_19_snow_danger_el1")).is_equal_approx(1.0, 0.02)  # the fight goes on: the danger song is back
	assert_int(_count(ost, "ost_18_snow_explore", ["start", "loop_start", "resume"])).is_equal(1)


func test_every_el2_is_one_string() -> void:
	var d: Dictionary = _data()
	var tr: Dictionary = d["tracks"] as Dictionary
	var used: Array[String] = []
	for t0: String in ost.r61_used():
		if not t0.begins_with("ost_01_"):  # the title carried into home (13:36) is Run 60's take: no spare
			used.append(t0)
	assert_int(used.size()).is_equal(5)
	for t: String in used:
		assert_bool(t.ends_with("_el1")).is_true()
		var spare: String = t.trim_suffix("_el1") + "_el2"
		assert_bool(tr.has(spare)).override_failure_message(spare).is_true()
		assert_bool(ResourceLoader.exists(String((tr[spare] as Dictionary)["file"]))).is_true()
	var r: String = JSON.stringify(d["r61"]).replace("_el1", "_el2")
	d["r61"] = JSON.parse_string(r)
	_write(EL2_FIXTURE, d)
	MusicOst.data_path = EL2_FIXTURE
	var o: MusicOst = _make()
	MusicOst.data_path = MusicOst.DATA_PATH
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	o.aware_override = 0
	_run(o, &"snow", 5.0)
	o.aware_override = 1
	_run(o, &"snow", 3.0)
	assert_str(String(o.r61_state()["danger_track"])).is_equal("ost_19_snow_danger_el2")
	_run(o, &"deep", 4.0)
	assert_str(String(o.state()["bed"])).is_equal("ost_17_deep_forest_el2")


func test_the_ten_takes_gain_loudness_seams() -> void:
	var d: Dictionary = _data()
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/music/ost_measure.json")) as Dictionary
	var want: Dictionary = {"calm": -9.0, "area": -7.0, "danger": -5.0}
	var n: int = 0
	for k: String in (d["tracks"] as Dictionary):
		var t: Dictionary = (d["tracks"] as Dictionary)[k]
		if not bool(t.get("r61", false)):
			continue
		n += 1
		assert_float(float(t["gain_db"])).is_equal(float(want[String(t["kind"])]))
		assert_bool(ResourceLoader.exists(String(t["file"]))).override_failure_message(String(t["file"])).is_true()
		assert_float(float(t["lufs"])).is_between(-16.5, -15.5)
		assert_float(float(t["tp"])).is_less(-1.4)
		var lw: Dictionary = ((m["tracks"] as Dictionary)[k] as Dictionary)["loop_window"]
		assert_float(float(lw["seam_min_db_vs_body"])).override_failure_message(k).is_greater(-6.0)
		assert_float(float(t["loop_end"]) - float(t["loop_start"])).is_greater(60.0)
	assert_int(n).is_equal(10)
	assert_str(String(((d["tracks"] as Dictionary)["ost_11_shrine_el1"] as Dictionary)["kind"])).is_equal("calm")
	assert_str(String(((d["tracks"] as Dictionary)["ost_19_snow_danger_el1"] as Dictionary)["kind"])).is_equal("area")  # at the explore songs' level (S's split, 12:02)
	assert_str(String(((d["tracks"] as Dictionary)["ost_21_wasteland_danger_el1"] as Dictionary)["kind"])).is_equal("area")


func test_off_queues_no_new_song_on_queues_the_five() -> void:
	ost._request_streams()
	for k: String in ost._load_queue:
		assert_bool(k.ends_with("_el1") or k.ends_with("_el2")).override_failure_message(k).is_false()
	assert_int(ost._load_queue.size()).is_equal(18)
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost._r61_queue()
	assert_int(ost._load_queue.size()).is_equal(23)
	for k: String in ost._load_queue:
		assert_bool(k.ends_with("_el2")).override_failure_message(k).is_false()


func test_duck_for_a_boss_intro() -> void:
	_run(ost, &"snow", 6.0)
	ost.r61_duck(-4.0, 2.0)
	ost.step(0.06)
	assert_float(ost._r61_duck_db).is_equal_approx(-4.0, 0.05)  # 50 ms attack
	_run(ost, &"snow", 1.0)
	ost.r61_duck(-2.0, 0.5)  # a shallower, shorter call while it holds: the deeper / longer one stays
	_run(ost, &"snow", 0.8)
	assert_float(ost._r61_duck_db).is_equal_approx(-4.0, 0.05)
	_run(ost, &"snow", 0.2)
	_run(ost, &"snow", 0.5)
	assert_float(ost._r61_duck_db).is_equal(0.0)  # released over 0.4 s
	assert_float(ost._r61_duck_lin(0.05)).is_equal(1.0)


## The lead (11:45): the exam yard is cut with R61 SNOW ON: with no SnowExam (and no shrine) in the tree the overlay reads nothing, no error.
func test_no_exam_room_no_overlay() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	assert_int(get_tree().get_nodes_in_group(&"snow_exam").size()).is_equal(0)
	ost.aware_override = 0
	_run(ost, &"snow", 6.0)
	assert_str(String(ost.r61_state()["over"])).is_equal("")
	assert_float(_fade(ost, "ost_23_trials_el1")).is_equal(-1.0)
	assert_float(_fade(ost, "ost_18_snow_explore")).is_equal_approx(1.0, 0.02)


## The flap check's record: a wisp that wakes and sleeps at the edge of range (near 0.3 s on, 0.3 s off) never arms the swell.
func test_an_enemy_flickering_at_range_does_not_pump() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 0
	_run(ost, &"snow", 6.0)
	for i: int in 50:
		ost.aware_override = 1
		_run(ost, &"snow", 0.3)
		ost.aware_override = 0
		_run(ost, &"snow", 0.3)
	assert_int(int(ost.r61_state()["swells"])).is_equal(0)
	assert_int((ost.r61_state()["trace"] as Array).size()).is_greater(50)


## The explore song is heard first: no swell in a zone's first 4 s, then the near rule as usual.
func test_no_swell_in_the_first_four_seconds() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 1
	_run(ost, &"snow", 3.8)
	assert_bool(bool(ost.state()["danger_on"])).is_false()
	_run(ost, &"snow", 2.6)  # + at most one bar of 18
	assert_bool(bool(ost.state()["danger_on"])).is_true()


## The lead (12:25, S's per-area mix): the Snow's music -2 dB (its area song, danger song and overlays) with the row ON; 0 elsewhere and OFF.
func test_snow_trim_2db_only_in_the_snow_and_only_on() -> void:
	_run(ost, &"snow", 3.0)
	assert_float(ost.r61_trim_db()).is_equal(0.0)
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	_run(ost, &"snow", 1.2)
	assert_float(ost.r61_trim_db()).is_equal_approx(-2.0, 0.01)
	_run(ost, &"wasteland", 1.2)
	assert_float(ost.r61_trim_db()).is_equal_approx(0.0, 0.01)
	_run(ost, &"snow_boss", 1.2)
	assert_float(ost.r61_trim_db()).is_equal_approx(0.0, 0.01)


## The lead 13:36 (GG: "a player should not hear two tempos fight"): in the Snow (both songs have a sure bar grid) the swell waits for the
## explore song's next bar line and the danger song enters on its own bar line, over 0.4 s; the Deep (17 has no drums: no sure grid) keeps 1.0 s.
func test_swell_lands_on_both_bar_lines() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 0
	_run(ost, &"snow", 13.3)
	ost.aware_override = 1
	var bed_at: float = -1.0
	for i: int in 120:
		ost.step(DT)
		if bool(ost.state()["danger_on"]):
			bed_at = ost._voice_pos(ost._bed_v)
			break
	assert_float(bed_at).override_failure_message("never swelled").is_greater(0.0)
	assert_int(int(ost.r61_state()["grid_swells"])).is_equal(1)
	var d: Dictionary = _data()
	var g18: Array = ((d["r61"]["grid"] as Dictionary)["ost_18_snow_explore"] as Dictionary)["bars"]
	var g19: Array = ((d["r61"]["grid"] as Dictionary)["ost_19_snow_danger_el1"] as Dictionary)["bars"]
	assert_float(_nearest(g18, bed_at)).override_failure_message("18 at %.3f: not on a bar line" % bed_at).is_less(DT + 0.01)
	var sw: Dictionary = {}
	for e: Dictionary in ost.track_log:
		if e["how"] == "swell":
			sw = e
	assert_float(_nearest(g19, float(sw["from"]))).is_less(0.02)
	assert_float(float(sw["xfade"])).is_equal(0.4)
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	var o: MusicOst = _make()
	o.aware_override = 0
	_run(o, &"deep", 6.0)
	o.aware_override = 1
	_run(o, &"deep", 0.6)
	assert_bool(bool(o.state()["danger_on"])).is_true()  # no grid: at once, 1.0 s
	assert_int(int(o.r61_state()["grid_swells"])).is_equal(0)


func _nearest(bars: Array, t: float) -> float:
	var best: float = 99.0
	for b: Variant in bars:
		best = minf(best, absf(float(b) - t))
	return best


## The lead 13:36: title -> NEW GAME -> home with no gap: the title's song carries on 15 dB down through home and crossfades into the yard's.
func test_title_carries_through_home_into_the_yard() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	_run(ost, &"title", 8.0)
	_run(ost, &"title_out", 2.0)
	_run(ost, &"home", 12.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_01_title")
	assert_float(ost._bed_v.mult).is_equal_approx(db_to_linear(-15.0), 0.02)  # 8-12 dB under the home's footsteps (the lead 14:00)
	_run(ost, &"yard", 3.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_06_yard")
	for e: Dictionary in ost.track_log:
		assert_bool(e["how"] == "silence").override_failure_message(str(e)).is_false()
	assert_int(_count(ost, "ost_01_title", ["start", "loop_start", "resume"])).is_equal(1)
	# OFF: Run 60's planned quiet (the title fades over BEGIN's black)
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	var o: MusicOst = _make()
	_run(o, &"title", 8.0)
	_run(o, &"title_out", 2.0)
	_run(o, &"home", 5.0)
	assert_str(String(o.state()["bed"])).is_equal("")


## The lead 13:36: the death card's track -> CONTINUE: a crossfade with no gap (the game-over song out over 1 s while the place's song comes back).
func test_death_card_to_continue_has_no_gap() -> void:
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	ost.aware_override = 0
	_run(ost, &"snow", 8.0)
	ost.r61s_death_screen(true)
	_run(ost, &"snow", 3.0)
	var p_go: float = ost.r61_power()
	ost.r61s_death_screen(false)
	var lo: float = 9.0
	for i: int in 40:
		ost.step(DT)
		lo = minf(lo, ost.r61_power())
	var p_back: float = ost.r61_power()
	assert_float(p_go).is_greater(0.0)
	assert_float(p_back).is_greater(0.0)
	assert_float(10.0 * log(lo / minf(p_go, p_back)) / log(10.0)).override_failure_message("a %.1f dB dip" % (10.0 * log(lo / minf(p_go, p_back)) / log(10.0))).is_greater(-3.0)

