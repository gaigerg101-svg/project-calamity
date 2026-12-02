extends GdUnitTestSuite
## Run 63 lane S (MUSIC > R63 SONGS, R63Audio.songs(); GG 1 Dec night: "need more tracks for like the aurora borealis area in snow and in other
## areas that don't have a track"): the OST director on its virtual clock. Pins R60 MUSIC, R61 SONGS (shipped ON) and R63 SMOOTH / SONGS.
## (1) OFF: home and evening play the town tune, the climb is ambience, the ridge is the Snow; (2) ON: home -> ost_03_home_el1 and evening ->
## ost_08_evening_el1 with their min_stay / carry kept, the ridge is snow_aurora -> ost_34_aurora_el1 with the Snow's danger song beside it, the
## climb -> ost_35_climb_el1; (3) the climb's song comes in under the Victory's last 3 s and the Victory is never cut; (4) each song is ONE
## string (its _el2 spare is prepped beside it), every new take at -16 LUFS +/- 0.3 and under -1.4 dBTP, marked "r63" (loaded only with the row).

const DT: float = 0.05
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


func _run(o: MusicOst, zone: StringName, seconds: float, aware: int = 0) -> void:
	o.place_override = zone
	o.aware_override = aware
	for i: int in roundi(seconds / DT):
		o.step(DT)


func test_off_keeps_the_old_map() -> void:
	var o: MusicOst = _make()
	assert_str(String(o.zone_spec(&"home").get("track", ""))).is_equal("ost_05_town")
	assert_str(String(o.zone_spec(&"evening").get("track", ""))).is_equal("ost_05_town")
	assert_str(String(o.zone_spec(&"climb").get("track", ""))).is_equal("")
	assert_bool(o.zone_spec(&"snow_aurora").is_empty()).is_true()


func test_on_new_songs_by_place() -> void:
	F2Tunables.set_value(R63Scope.ROW_SONGS, true)
	var o: MusicOst = _make()
	var home: Dictionary = o.zone_spec(&"home")
	assert_str(String(home.get("track", ""))).is_equal("ost_03_home_el1")
	assert_float(float(home.get("min_stay_s", 0.0))).is_equal(20.0)
	assert_bool(bool(home.get("carry_previous", false))).is_true()
	assert_float(float(home.get("carry_db", 0.0))).is_equal(-15.0)
	var ev: Dictionary = o.zone_spec(&"evening")
	assert_str(String(ev.get("track", ""))).is_equal("ost_08_evening_el1")
	assert_bool(bool(ev.get("carry_previous", false))).is_true()
	var au: Dictionary = o.zone_spec(&"snow_aurora")
	assert_str(String(au.get("track", ""))).is_equal("ost_34_aurora_el1")
	assert_str(String(au.get("danger", ""))).is_equal("ost_19_snow_danger_el1")
	assert_str(String(o.zone_spec(&"climb").get("track", ""))).is_equal("ost_35_climb_el1")
	# the aurora song in the ridge, the Snow's danger song over it when an enemy is near
	_run(o, &"snow", 20.0)
	_run(o, &"snow_aurora", 6.0)
	assert_str(String(o.state()["bed"])).is_equal("ost_34_aurora_el1")
	_run(o, &"snow_aurora", 8.0, 1)
	assert_int(o.r61_swells).is_equal(1)


func test_climb_song_under_the_victory_tail() -> void:
	F2Tunables.set_value(R63Scope.ROW_SONGS, true)
	var o: MusicOst = _make()
	var b: FakeBoss = FakeBoss.new()
	add_child(b)
	_keep.append(b)
	b.add_to_group(&"bosses")
	_run(o, &"forest", 10.0)
	_run(o, &"forest_boss", 1.0)
	b.started = true
	b.state = &"attack"
	_run(o, &"forest_boss", 10.0)
	b.fight_over.emit(&"killed")
	_run(o, &"forest_boss", 3.0)
	b.remove_from_group(&"bosses")
	var vic: float = float((o._tracks.get("ost_32_victory", {}) as Dictionary).get("duration_s", 30.0))
	_run(o, &"climb", 1.0)
	assert_str(String(o.state()["bed"])).override_failure_message("the climb song cut the Victory").is_equal("")
	_run(o, &"climb", maxf(0.0, vic - 4.5))  # the Victory (in since the kill + 2 s, 2 s played) now has 2.5 s left
	var climb_at: Dictionary = {}
	for e: Dictionary in o.track_log:
		if String(e["track"]) == "ost_35_climb_el1":
			climb_at = e
	assert_bool(climb_at.is_empty()).override_failure_message("the climb song never came").is_false()
	assert_float(float(climb_at["xfade"])).is_equal(3.0)
	assert_str(String(climb_at["zone"])).is_equal("climb")
	var victory_cut: bool = false
	for m: String in o.moments:
		victory_cut = victory_cut or m.begins_with("victory_cut")
	assert_bool(victory_cut).override_failure_message("the Victory was cut").is_false()


func test_each_song_one_string_with_its_spare() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MusicOst.DATA_PATH)) as Dictionary
	var tracks: Dictionary = d["tracks"] as Dictionary
	for nm: String in ["ost_03_home_el1", "ost_08_evening_el1", "ost_34_aurora_el1", "ost_34_aurora_el2", "ost_35_climb_el1", "ost_35_climb_el2"]:
		var t: Dictionary = tracks.get(nm, {}) as Dictionary
		assert_bool(t.is_empty()).override_failure_message("%s not prepped" % nm).is_false()
		assert_bool(bool(t.get("r63", false))).override_failure_message("%s not marked r63" % nm).is_true()
		assert_float(absf(float(t["lufs"]) + 16.0)).is_less_equal(0.3)
		assert_float(float(t["tp"])).is_less(-1.4)
		assert_bool(ResourceLoader.exists(String(t["file"]))).override_failure_message("%s file" % nm).is_true()
	var songs: Dictionary = (d["r63"] as Dictionary)["songs"] as Dictionary
	for z: String in ["snow_aurora", "climb", "home", "evening"]:
		assert_bool(String((songs[z] as Dictionary)["track"]).ends_with("_el1")).is_true()
