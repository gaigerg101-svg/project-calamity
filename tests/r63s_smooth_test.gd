extends GdUnitTestSuite
## Run 63 lane S (MUSIC > R63 SMOOTH, R63Audio.smooth(); GG 1 Dec night: "sometimes the music transition happens a lot very fast and harsh ...
## more seamless"): the OST director (game/audio/music_ost.gd) on its virtual clock. Pins R60 MUSIC ON, R61 SONGS ON (shipped) and R63 SMOOTH /
## R63 SONGS on both sides from the first commit.
## (1) OFF = before exactly: a harsh scripted tour through today's ost.json with the row OFF and through the file without its "r63" block gives
##     the same track log, zone log and voices; (2) ON, the same tour passes the brief: outside bosses no two switches within 20 s, no fade under
##     1.5 s but a death's and a boss start's, 0 restarts; (3) a new area's tune waits 8 s in the area and 10 s in one room, the old tune carried
##     at -6 dB meanwhile (never louder); (4) a room under 10 s never switches; (5) a boss start is never held; (6) a kill: the boss track falls
##     over 1.5 s, the Victory comes in over 1.5 s; (7) a tune left for minutes resumes where it was; (8) on screen: an enemy outside the view
##     is not "on screen".

const DT: float = 0.05
const FIXTURE: String = "user://tests/r63s_ost_before.json"
const BOSS_ZONES: Array[String] = ["forest_boss", "snow_boss", "wasteland_boss", "final_boss"]
var _keep: Array[Node] = []


class FakeBoss:
	extends Node
	signal fight_over(result: StringName)
	var started: bool = false
	var state: StringName = &"idle"


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	R61Scope.register_f2()
	R63Scope.register_f2()
	MusicOst.register_f2()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	F2Tunables.set_value(R61Scope.ROW_SONGS, true)
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, true)
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, false)
	F2Tunables.set_value(R63Scope.ROW_SONGS, false)
	MusicOst.data_path = MusicOst.DATA_PATH


func after_test() -> void:
	for n: Node in _keep:
		if n != null and is_instance_valid(n):
			n.free()
	_keep.clear()
	MusicOst.data_path = MusicOst.DATA_PATH
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, false)
	F2Tunables.set_value(R63Scope.ROW_SONGS, false)
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, false)
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	if Music.ost != null:
		Music._r60m_ost_switch()


func _make() -> MusicOst:
	var o: MusicOst = MusicOst.new()
	o.virtual = true
	add_child(o)
	o.set_process(false)
	o.shrine_override = 0
	o.r61_over_override = &""
	o.r63_room_key = 1
	_keep.append(o)
	return o


func _run(o: MusicOst, zone: StringName, seconds: float, aware: int = 0, room: int = -1) -> void:
	o.place_override = zone
	o.aware_override = aware
	if room >= 0:
		o.r63_room_key = room
	for i: int in roundi(seconds / DT):
		o.step(DT)


## The harsh tour: short rooms, quick area changes, an enemy flapping in and out of range, back to an earlier area.
func _tour(o: MusicOst) -> Array:
	var snaps: Array = []
	var script: Array = [[&"yard", 0, 30.0, 1], [&"road", 0, 6.0, 2], [&"forest", 0, 5.0, 3], [&"forest", 1, 3.0, 3], [&"forest", 0, 4.0, 3],
		[&"forest", 1, 2.0, 4], [&"forest", 0, 6.0, 4], [&"forest", 1, 12.0, 4], [&"forest", 0, 14.0, 5], [&"deep", 0, 7.0, 6], [&"deep", 1, 9.0, 6],
		[&"forest", 0, 6.0, 7], [&"climb", 0, 5.0, 8], [&"snow", 0, 4.0, 9], [&"snow", 1, 3.0, 10], [&"snow", 0, 8.0, 10], [&"snow", 1, 16.0, 11],
		[&"snow", 0, 30.0, 11], [&"wasteland", 1, 9.0, 12], [&"wasteland", 0, 25.0, 12], [&"snow", 0, 12.0, 13], [&"forest", 0, 20.0, 14]]
	for row: Array in script:
		o.aware_override = int(row[1])
		o.place_override = row[0] as StringName
		o.r63_room_key = int(row[3])
		for i: int in roundi(float(row[2]) / DT):
			o.step(DT)
			if i % 20 == 0:
				snaps.append(o.state())
	return snaps


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(MusicOst.DATA_PATH)) as Dictionary


func _write(path: String, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute("user://tests")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " "))
	f.close()


## The switches a player hears (tools/r63s/music_switches.py's rule): not a loop seam or an end, not the danger song's silent start.
func _switches(o: MusicOst) -> Array[Dictionary]:
	var dangers: Array[String] = []
	for z: Variant in (_data().get("zones", {}) as Dictionary).values():
		if String((z as Dictionary).get("danger", "")) != "":
			dangers.append(String((z as Dictionary)["danger"]))
	for z2: Variant in ((_data().get("r61", {}) as Dictionary).get("zones", {}) as Dictionary).values():
		if String((z2 as Dictionary).get("danger", "")) != "":
			dangers.append(String((z2 as Dictionary)["danger"]))
	var out: Array[Dictionary] = []
	for e: Dictionary in o.track_log:
		var how: String = String(e["how"])
		if how in ["loop", "end"]:
			continue
		if String(e["track"]) in dangers and how in ["start", "resume", "loop_start"]:
			continue
		out.append(e)
	return out


func test_off_is_before_exactly() -> void:
	var d: Dictionary = _data()
	assert_bool(d.has("r63")).is_true()
	d.erase("r63")
	_write(FIXTURE, d)
	MusicOst.data_path = FIXTURE
	var a: MusicOst = _make()
	var sa: Array = _tour(a)
	MusicOst.data_path = MusicOst.DATA_PATH
	var b: MusicOst = _make()
	var sb: Array = _tour(b)
	assert_int(b.track_log.size()).is_equal(a.track_log.size())
	for i: int in a.track_log.size():
		assert_str(JSON.stringify(b.track_log[i])).override_failure_message("track_log[%d]" % i).is_equal(JSON.stringify(a.track_log[i]))
	assert_str(JSON.stringify(b.zone_log)).is_equal(JSON.stringify(a.zone_log))
	assert_str(JSON.stringify(sb)).is_equal(JSON.stringify(sa))
	assert_int(b.r63_marks.size()).is_equal(0)
	assert_int(b.r63_held).is_equal(0)


func test_on_passes_the_brief_on_the_harsh_tour() -> void:
	# the same tour OFF has switches closer than 20 s and short fades (what GG heard); ON has none
	var off: MusicOst = _make()
	_tour(off)
	var off_close: int = _close_pairs(_switches(off))
	var off_short: int = _short_fades(_switches(off))
	assert_int(off_close + off_short).override_failure_message("the harsh tour OFF should show the problem").is_greater(0)
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, true)
	var o: MusicOst = _make()
	_tour(o)
	var sw: Array[Dictionary] = _switches(o)
	assert_int(sw.size()).is_greater(3)
	assert_int(_close_pairs(sw)).override_failure_message("ON: switches within 20 s: %s" % JSON.stringify(sw)).is_equal(0)
	assert_int(_short_fades(sw)).override_failure_message("ON: fades under 1.5 s: %s" % JSON.stringify(sw)).is_equal(0)
	assert_int(_restarts(o)).override_failure_message("ON: restarts: %s" % JSON.stringify(o.track_log)).is_equal(0)


func _close_pairs(sw: Array[Dictionary]) -> int:
	var n: int = 0
	var last: float = -1000.0
	for e: Dictionary in sw:
		if String(e["zone"]) in BOSS_ZONES:
			continue
		if float(e["t"]) - last < 20.0 - 0.001:
			n += 1
		last = float(e["t"])
	return n


func _short_fades(sw: Array[Dictionary]) -> int:
	var n: int = 0
	for e: Dictionary in sw:
		if float(e["t"]) < 0.5:
			continue  # the first tune from nothing
		if float(e["xfade"]) < 1.5 - 0.001 and not (String(e["zone"]) in BOSS_ZONES):
			n += 1
	return n


func _restarts(o: MusicOst) -> int:
	var seen: Dictionary = {}
	var n: int = 0
	for e: Dictionary in o.track_log:
		var how: String = String(e["how"])
		var tr: String = String(e["track"])
		if tr == "" or tr in ["ost_32_victory", "ost_13_game_over", "ost_12_choice"]:
			continue
		if how in ["start", "loop_start"]:
			if seen.has(tr):
				n += 1
			seen[tr] = true
		elif how in ["resume", "swell"]:
			seen[tr] = true
	return n


func test_area_tune_waits_and_the_old_tune_carries() -> void:
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, true)
	var o: MusicOst = _make()
	_run(o, &"snow", 30.0, 0, 1)
	assert_str(String(o.state()["bed"])).is_equal("ost_18_snow_explore")
	_run(o, &"wasteland", 7.5, 0, 2)
	assert_str(String(o.state()["bed"])).override_failure_message("switched before 8 s in the area").is_equal("ost_18_snow_explore")
	assert_float(o.bed_voice_fade()).is_greater(0.9)
	var mult: float = (o._bed_v as MusicOst.Voice).mult
	assert_float(mult).override_failure_message("the carried tune is not at -6 dB").is_less_equal(db_to_linear(-6.0) + 0.01)
	_run(o, &"wasteland", 2.0, 0, 2)
	assert_str(String(o.state()["bed"])).override_failure_message("switched before 10 s in the room").is_equal("ost_18_snow_explore")
	_run(o, &"wasteland", 1.0, 0, 2)
	assert_str(String(o.state()["bed"])).is_equal("ost_20_wasteland_explore")
	var last: Dictionary = o.track_log.back() as Dictionary
	assert_float(float(last["xfade"])).is_equal(4.0)


## (walk A2's finding) no danger swell over a tune that is still waiting: the Snow's danger song only after the Snow's own tune came in
func test_no_swell_while_the_area_tune_waits() -> void:
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, true)
	var o: MusicOst = _make()
	_run(o, &"wasteland", 30.0, 0, 1)
	_run(o, &"snow", 9.0, 1, 2)  # an enemy near from the first tick, the area tune still waiting (room 9 s)
	assert_int(o.r61_swells).override_failure_message("a swell over the waiting tune").is_equal(0)
	_run(o, &"snow", 1.5, 1, 2)
	assert_str(String(o.state()["bed"])).is_equal("ost_18_snow_explore")
	assert_int(o.r61_swells).override_failure_message("a swell within 20 s of the area switch").is_equal(0)
	_run(o, &"snow", 21.0, 1, 2)
	assert_int(o.r61_swells).is_equal(1)


func test_a_room_under_10s_never_switches() -> void:
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, true)
	var o: MusicOst = _make()
	_run(o, &"snow", 30.0, 0, 1)
	for r: int in range(2, 8):
		_run(o, &"wasteland", 9.0, 0, r)  # six rooms of 9 s each: 54 s in the Wasteland, never 10 s in one room
	assert_str(String(o.state()["bed"])).is_equal("ost_18_snow_explore")
	_run(o, &"wasteland", 10.5, 0, 8)
	assert_str(String(o.state()["bed"])).is_equal("ost_20_wasteland_explore")


func test_boss_start_is_never_held() -> void:
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, true)
	var o: MusicOst = _make()
	var b: FakeBoss = FakeBoss.new()
	add_child(b)
	_keep.append(b)
	b.add_to_group(&"bosses")
	_run(o, &"snow", 30.0, 0, 1)
	_run(o, &"snow_boss", 2.0, 0, 2)
	b.started = true
	b.state = &"attack"
	_run(o, &"snow_boss", 1.2, 0, 2)
	assert_str(String(o.state()["bed"])).override_failure_message("the boss track was held").is_equal("ost_25_rimefang")
	# (6) a kill: the boss track falls over 1.5 s and the Victory comes in over 1.5 s
	_run(o, &"snow_boss", 30.0, 0, 2)
	b.fight_over.emit(&"killed")
	_run(o, &"snow_boss", 4.0, 0, 2)
	var vic: Dictionary = {}
	var cut: Dictionary = {}
	for e: Dictionary in o.track_log:
		if String(e["track"]) == "ost_32_victory":
			vic = e
		if String(e["how"]) == "silence" and String(e["zone"]) == "snow_boss":
			cut = e
	assert_bool(vic.is_empty()).override_failure_message("no Victory").is_false()
	assert_float(float(vic["xfade"])).is_equal(1.5)
	assert_float(float(cut.get("xfade", 0.0))).is_equal(1.5)
	b.remove_from_group(&"bosses")


func test_a_tune_resumes_after_minutes() -> void:
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, true)
	var o: MusicOst = _make()
	_run(o, &"forest", 40.0, 0, 1)
	_run(o, &"snow", 150.0, 0, 2)
	_run(o, &"forest", 30.0, 0, 3)
	var forest_starts: Array[String] = []
	for e: Dictionary in o.track_log:
		if String(e["track"]) == "ost_15_forest_explore" and String(e["how"]) != "loop":
			forest_starts.append(String(e["how"]))
	assert_str(JSON.stringify(forest_starts)).is_equal(JSON.stringify(["start", "resume"]))


func test_on_screen_reads_the_view() -> void:
	F2Tunables.set_value(R63Scope.ROW_SMOOTH, true)
	var o: MusicOst = _make()
	var e: Node2D = Node2D.new()
	add_child(e)
	_keep.append(e)
	var size: Vector2 = e.get_viewport().get_visible_rect().size
	var xf: Transform2D = e.get_viewport().get_canvas_transform().affine_inverse()
	e.global_position = xf * (size * 0.5)
	assert_bool(o._r63_on_screen(e)).is_true()
	e.global_position = xf * (size + Vector2(200.0, 200.0))
	assert_bool(o._r63_on_screen(e)).is_false()
	e.global_position = xf * Vector2(-300.0, size.y * 0.5)
	assert_bool(o._r63_on_screen(e)).is_false()
