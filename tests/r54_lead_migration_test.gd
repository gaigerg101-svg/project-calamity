extends GdUnitTestSuite
## Run 54 lead: MIGRATIONS[17] (SAVE_VERSION 17) switches every R54 row the lead turned ON once in a saved file written before Run 54; a row
## has its migration exactly when its default is ON; R54 MOVE ASSISTS (GG's feel) and R54 BEGIN PARTS (the showcase) are never migrated.

const ROWS: Array[StringName] = [&"r54_fixes", &"r54_move_fixes", &"r54_move_assists", &"r54_gameplay", &"r54_boss_fixes", &"r54_boss_polish", &"r54_ui", &"r54_begin", &"r54_enemies"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


static func _default(id: StringName) -> bool:
	match id:
		&"r54_fixes":
			return F2Tunables.R54_FIXES_DEFAULT
		&"r54_move_fixes":
			return F2Tunables.R54_MOVE_FIXES_DEFAULT
		&"r54_move_assists":
			return F2Tunables.R54_MOVE_ASSISTS_DEFAULT
		&"r54_gameplay":
			return F2Tunables.R54_GAMEPLAY_DEFAULT
		&"r54_boss_fixes":
			return F2Tunables.R54_BOSS_FIXES_DEFAULT
		&"r54_boss_polish":
			return F2Tunables.R54_BOSS_POLISH_DEFAULT
		&"r54_ui":
			return F2Tunables.R54_UI_DEFAULT
		&"r54_begin":
			return F2Tunables.R54_BEGIN_DEFAULT
		&"r54_enemies":
			return F2Tunables.R54_ENEMIES_DEFAULT
	return false


func test_version_17_holds_exactly_the_rows_turned_on() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(17, {}) as Dictionary
	for id: StringName in ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[17] and %s's default disagree" % id).is_equal(_default(id) and not (F2Tunables.MIGRATIONS.get(21, {}) as Dictionary).has(id))  # R58: a row ON by default since Run 58 migrates in MIGRATIONS[21]
		if tbl.has(id):
			assert_array(tbl[id] as Array).is_equal([false, true])
	if not tbl.is_empty():
		assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(17)
	assert_bool(F2Tunables.R54_MOVE_ASSISTS_DEFAULT).is_false()  # GG's feel: he turns the assists on himself
	assert_bool(F2Tunables.R54_BEGIN_DEFAULT).is_true()  # R58: ON by default since Run 58 (was: the showcase route)


func test_the_registered_rows_start_at_their_defaults() -> void:
	F2Tunables.register_r54()
	for id: StringName in ROWS:
		assert_bool(F2Tunables.get_b(id, not _default(id))).is_equal(_default(id))
