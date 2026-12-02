extends GdUnitTestSuite
## Run 41 B: the rebuilt Wasteland's layout (docs/goal41/ITER_B.md): the place's data and chunks exist with their painted play pictures, the ground is shaped (WORLD_RULES R1/R9: no
## near-vertical edge over 48 px, no level run of 640 px or more), every vent has the route step that rides it, no vent or spawn straddles a chunk cut, the checkpoints and lamps are
## in order. The audit is seen to fail on a box (test_the_audit_fails_on_a_box).

const DATA: String = "res://rooms/wasteland/place41.json"


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary


## Near-vertical edges over 48 px in a list of polylines (|dy| > 48 with |dx| < 0.2 |dy|).
func _vertical_edges(lines: Array) -> int:
	var n: int = 0
	for pl: Variant in lines:
		var pts: Array = pl as Array
		for i: int in pts.size() - 1:
			var a: Array = pts[i] as Array
			var b: Array = pts[i + 1] as Array
			var dx: float = absf(float(b[0]) - float(a[0]))
			var dy: float = absf(float(b[1]) - float(a[1]))
			if dy > 48.0 and dx < 0.2 * dy:
				n += 1
	return n


## Level runs (same y) of 640 px or more on a walk line above the pit floors (y < 420).
func _level_runs(lines: Array) -> int:
	var n: int = 0
	for pl: Variant in lines:
		var pts: Array = pl as Array
		var i: int = 0
		while i < pts.size() - 1:
			var a: Array = pts[i] as Array
			var j: int = i
			while j + 1 < pts.size() and absf(float((pts[j + 1] as Array)[1]) - float(a[1])) < 0.5:
				j += 1
			if float(a[1]) < 420.0 and float((pts[j] as Array)[0]) - float(a[0]) >= 640.0:
				n += 1
			i = maxi(j, i + 1)
	return n


func test_the_data_chunks_and_play_pictures_exist() -> void:
	var d: Dictionary = _data()
	assert_str(String(d.get("id", ""))).is_equal("place41")
	var chunks: Array = d.get("chunks", []) as Array
	assert_int(chunks.size()).is_greater(0)
	for c: Variant in chunks:
		var cd: Dictionary = c as Dictionary
		assert_bool(FileAccess.file_exists(String(cd["path"]))).override_failure_message("missing chunk " + String(cd["id"])).is_true()
		var n: int = String(cd["id"]).trim_prefix("p").to_int()
		assert_bool(ResourceLoader.exists("res://art/arenas/wasteland/r41/play_%02d.png" % n)).override_failure_message("no play picture for " + String(cd["id"])).is_true()
	for lv: Variant in (d.get("layers", []) as Array):
		assert_bool(ResourceLoader.exists(String((lv as Dictionary)["path"]))).override_failure_message("missing band " + String((lv as Dictionary)["path"])).is_true()


func test_the_ground_has_no_near_vertical_edge_and_no_640_level_run() -> void:
	var d: Dictionary = _data()
	var lines: Array = (d.get("ground", []) as Array).duplicate()
	for cp: Variant in (d.get("caps", []) as Array):
		for side: String in ["l", "r"]:
			if (cp as Dictionary).get(side) != null:
				lines.append((cp as Dictionary)[side])
	assert_int(_vertical_edges(lines)).override_failure_message("near-vertical edges over 48 px in the shaped ground").is_equal(0)
	assert_int(_level_runs(d.get("ground", []) as Array)).override_failure_message("a level run of 640 px or more").is_equal(0)


func test_the_audit_fails_on_a_box() -> void:
	var box: Array = [[[0, 300], [0, 420], [100, 420], [100, 300]]]
	assert_int(_vertical_edges(box)).is_greater(0)
	assert_int(_level_runs([[[0, 320], [700, 320]]])).is_equal(1)


func test_every_vent_has_a_ride_step_and_none_straddles_a_chunk_cut() -> void:
	var d: Dictionary = _data()
	var rides: Array = []
	for st: Variant in (d.get("route", []) as Array):
		if String((st as Dictionary).get("op", "")) == "ride":
			rides.append(st)
	for it: Variant in (d.get("items", []) as Array):
		var id: Dictionary = it as Dictionary
		var x: float = float(id["x"])
		var w: float = float(id.get("w", 0.0))
		var k: String = String(id["k"])
		if k == "vent" or k == "spawn" or k == "ring":
			var cut: float = roundf(x / 640.0) * 640.0
			assert_bool(absf(x - cut) > 24.0 and absf(x + w - cut) > 24.0).override_failure_message("%s at x %d sits on a chunk cut" % [k, int(x)]).is_true()
		if k == "vent":
			var found: bool = false
			for r: Variant in rides:
				if absf(float((r as Dictionary)["x"]) - (x + w * 0.5)) < 4.0:
					found = true
			assert_bool(found).override_failure_message("the vent at %d has no ride step in the route" % int(x)).is_true()


func test_a_checkpoint_or_lamp_every_stretch_and_the_lamps_are_checkpoints() -> void:
	var d: Dictionary = _data()
	var xs: Array[float] = []
	for c: Variant in (d.get("checkpoints", []) as Array):
		xs.append(float((c as Dictionary)["x"]))
	xs.sort()
	assert_int(xs.size()).is_greater_equal(2)
	var prev: float = 0.0
	for x: float in xs:
		assert_float(x - prev).override_failure_message("no checkpoint for %d px before x %d (about 60-90 s of play)" % [int(x - prev), int(x)]).is_less(2200.0)
		prev = x
	for it: Variant in (d.get("items", []) as Array):
		if String((it as Dictionary)["k"]) == "lantern":
			var lx: float = float((it as Dictionary)["x"])
			var hit: bool = false
			for x: float in xs:
				if absf(x - lx) < 4.0:
					hit = true
			assert_bool(hit).override_failure_message("lamp at %d is not in the checkpoints list" % int(lx)).is_true()


## The grapple room's rule (the lead's two "new uses"): a ring that a ride's step throws at is OUT of the hook's 240 px from the vent's foot (the ground he stands on) and IN range (<= 232) from the top of the
## column: the heat is what brings the ring within reach. Seen red by moving a ring (test_the_grapple_rule_fails_on_a_ring_in_ground_reach).
func _ring_rule_ok(vent_x: float, vent_top: float, vent_h: float, vent_w: float, rx: float, ry: float) -> bool:
	var cx: float = vent_x + vent_w * 0.5
	var foot: Vector2 = Vector2(cx, vent_top + vent_h)
	var top: Vector2 = Vector2(cx, vent_top + 4.0)
	return foot.distance_to(Vector2(rx, ry)) > 240.0 and top.distance_to(Vector2(rx, ry)) <= 232.0


func test_the_grapple_room_needs_the_heat() -> void:
	var d: Dictionary = _data()
	var checked: int = 0
	for st: Variant in (d.get("route", []) as Array):
		var sd: Dictionary = st as Dictionary
		if String(sd.get("op", "")) != "ride" or not sd.has("rx"):
			continue
		for it: Variant in (d.get("items", []) as Array):
			var id: Dictionary = it as Dictionary
			if String(id["k"]) == "vent" and absf(float(id["x"]) + float(id.get("w", 64.0)) * 0.5 - float(sd["x"])) < 4.0:
				assert_bool(_ring_rule_ok(float(id["x"]), float(id["y"]), float(id["h"]), float(id.get("w", 64.0)), float(sd["rx"]), float(sd["ry"]))).override_failure_message("the ring at (%d,%d) is in ground reach or out of the heat's reach" % [int(sd["rx"]), int(sd["ry"])]).is_true()
				checked += 1
	assert_int(checked).override_failure_message("no ride step throws at a ring").is_greater(0)


func test_the_grapple_rule_fails_on_a_ring_in_ground_reach() -> void:
	assert_bool(_ring_rule_ok(7535.0, 130.0, 190.0, 64.0, 7600.0, 280.0)).is_false()  # a ring a hook's throw from the ground
	assert_bool(_ring_rule_ok(7535.0, 130.0, 190.0, 64.0, 9000.0, 120.0)).is_false()  # a ring the heat cannot bring into reach
