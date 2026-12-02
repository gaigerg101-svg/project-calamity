extends GdUnitTestSuite
## Run 52 lead: MIGRATIONS[15] (SAVE_VERSION 15) switches every R52 row the lead turned ON once in a saved file written before Run 52; every row
## whose default is ON has its migration, and the Forest rows (showcase rule) are not migrated unless their default is ON.

const ROWS: Array[StringName] = [&"r52_rimefang", &"r52_snow_enemies", &"r52_forest_enemies", &"r52_snow_rooms", &"r52_forest_rooms"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


static func _default(id: StringName) -> bool:
	match id:
		&"r52_rimefang":
			return F2Tunables.R52_RIMEFANG_DEFAULT
		&"r52_snow_enemies":
			return F2Tunables.R52_SNOW_ENEMIES_DEFAULT
		&"r52_forest_enemies":
			return F2Tunables.R52_FOREST_ENEMIES_DEFAULT
		&"r52_snow_rooms":
			return F2Tunables.R52_SNOW_ROOMS_DEFAULT
		&"r52_forest_rooms":
			return F2Tunables.R52_FOREST_ROOMS_DEFAULT
	return false


func test_version_15_holds_exactly_the_rows_turned_on() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(15)
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(15, {}) as Dictionary
	for id: StringName in ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[15] and %s's default disagree" % id).is_equal(_default(id) and not (F2Tunables.MIGRATIONS.get(21, {}) as Dictionary).has(id))  # R58: a row ON by default since Run 58 migrates in MIGRATIONS[21]
		if tbl.has(id):
			assert_array(tbl[id] as Array).is_equal([false, true])


func test_the_registered_rows_start_at_their_defaults() -> void:
	F2Tunables.register_r52()
	for id: StringName in ROWS:
		assert_bool(F2Tunables.get_b(id, not _default(id))).is_equal(_default(id))
