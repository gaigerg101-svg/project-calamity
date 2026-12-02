extends GdUnitTestSuite
## Run 63 W (W3, WORLD > R63 SNOW; GG 1 Dec: "snow area is way too big ... shorter by 30ish percent or more"): docs/goal63/W3_SNOW_CUT.md.
##   The trail starts at s2_a (5760), the ridge runs s5_a .. s5_j (1280 .. 7680), each cut on a chunk edge (nothing re-mapped, nothing floats);
##   an entry inside a cut part lands at the new start; 30 screens in all with the mountain and the join; the trail's two Pilgrims behind the row.
## Every case pins R63 SNOW (and Run 61's cut under it) on its own side.

func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	R61Scope.register_f2()
	R63Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_SNOW, true)
	F2Tunables.set_value(R63Scope.ROW_SNOW, false)
	R63Snow.on_override = -1
	R61Snow.on_override = -1


func after_test() -> void:
	R63Snow.on_override = -1
	R61Snow.on_override = -1
	F2Tunables.end_test()


func _piece(id: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s_r38.json" % id))
	return R61Snow.trim(v as Dictionary)


func test_row_both_sides() -> void:
	F2Tunables.set_value(R63Scope.ROW_SNOW, true)
	assert_bool(R63Snow.on()).is_true()
	F2Tunables.set_value(R63Scope.ROW_SNOW, false)
	assert_bool(R63Snow.on()).is_false()
	var t: Dictionary = _piece("trail")
	assert_bool(R63Snow.trim(t) == t).is_true()  # OFF: Run 61's layout, the same dictionary


func test_trail_starts_at_s2a() -> void:
	F2Tunables.set_value(R63Scope.ROW_SNOW, true)
	var t: Dictionary = R63Snow.trim(_piece("trail"))
	var chunks: Array = t.get("chunks", []) as Array
	assert_float(float((chunks[0] as Dictionary).get("x0", 0))).is_equal(5760.0)
	assert_float(float((chunks[chunks.size() - 1] as Dictionary).get("x1", 0))).is_equal(14080.0)  # Run 61's end stays
	assert_float(R63Snow.start_of(t)).is_equal(5760.0)
	assert_float(float(t.get("start_x", 0))).is_equal(5800.0)
	assert_float(float(t.get("start_y", 0))).is_equal(-40.0)
	for c: Variant in t.get("checkpoints", []) as Array:
		assert_float(float((c as Dictionary).get("x", 0))).is_greater_equal(5760.0)
	for s: Variant in t.get("route", []) as Array:
		assert_float(float((s as Dictionary).get("x", 0))).is_greater_equal(5760.0)


func test_ridge_runs_s5a_to_s5j() -> void:
	F2Tunables.set_value(R63Scope.ROW_SNOW, true)
	var r: Dictionary = R63Snow.trim(_piece("ridge"))
	var chunks: Array = r.get("chunks", []) as Array
	assert_float(float((chunks[0] as Dictionary).get("x0", 0))).is_equal(1280.0)
	assert_float(float((chunks[chunks.size() - 1] as Dictionary).get("x1", 0))).is_equal(7680.0)
	var route: Array = r.get("route", []) as Array
	assert_float(float((route[route.size() - 1] as Dictionary).get("x", 0))).is_equal(7672.0)  # the bot's last step is the new door
	assert_float(float(r.get("start_x", 0))).is_equal(1320.0)


func test_thirty_screens() -> void:
	F2Tunables.set_value(R63Scope.ROW_SNOW, true)
	var px: float = 0.0
	for id: String in ["trail", "ridge"]:
		var d: Dictionary = R63Snow.trim(_piece(id))
		var ch: Array = d.get("chunks", []) as Array
		px += float((ch[ch.size() - 1] as Dictionary).get("x1", 0)) - float((ch[0] as Dictionary).get("x0", 0))
	assert_float(px / 640.0).is_equal(23.0)  # + the mountain's 5 stages + the Rib Gate's 2 = 30 (<= 31)


func test_entry_inside_a_cut_lands_at_the_new_start() -> void:
	F2Tunables.set_value(R63Scope.ROW_SNOW, true)
	var t: Dictionary = R63Snow.trim(_piece("trail"))
	assert_vector(R63Snow.entry_ok(t, Vector2(200.0, 320.0))).is_equal(Vector2(5800.0, -40.0))  # JUMP TO > S1 FIR LINE, a checkpoint in s1
	assert_vector(R63Snow.entry_ok(t, Vector2(8970.0, -40.0))).is_equal(Vector2(8970.0, -40.0))  # a kept checkpoint stays
	var r: Dictionary = R63Snow.trim(_piece("ridge"))
	assert_vector(R63Snow.entry_ok(r, Vector2(9640.0, 130.0))).is_equal(Vector2(1320.0, 320.0))  # the exam yard's old entry


## The two Pilgrims first added on s2_a / s2_c (the Fir Line's teaching place is cut) cost the person bot 2 deaths and 11 hits in the trail's first
## room at real damage with K's HP (proofs/r63/w/snow_hits_trail.txt, 03:33): taken out; the trail keeps Run 61's Ram and Wisp there.
func test_no_foe_added_on_the_trail() -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/enemies.json"))
	var adds: Array = (((v as Dictionary).get("_overlay_r61", {}) as Dictionary).get("add", []) as Array)
	for a: Variant in adds:
		assert_bool(String((a as Dictionary).get("id", "")).begins_with("r63_")).is_false()
