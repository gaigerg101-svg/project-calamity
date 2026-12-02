extends GdUnitTestSuite
## Run 38 W: the Snow made whole (docs/goal38/WORLD_RULES.md R1/R2/R5): the F2 row (OFF = Run 37's files), the shaped layout's polygons (no vertical riser over 32 px,
## no level run of 640 px or more except a pit floor), and that every shaped chunk has its painted play picture. Run 37's own files are the proof the check can fail.

const PIECES: Array[String] = ["trail", "falls", "ridge", "mountain", "join"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	SnowRoom.register_f2()


func after_test() -> void:
	F2Tunables.end_test()


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s.json" % name)) as Dictionary


## [vertical risers over 32 px, level runs of 640 px or more that are not a pit floor] in a layout's ground polylines.
func _audit(d: Dictionary) -> Vector2i:
	var risers: int = 0
	var flats: int = 0
	for pl: Variant in (d.get("ground", []) as Array):
		var pts: Array = pl as Array
		var i: int = 0
		while i < pts.size() - 1:
			var a: Array = pts[i] as Array
			var b: Array = pts[i + 1] as Array
			if absf(float(a[0]) - float(b[0])) < 0.5 and absf(float(a[1]) - float(b[1])) > 32.0:
				risers += 1
			var j: int = i
			while j + 1 < pts.size() and absf(float((pts[j + 1] as Array)[1]) - float(a[1])) < 0.5:
				j += 1
			var yard: bool = float(a[0]) >= 9300.0 and float((pts[j] as Array)[0]) <= 10450.0  # Run 41 A: S5 n the exam yard is an arena with a job: its floor stays dead level (E's ram stake and spawns); tests/r41_a_yard_test.gd pins it
			if float(a[1]) < 300.0 and float((pts[j] as Array)[0]) - float(a[0]) >= 640.0 and not yard:
				flats += 1
			i = maxi(j, i + 1)
	return Vector2i(risers, flats)


func test_the_row_is_on_by_default_and_off_gives_run_37s_files() -> void:
	assert_bool(SnowRoom.whole_on()).is_true()  # Run 38 lead: ON after the 1x before/after pairs
	assert_str(SnowRoom.data_for("res://data/snow/trail.json")).is_equal("res://data/snow/trail_r38.json")
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, false)
	assert_str(SnowRoom.data_for("res://data/snow/trail.json")).is_equal("res://data/snow/trail.json")
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, true)
	assert_str(SnowRoom.data_for("res://data/snow/nope.json")).is_equal("res://data/snow/nope.json")


func test_run_37s_ground_has_boxes_and_the_shaped_ground_has_none() -> void:
	for piece: String in ["trail", "ridge"]:
		var old: Vector2i = _audit(_data(piece))
		var shaped: Vector2i = _audit(_data(piece + "_r38"))
		assert_int(old.x).override_failure_message("%s: Run 37's ground should have vertical risers (the check must be able to fail)" % piece).is_greater(0)
		assert_int(shaped.x).override_failure_message("%s: %d vertical risers over 32 px in the shaped ground" % [piece, shaped.x]).is_equal(0)


func test_no_level_run_over_640_px_in_the_shaped_trail_and_ridge() -> void:
	for piece: String in ["trail", "ridge"]:
		var shaped: Vector2i = _audit(_data(piece + "_r38"))
		assert_int(shaped.y).override_failure_message("%s: %d level runs of 640 px or more" % [piece, shaped.y]).is_equal(0)


func test_every_shaped_chunk_exists_with_a_play_picture() -> void:
	for piece: String in PIECES:
		var d: Dictionary = _data(piece + "_r38")
		assert_str(String(d.get("id", ""))).is_equal(piece)
		var chunks: Array = d.get("chunks", []) as Array
		assert_int(chunks.size()).is_greater(0)
		for c: Variant in chunks:
			var cid: String = String((c as Dictionary).get("id", ""))
			assert_bool(cid.contains("_r38_")).is_true()
			assert_bool(FileAccess.file_exists(String((c as Dictionary).get("path", "")))).override_failure_message("missing chunk %s" % cid).is_true()
			assert_bool(ResourceLoader.exists("res://art/arenas/snow/%s/play/%s.png" % [piece, cid])).override_failure_message("no play picture for %s" % cid).is_true()


func test_the_shaped_route_is_never_shorter_than_run_37s() -> void:
	for piece: String in PIECES:
		var a: Array = _data(piece).get("route", []) as Array
		var b: Array = _data(piece + "_r38").get("route", []) as Array
		assert_int(b.size()).override_failure_message("%s: the shaped route is shorter than Run 37's (%d vs %d)" % [piece, b.size(), a.size()]).is_greater_equal(a.size())


func test_the_falls_floors_are_broken_and_the_crumbles_are_a_diagonal() -> void:
	var old: Dictionary = _data("falls")
	var shaped: Dictionary = _data("falls_r38")
	var full_old: int = 0
	var full_new: int = 0
	for p: Variant in (old.get("plats", []) as Array):
		if float((p as Array)[2]) >= 1280.0:
			full_old += 1
	for p: Variant in (shaped.get("plats", []) as Array):
		if float((p as Array)[2]) >= 1280.0:
			full_new += 1
	assert_int(full_old).override_failure_message("Run 37's falls has full-width shelves (the check must be able to fail)").is_greater(0)
	assert_int(full_new).override_failure_message("%d full-width shelves left in the shaped falls" % full_new).is_equal(0)
	# Run 40 A: the Falls climb two more stages and stage 5 (the crumble wall) has its own diagonal: the crumbles are read per stage (between a stage's floor and the next)
	var ys: Array = shaped.get("stages", []) as Array
	assert_int(ys.size()).is_greater_equal(6)
	for k: int in range(1, ys.size() - 1):
		var cr: Array = []
		for it: Variant in (shaped.get("items", []) as Array):
			var y: float = float((it as Dictionary).get("y", 0.0))
			if String((it as Dictionary).get("k", "")) == "crumble" and y < float(ys[k]) and y > float(ys[k + 1]):
				cr.append(it)
		if k == 1:
			assert_int(cr.size()).is_equal(6)
		for i: int in range(1, cr.size()):
			var dx: float = float((cr[i] as Dictionary)["x"]) - float((cr[i - 1] as Dictionary)["x"])
			assert_float(dx).override_failure_message("stage %d crumble spacing %.0f: a single jump (172) must not reach" % [k, dx]).is_greater(172.0)
