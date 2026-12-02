extends GdUnitTestSuite
## Run 40 lane B: S4 + S5's new rooms in the shaped layout (data/snow/ridge_r38.json), held as data so a regenerate cannot quietly undo them.
## S4 is a rest: no enemy, no hazard, the optional watch-post climb one jump a plank. S5's thin ice is taught alone (b: plates over a shallow notch, no enemy on them),
## ramped with the dash (d: an open gap past the plates wider than a double jump reaches, within a dash), and combined with the grapple (g: a cliff higher than a double jump
## rises, a ring in reach from the plates). Every pit has a stair out (a fall is a detour, never a death). The checker runs on a broken copy too: the proof it can fail.

const DATA: String = "res://data/snow/ridge_r38.json"
const DJ_ACROSS: float = 292.0  ## snowlib.Walker's measured reach: a running jump + double jump (no dash)
const DJ_UP: float = 143.0
const DASH_ACROSS: float = 384.0
const HOOK: float = 230.0


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary


func _items(d: Dictionary, k: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iv: Variant in (d.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == k:
			out.append(it)
	return out


## Problems with the rooms, as text (empty = clean).
func _problems(d: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for it: Dictionary in _items(d, "spawn"):
		if float(it["x"]) < 1280.0:
			out.append("an enemy in S4 (the rest): %s" % String(it.get("id", "")))
	for k: String in ["thin_ice", "crumble", "icicle"]:
		for it: Dictionary in _items(d, k):
			if float(it["x"]) < 1280.0:
				out.append("a hazard in S4: %s at %d" % [k, int(float(it["x"]))])
	var ice: Array[Dictionary] = _items(d, "thin_ice")
	# b, d, g: the three new thin-ice rooms (x ranges of their beats)
	var rooms: Dictionary = {"b": Vector2(1920, 2560), "d": Vector2(3200 - 280, 3840 - 400), "g": Vector2(5120 - 600, 5760 - 600)}
	for key: String in rooms:
		var r: Vector2 = rooms[key] as Vector2
		var n: int = 0
		for it: Dictionary in ice:
			if float(it["x"]) >= r.x and float(it["x"]) < r.y:
				n += 1
		if n == 0:
			out.append("room %s has no thin ice" % key)
	for sv: Variant in (d.get("route", []) as Array):
		var st: Dictionary = sv as Dictionary
		var op: String = String(st.get("op", ""))
		if op == "jump" and float(st["x"]) > 2900.0 and float(st["x"]) < 3300.0:  # d: the cracking span
			var dx: float = absf(float(st["tx"]) - float(st["x"]))
			if dx <= DJ_ACROSS or dx > DASH_ACROSS - 40.0:
				out.append("the cracking span is %d across (a double jump reaches %d, keep it under %d)" % [int(dx), int(DJ_ACROSS), int(DASH_ACROSS - 40.0)])
			if int(st.get("dash", 0)) != 1:
				out.append("the cracking span's step does not dash")
		if op == "hook" and float(st["x"]) > 4500.0 and float(st["x"]) < 5000.0:  # g: the ring over the breaking floor
			var rise: float = 130.0 - float(st["ty"])
			if rise <= DJ_UP:
				out.append("g's cliff is only %d up: a double jump does it, the ring asks nothing" % int(rise))
			var dist: float = Vector2(float(st["x"]), 100.0).distance_to(Vector2(float(st["rx"]), float(st["ry"])))
			if dist > HOOK:
				out.append("g's ring is %d px from the plates" % int(dist))
	# S4's climb: one jump a plank (<= 62 up, <= 140 across)
	var py: float = 296.0
	var px: float = 1150.0
	for sv: Variant in (d.get("route", []) as Array):
		var st: Dictionary = sv as Dictionary
		if String(st.get("op", "")) == "jump" and float(st["x"]) < 1280.0:
			if py - float(st["ty"]) > 62.0 or absf(float(st["tx"]) - px) > 140.0:
				out.append("the watch-post plank at (%d,%d) is more than one jump" % [int(float(st["tx"])), int(float(st["ty"]))])
			px = float(st["tx"])
			py = float(st["ty"])
	if py > 20.0:
		out.append("the watch-post never reaches its lookout (last %d)" % int(py))
	# every pit has a stair out: a plank within 70 px above its floor, inside it
	for pv: Variant in (d.get("pits", []) as Array):
		var pit: Array = pv as Array
		var ok: bool = false
		for qv: Variant in (d.get("plats", []) as Array):
			var q: Array = qv as Array
			if float(q[0]) >= float(pit[0]) - 2.0 and float(q[0]) < float(pit[1]) and float(pit[2]) - float(q[1]) > 0.0 and float(pit[2]) - float(q[1]) <= 70.0:
				ok = true
		if not ok:
			out.append("the pit at x %d has no stair out" % int(float(pit[0])))
	return out


func test_the_rooms_ask_what_they_say() -> void:
	var probs: Array[String] = _problems(_data())
	assert_array(probs).override_failure_message("ridge rooms: %s" % "; ".join(probs)).is_empty()


func test_the_spawns_stay_where_lane_e_measured_them() -> void:
	var want: Dictionary = {"s5_a": 2010.0, "s5_b": 3700.0, "s5_c": 3820.0, "s5_e": 5170.0, "s5_d": 5330.0, "s5_ram": 5430.0, "s5_f": 6230.0, "s5_g": 6490.0, "s5_cub2": 6330.0}
	for it: Dictionary in _items(_data(), "spawn"):
		var id: String = String(it.get("id", ""))
		if want.has(id):
			assert_float(float(it["x"])).override_failure_message("%s moved" % id).is_equal(float(want[id]))
			want.erase(id)
	assert_dict(want).override_failure_message("spawns missing: %s" % str(want.keys())).is_empty()


## Run 40 Block B: the two rooms appended at S5's end, and the bands long enough for the wider piece (a band shorter than 640 + (room_w - 640) * scroll ends inside the view).
func test_the_appended_rooms_and_the_bands_reach_the_end() -> void:
	var d: Dictionary = _data()
	var rw: float = float(d["room_w"])
	assert_float(rw).override_failure_message("the ridge is %d wide (two rooms appended)" % int(rw)).is_greater(7680.0)
	var hooks_k: int = 0
	var dash_k: int = 0
	for sv: Variant in (d["route"] as Array):
		var st: Dictionary = sv as Dictionary
		if float(st.get("x", 0.0)) > 7680.0 and float(st.get("x", 0.0)) < 8450.0:
			if String(st.get("op", "")) == "hook":
				hooks_k += 1
			if String(st.get("op", "")) == "jump" and int(st.get("dash", 0)) == 1 and absf(float(st["tx"]) - float(st["x"])) > DJ_ACROSS:
				dash_k += 1
	assert_int(hooks_k).override_failure_message("k (the plate chain) has no hook").is_greater_equal(1)
	assert_int(dash_k).override_failure_message("k (the plate chain) has no dash past a double jump's reach").is_greater_equal(1)
	var ice_l: int = 0
	for it: Dictionary in _items(d, "thin_ice"):
		if float(it["x"]) > 8450.0:
			ice_l += 1
	assert_int(ice_l).override_failure_message("l (the crossing) has %d plates" % ice_l).is_greater_equal(4)
	var bands: String = String(((d["bands"] as Array)[0] as Dictionary)["json"])
	var lj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(bands)) as Dictionary
	for lv: Variant in (lj["layers"] as Array):
		var L: Dictionary = lv as Dictionary
		var tex: Texture2D = load(String(L["path"])) as Texture2D
		var need: float = 640.0 + (rw - 640.0) * float(L["scroll"])
		assert_float(float(tex.get_width())).override_failure_message("band %s is %d wide, the piece needs %d" % [String(L["id"]), tex.get_width(), int(need)]).is_greater_equal(need)


func test_the_checker_catches_broken_rooms() -> void:
	var bad: Dictionary = _data().duplicate(true)
	(bad["items"] as Array).append({"k": "spawn", "kind": "wisp", "id": "test_s4", "x": 600.0, "y": 320.0})
	for sv: Variant in (bad["route"] as Array):
		var st: Dictionary = sv as Dictionary
		if String(st.get("op", "")) == "jump" and float(st["x"]) > 2900.0 and float(st["x"]) < 3300.0:
			st["tx"] = float(st["x"]) + 200.0  # a gap a double jump crosses
	var probs: Array[String] = _problems(bad)
	var s4: bool = false
	var span: bool = false
	for p: String in probs:
		s4 = s4 or p.contains("test_s4")
		span = span or p.contains("cracking span is")
	assert_bool(s4).override_failure_message("an enemy in S4 must fail: %s" % str(probs)).is_true()
	assert_bool(span).override_failure_message("a double-jump span must fail: %s" % str(probs)).is_true()
