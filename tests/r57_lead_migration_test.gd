extends GdUnitTestSuite
## Run 57 lead: MIGRATIONS[20] (SAVE_VERSION 20) switches every R57 row the lead turned ON once in a saved file written before Run 57; a row
## has its migration exactly when its default is ON (tools/r57/flip.py keeps the two together).

const ROWS: Array[StringName] = [&"r57_boss", &"r57_no_fall", &"r57_moonshot", &"r57_lines"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


static func _default(id: StringName) -> bool:
	match id:
		&"r57_boss":
			return F2Tunables.R57_BOSS_DEFAULT
		&"r57_no_fall":
			return F2Tunables.R57_NO_FALL_DEFAULT
		&"r57_moonshot":
			return F2Tunables.R57_MOONSHOT_DEFAULT
		&"r57_lines":
			return F2Tunables.R57_LINES_DEFAULT
	return false


func test_version_20_holds_exactly_the_rows_turned_on() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(20, {}) as Dictionary
	for id: StringName in ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[20] and %s's default disagree" % id).is_equal(_default(id))
		if tbl.has(id):
			assert_array(tbl[id] as Array).is_equal([false, true])
	if not tbl.is_empty():
		assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(20)


func test_the_registered_rows_start_at_their_defaults() -> void:
	R57Scope.register_f2()
	R57Scope.register_story()
	for id: StringName in ROWS:
		assert_bool(F2Tunables.has(id)).is_true()
		assert_bool(F2Tunables.get_b(id, not _default(id))).is_equal(_default(id))
