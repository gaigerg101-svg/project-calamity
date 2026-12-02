extends GdUnitTestSuite
## Run 41 A: S5 n, the exam yard (the lead approved it for E's three timed waves). The layout data the chunks and the painter are written from: the ridge is 10560 wide with a beat s5_n; a plain
## checkpoint at the near end (9640, 130); 840 px of DEAD LEVEL floor (the ram's stake needs 330 level; E's spawns come from an overlay, so the shaper is told to keep it nominal); two lees whose top is
## 65 px over the floor, 120 wide, both end faces soffits (an overhang: E: a cub must not be able to walk up them); the rest lantern on a shelf 40 px up at the far end; the bands wide enough for the room
## (a band that is too short ends inside the view) and the yard's JUMP TO beat.

const RIDGE: String = "res://data/snow/ridge_r38.json"
const FLOOR_Y: float = 130.0


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _d() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RIDGE)) as Dictionary


## A left-end face going DOWN steps only INWARD (right): x never decreases; a right-end face: x never increases. Down to `until_y`.
func _soffits(face: Array, side: String, until_y: float) -> bool:
	var px: float = INF
	for p: Variant in face:
		var pt: Array = p as Array
		if float(pt[1]) > until_y:
			break
		if px != INF:
			if side == "r" and float(pt[0]) > px + 0.5:
				return false
			if side == "l" and float(pt[0]) < px - 0.5:
				return false
		px = float(pt[0])
	return true


func test_the_ridge_is_10560_wide_with_the_yard_beat_the_post_and_the_lantern() -> void:
	var d: Dictionary = _d()
	assert_float(float(d["room_w"])).is_equal(10560.0)
	var ids: Array[String] = []
	for b: Variant in d["beats"] as Array:
		ids.append(str((b as Dictionary)["id"]))
	assert_bool(ids.has("s5_n")).is_true()
	var cps: Dictionary = {}
	for c: Variant in d["checkpoints"] as Array:
		cps[str((c as Dictionary)["id"])] = c
	assert_bool(cps.has("cp_s5_yard")).is_true()
	assert_float(float((cps["cp_s5_yard"] as Dictionary)["x"])).is_equal(9640.0)
	assert_float(float((cps["cp_s5_yard"] as Dictionary)["y"])).is_equal(FLOOR_Y)
	var lantern: Dictionary = {}
	for it: Variant in d["items"] as Array:
		var itd: Dictionary = it as Dictionary
		if str(itd.get("k", "")) == "lantern" and float(itd["x"]) > 9600.0:
			lantern = itd
	assert_bool(lantern.is_empty()).is_false()
	assert_float(float(lantern["y"])).is_equal(FLOOR_Y - 40.0)
	assert_float(float(lantern["x"])).is_greater_equal(10440.0)
	# nothing stands on thin ice in the yard
	for it: Variant in d["items"] as Array:
		var itd2: Dictionary = it as Dictionary
		if str(itd2.get("k", "")) == "thin_ice":
			assert_bool(float(itd2["x"]) >= 9600.0).is_false()


func test_the_yard_floor_is_dead_level_for_840_px() -> void:
	var d: Dictionary = _d()
	var worst: float = 0.0
	var seen: int = 0
	for g: Variant in d["ground"] as Array:
		for p: Variant in g as Array:
			var pt: Array = p as Array
			if float(pt[0]) >= 9640.0 and float(pt[0]) <= 10400.0 and float(pt[1]) > 100.0 and float(pt[1]) < 160.0:
				seen += 1
				worst = maxf(worst, absf(float(pt[1]) - FLOOR_Y))
	assert_int(seen).is_greater(10)
	assert_float(worst).override_failure_message("the yard floor swells by %.0f px" % worst).is_equal(0.0)


func test_the_two_lees_are_65_over_the_floor_120_wide_with_soffit_faces() -> void:
	var d: Dictionary = _d()
	var ground: Array = d["ground"] as Array
	var caps: Array = d["caps"] as Array
	var found: int = 0
	for k: int in ground.size():
		var pl: Array = ground[k] as Array
		var x0: float = float((pl[0] as Array)[0])
		var x1: float = float((pl[pl.size() - 1] as Array)[0])
		if (absf(x0 - 9760.0) <= 8.0 and absf(x1 - 9880.0) <= 8.0) or (absf(x0 - 10240.0) <= 8.0 and absf(x1 - 10360.0) <= 8.0):
			found += 1
			var top: float = INF
			for p: Variant in pl:
				top = minf(top, float((p as Array)[1]))
			assert_float(top).is_equal(FLOOR_Y - 65.0)
			var cp: Dictionary = caps[k] as Dictionary
			assert_bool(_soffits(cp["l"] as Array, "l", FLOOR_Y)).is_true()
			assert_bool(_soffits(cp["r"] as Array, "r", FLOOR_Y)).is_true()
	assert_int(found).is_equal(2)
	# the checker can fail: a face that steps OUT (a tread a cub could land on) is red
	assert_bool(_soffits([[9760, 74], [9752, 95], [9768, 120]], "l", FLOOR_Y)).is_false()


func test_the_ridge_bands_are_wide_enough_for_the_room() -> void:
	var lj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/arenas/snow/ridge/layers_r41.json")) as Dictionary
	for L: Variant in lj["layers"] as Array:
		var ld: Dictionary = L as Dictionary
		var id: String = str(ld["id"])
		if id != "far" and id != "mid" and id != "near":
			continue
		var tex: Texture2D = load(str(ld["path"])) as Texture2D
		var need: int = int(ceil(640.0 + (10560.0 - 640.0) * float(ld["scroll"])))
		assert_int(tex.get_width()).override_failure_message("%s is %d wide, the room needs %d" % [id, tex.get_width(), need]).is_greater_equal(need)
	var found: bool = false
	var jd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/test/jumps.json")) as Dictionary
	for j: Variant in jd["beats"] as Array:
		if str((j as Dictionary).get("id", "")) == "snow_yard":
			found = true
	assert_bool(found).is_true()
