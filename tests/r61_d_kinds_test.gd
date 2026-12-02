extends GdUnitTestSuite
## Run 61 lane D (N20; WORLD > R61 SNOW): the Snow kinds pressed and redrawn.
## - the placement overlay: "_overlay_r61" over "_overlay" only with the row ON (OFF = "_overlay" exactly); spawns replace by id, drop_add removes a base add.
## - the R61 sheets: each <kind>_r61.json clip's holds sum to the data's ticks (tell_f / active_f), so a drawing never outlives its state.
## - the reach files load only with the row ON (R61SnowKinds.extra_for "" with the row OFF).
## Pins the row on both sides.

const ROW: StringName = &"r61_snow"


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(ROW, false)
	SnowEnemies.reset_overlay_for_test()
	R61SnowKinds._extra_has.clear()


func after_test() -> void:
	SnowEnemies.reset_overlay_for_test()
	R61SnowKinds._extra_has.clear()
	F2Tunables.end_test()


func test_merged_overlay_rules() -> void:
	var base: Dictionary = {"spawns": {"a": {"dx": 5}}, "add": [{"id": "x", "piece": "trail"}, {"id": "y", "piece": "trail"}]}
	var r61: Dictionary = {"spawns": {"a": {"off": true}, "b": {"wake": 9}}, "add": [{"id": "z", "piece": "ridge"}], "drop_add": ["x"]}
	var m: Dictionary = R61SnowKinds.merged_overlay(base, r61)
	assert_bool(bool(((m["spawns"] as Dictionary)["a"] as Dictionary).get("off", false))).is_true()
	assert_int(int(((m["spawns"] as Dictionary)["b"] as Dictionary)["wake"])).is_equal(9)
	var ids: Array = []
	for a: Variant in (m["add"] as Array):
		ids.append(String((a as Dictionary)["id"]))
	assert_array(ids).contains_exactly(["y", "z"])
	assert_int((base["add"] as Array).size()).is_equal(2)  # the base is untouched


func test_overlay_follows_the_row() -> void:
	F2Tunables.set_value(ROW, false)
	var off: Dictionary = SnowEnemies.overlay()
	assert_bool((off.get("spawns", {}) as Dictionary).has("s6_h")).is_false()
	F2Tunables.set_value(ROW, true)
	var on: Dictionary = SnowEnemies.overlay()
	assert_bool(bool(((on.get("spawns", {}) as Dictionary).get("s6_h", {}) as Dictionary).get("off", false))).is_true()
	assert_int((on.get("add", []) as Array).size()).is_greater((off.get("add", []) as Array).size())


func test_sheets_hold_the_data_ticks() -> void:
	var cases: Array = [["tortoise", "snow_tortoise", "snap", "snap_tell", "snap_strike"], ["pilgrim", "snow_pilgrim", "shove", "shove_tell", "shove_strike"]]
	for c: Variant in cases:
		var cc: Array = c as Array
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies_r52/snow/%s/%s_r61.json" % [cc[0], cc[0]])) as Dictionary
		var clips: Dictionary = j["clips"] as Dictionary
		var tell: int = 0
		for h: Variant in ((clips[cc[3]] as Dictionary)["holds"] as Array):
			tell += int(h)
		var strike: int = 0
		for h: Variant in ((clips[cc[4]] as Dictionary)["holds"] as Array):
			strike += int(h)
		var r52: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies_r52/%s.json" % cc[1])) as Dictionary
		var data: Dictionary = IchorEnemy.load_data(StringName(cc[1]))
		var atk: Dictionary = ((data.get("attacks", {}) as Dictionary).get(cc[2], {}) as Dictionary).duplicate()
		atk.merge(((data.get("r45m", {}) as Dictionary).get("attacks", {}) as Dictionary).get(cc[2], {}) as Dictionary, true)
		atk.merge(((r52.get("attacks", {}) as Dictionary).get(cc[2], {}) as Dictionary), true)
		assert_int(tell).override_failure_message(String(cc[0]) + " tell").is_equal(int(atk.get("tell_f", 0)))
		assert_int(strike).override_failure_message(String(cc[0]) + " strike").is_equal(int(atk.get("active_f", 0)))


func test_art_only_with_the_row() -> void:
	var base: String = "res://assets/enemies_r52/snow/tortoise/tortoise"
	F2Tunables.set_value(ROW, false)
	assert_str(R61SnowKinds.extra_for(base)).is_equal("")
	F2Tunables.set_value(ROW, true)
	assert_str(R61SnowKinds.extra_for(base)).is_equal(base + "_r61.json")
