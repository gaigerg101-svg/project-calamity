extends GdUnitTestSuite
## Run 44 D: F2 WORLD > R44 HARD WASTELAND picks the place: ON (the default since 06:15, the lead) = place44; OFF = Run 43's place41 in the pass and in JUMP TO; ON: a place41 beat
## lands at its x44/y44. The whard_* beats name place44 themselves. Seen red once (the default flipped to ON in a scratch copy: test_off_is_run_43 failed).


func before_test() -> void:
	F2Tunables.clear_for_test()
	WastelandRoom.register_f2()


func after_test() -> void:
	F2Tunables.end_test()


func test_on_by_default() -> void:
	assert_bool(WastelandRoom.hard_on()).is_true()


func test_off_is_run_43() -> void:
	F2Tunables.set_value(WastelandRoom.HARD_ROW, false)
	assert_bool(WastelandRoom.hard_on()).is_false()
	assert_str(WastelandRoom.place_scene()).is_equal(WastelandRoom.PLACE_SCENE)
	assert_str(WastelandRoom.PLACE_SCENE).contains("place41")


func test_on_picks_place44() -> void:
	F2Tunables.set_value(WastelandRoom.HARD_ROW, true)
	assert_bool(ResourceLoader.exists(WastelandRoom.PLACE44_SCENE)).is_true()
	assert_bool(WastelandRoom.hard_on()).is_true()
	assert_str(WastelandRoom.place_scene()).is_equal(WastelandRoom.PLACE44_SCENE)


func test_every_place41_beat_has_a_place44_spot_and_the_hard_beats_name_place44() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/test/jumps.json")) as Dictionary
	var hard: int = 0
	var p44: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/wasteland/place44.json")) as Dictionary
	var w: float = float(p44["room_w"])
	for bv: Variant in (d["beats"] as Array):
		var b: Dictionary = bv as Dictionary
		if String(b.get("group", "")) != "WASTELAND":
			continue
		var id: String = String(b["id"])
		if id.begins_with("whard_"):
			hard += 1
			assert_str(String(b.get("scene", ""))).override_failure_message("%s must name place44" % id).contains("place44")
			assert_float(float(b["x"])).is_less(w)
		elif not b.has("scene"):
			assert_bool(b.has("x44") and b.has("y44")).override_failure_message("%s has no place44 spot" % id).is_true()
			assert_float(float(b["x44"])).is_less(w)
	assert_int(hard).is_greater_equal(6)
