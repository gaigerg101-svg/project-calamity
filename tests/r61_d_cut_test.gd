extends GdUnitTestSuite
## Run 61 lane D (N20; WORLD > R61 SNOW, docs/goal61/SNOW_CUT.md): the Snow's three cuts, on the layout data the room reads.
## ON: the trail ends at x 14080 (its door leads to the ridge, the Falls skipped), the ridge ends at x 9600 (the exam yard gone), the mountain and the
## Rib Gate untouched, no route step or checkpoint beyond a cut. OFF: every layout exactly as its file. Pins the row on both sides (R61Snow.on_override
## and the F2 row itself).

const ROW: StringName = &"r61_snow"


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Snow.on_override = -1
	F2Tunables.set_value(ROW, false)


func after_test() -> void:
	R61Snow.on_override = -1
	F2Tunables.end_test()


func _layout(piece: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s_r38.json" % piece))
	return v as Dictionary


func _end(rd: Dictionary) -> float:
	var ch: Array = rd.get("chunks", []) as Array
	return float((ch[ch.size() - 1] as Dictionary).get("x1", 0.0))


func test_off_is_the_file() -> void:
	F2Tunables.set_value(ROW, false)
	assert_bool(R61Snow.on()).is_false()
	for piece: String in ["trail", "falls", "ridge", "mountain", "join"]:
		var rd: Dictionary = _layout(piece)
		assert_bool(R61Snow.trim(rd) == rd).override_failure_message(piece).is_true()
	assert_str(R61Snow.door("res://rooms/snow/falls.tscn")).is_equal("res://rooms/snow/falls.tscn")


func test_on_cuts() -> void:
	F2Tunables.set_value(ROW, true)
	assert_bool(R61Snow.on()).is_true()
	var trail: Dictionary = R61Snow.trim(_layout("trail"))
	assert_float(_end(trail)).is_equal(14080.0)
	assert_str(String(trail.get("next", ""))).is_equal("res://rooms/snow/ridge.tscn")
	var ridge: Dictionary = R61Snow.trim(_layout("ridge"))
	assert_float(_end(ridge)).is_equal(9600.0)
	assert_str(String(ridge.get("next", ""))).is_equal("res://rooms/snow/mountain.tscn")
	for rd: Dictionary in [trail, ridge]:
		var cut: float = _end(rd)
		var route: Array = rd.get("route", []) as Array
		for s: Variant in route:
			assert_float(float((s as Dictionary).get("x", 0.0))).is_less(cut)
		assert_float(float((route[route.size() - 1] as Dictionary).get("x", 0.0))).is_equal(cut - 8.0)
		for c: Variant in (rd.get("checkpoints", []) as Array):
			assert_float(float((c as Dictionary).get("x", 0.0))).is_less(cut)
	var mountain: Dictionary = _layout("mountain")
	assert_bool(R61Snow.trim(mountain) == mountain).is_true()
	assert_str(R61Snow.door("res://rooms/snow/falls.tscn")).is_equal("res://rooms/snow/ridge.tscn")


func test_trim_leaves_the_file_copy_alone() -> void:
	R61Snow.on_override = 1
	var rd: Dictionary = _layout("trail")
	var n: int = (rd["chunks"] as Array).size()
	var _t: Dictionary = R61Snow.trim(rd)
	assert_int((rd["chunks"] as Array).size()).is_equal(n)
	assert_int(n).is_equal(24)
