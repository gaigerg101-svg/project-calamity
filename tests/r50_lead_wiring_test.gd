extends GdUnitTestSuite
## Run 50 lead (step 0 item 7, REDTEAM 4-5): the three R50 rows exist OFF; the R50 data overlay follows the rows (and comes back when they go
## OFF); a move kind R46Moves does not know reaches R50Moves (lane N's file).

const TMP: String = "user://tests/r50_lead_overlay.json"
var _old_path: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	for id: StringName in [F2Tunables.R50_TELEGRAPHS, F2Tunables.R50_FRAMES, F2Tunables.R50_NEW_ATTACKS]:
		F2Tunables.set_value(id, false)  # every test below starts with the R50 rows OFF (defaults may be ON)
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)  # Run 51 lead: the R51 overlay off too
	R50Moves.calls.clear()
	_old_path = RimefangR46.r50_data_path
	DirAccess.make_dir_recursive_absolute("user://tests")


func after_test() -> void:
	RimefangR46.r50_data_path = _old_path
	RimefangR46._r50_cached_key = -1
	R50Moves.calls.clear()
	F2Tunables.end_test()


func test_rows_registered_at_their_defaults() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.register_r50()
	assert_bool(F2Tunables.get_b(F2Tunables.R50_TELEGRAPHS, not F2Tunables.R50_TELEGRAPHS_DEFAULT)).is_equal(F2Tunables.R50_TELEGRAPHS_DEFAULT)
	assert_bool(F2Tunables.get_b(F2Tunables.R50_FRAMES, not F2Tunables.R50_FRAMES_DEFAULT)).is_equal(F2Tunables.R50_FRAMES_DEFAULT)
	assert_bool(F2Tunables.get_b(F2Tunables.R50_NEW_ATTACKS, not F2Tunables.R50_NEW_ATTACKS_DEFAULT)).is_equal(F2Tunables.R50_NEW_ATTACKS_DEFAULT)
	for id: StringName in [F2Tunables.R50_TELEGRAPHS, F2Tunables.R50_FRAMES, F2Tunables.R50_NEW_ATTACKS]:
		F2Tunables.set_value(id, false)
	F2Tunables.set_value(F2Tunables.R51_STRINGS, false)  # Run 51 lead: bit 16 (R51 STRINGS) may default ON
	R63Scope.register_f2()  # Run 63 flip proof: R63 FOREST + SNOW BOSS (ON since the flip) adds bit 64; this case reads the Run 50 rows' key: pinned OFF, value only
	F2Tunables.set_value(R63Scope.ROW_BOSS_FS, false)
	assert_int(RimefangR46.r50_key()).is_equal(0)


func test_overlay_follows_the_row() -> void:
	var f: FileAccess = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify({"floors": {"tell_learned": 99}, "_note": "x"}))
	f.close()
	RimefangR46.r50_data_path = TMP
	var before: int = int((RimefangR46.r46_data()["floors"] as Dictionary).get("tell_learned", -1))
	assert_int(before).is_not_equal(99)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	assert_int(int((RimefangR46.r46_data()["floors"] as Dictionary)["tell_learned"])).is_equal(99)
	assert_int(int((RimefangR46.r49_data()["floors"] as Dictionary)["tell_learned"])).is_equal(99)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, false)
	assert_int(int((RimefangR46.r46_data()["floors"] as Dictionary)["tell_learned"])).is_equal(before)


func test_unknown_kind_reaches_r50_moves() -> void:
	var m: R46Moves = R46Moves.new(null)
	var cur: Dictionary = {"row": {"kind": "zz_lead_probe"}}
	assert_bool(m.position_tick(cur, 0)).is_true()
	assert_bool(m.strike_tick(cur, 0)).is_true()
	assert_array(R50Moves.calls).contains(["position_tick:zz_lead_probe", "strike_tick:zz_lead_probe"])
	assert_bool(R50Moves.owns("pounce")).is_false()
