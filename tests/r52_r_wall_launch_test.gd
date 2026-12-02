extends GdUnitTestSuite
## Run 52 lane R (item 5, ANSWERS 3): the wall launch is dropped from the den's picks behind F2 SNOW BOSS > R52 RIMEFANG (Run 51 Q: no wall pair in its 160-520 px
## range from any hero spot in the den, so it never played there). With the row ON the den's selector never picks it, in any pool and phase, whatever the context
## says about walls; OFF it is Run 51's selector (the context's has_walls decides).


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
	RimefangR46._r50_cached_key = -1


func after_test() -> void:
	RimefangR46._r50_cached_key = -1
	F2Tunables.end_test()


func _table(on: bool) -> Dictionary:
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, on)
	RimefangR46._r50_cached_key = -1
	return RimefangR46.r50_data(true).duplicate(true)


func _ctx(ph: int, i: int) -> Dictionary:
	return {"phase": ph, "now": 1000 + 400 * i, "dx": 250.0 + 40.0 * (i % 7), "dy": 0.0, "run_px_f": 6.5, "has_walls": true, "span": 1400.0, "high_anchor": true,
			"forced": &"", "chain_prev": &"", "hero_faces": 1, "off_foot": false, "high_dy": 90.0}


func test_the_row_marks_the_wall_launch_dropped() -> void:
	var on: Dictionary = _table(true)
	var off: Dictionary = _table(false)
	assert_bool(bool(((on["moves"] as Dictionary)["wall_launch"] as Dictionary).get("r52_drop", false))).is_true()
	assert_bool(((off["moves"] as Dictionary)["wall_launch"] as Dictionary).has("r52_drop")).is_false()
	# nothing else about the row changes: its tell, strike and recover are the table's
	for k: String in ["tell", "strike_f", "recover_f", "weight", "links"]:
		assert_str(JSON.stringify(((on["moves"] as Dictionary)["wall_launch"] as Dictionary).get(k))).is_equal(JSON.stringify(((off["moves"] as Dictionary)["wall_launch"] as Dictionary).get(k)))


func test_it_fits_in_no_pool_when_on() -> void:
	for on: bool in [false, true]:
		var t: Dictionary = _table(on)
		var sel: R49Selector = R49Selector.new(t["moves"] as Dictionary, 7, t.get("den", {}) as Dictionary)
		for mode: String in ["any", "open", "link", "tag"]:
			sel._c = _ctx(2, 3)
			var p: Dictionary = sel._percepts(&"wall_launch", mode, &"line_pounce", &"area")
			assert_float(float(p["fits"])).override_failure_message("row %s, pool %s" % [str(on), mode]).is_equal(0.0 if on else 1.0)


func test_the_den_never_picks_it_when_on() -> void:
	var seen_off: int = 0
	for on: bool in [false, true]:
		var t: Dictionary = _table(on)
		for seed_v: int in range(1, 9):
			var sel: R49Selector = R49Selector.new(t["moves"] as Dictionary, seed_v, t.get("den", {}) as Dictionary)
			for ph: int in range(1, 4):
				for i: int in 30:
					var id: StringName = sel.pick(_ctx(ph, i))
					if id == &"wall_launch":
						if on:
							fail("seed %d phase %d pick %d: the wall launch was picked with R52 RIMEFANG ON" % [seed_v, ph, i])
							return
						seen_off += 1
					sel.last_id = id if id != R49Selector.WAIT else sel.last_id
	assert_int(seen_off).override_failure_message("with the row OFF the selector must still be able to pick it (the test would pass for nothing)").is_greater(0)
