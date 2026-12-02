extends GdUnitTestSuite
## Run 56 lead: MIGRATIONS[19] (SAVE_VERSION 19) switches every R56 row the lead turned ON once in a saved file written before Run 56; a row
## has its migration exactly when its default is ON (tools/r56/flip.py keeps the two together).

const ROWS: Array[StringName] = [&"r56_tutorial", &"r56_ghost", &"r56_recap", &"r56_backgrounds", &"r56_anim", &"r56_assets"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


static func _default(id: StringName) -> bool:
	match id:
		&"r56_tutorial":
			return F2Tunables.R56_TUTORIAL_DEFAULT
		&"r56_ghost":
			return F2Tunables.R56_GHOST_DEFAULT
		&"r56_recap":
			return F2Tunables.R56_RECAP_DEFAULT
		&"r56_backgrounds":
			return F2Tunables.R56_BACKGROUNDS_DEFAULT
		&"r56_anim":
			return F2Tunables.R56_ANIM_DEFAULT
		&"r56_assets":
			return F2Tunables.R56_ASSETS_DEFAULT
	return false


func test_version_19_holds_exactly_the_rows_turned_on() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(19, {}) as Dictionary
	for id: StringName in ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[19] and %s's default disagree" % id).is_equal(_default(id))
		if tbl.has(id):
			assert_array(tbl[id] as Array).is_equal([false, true])
	if not tbl.is_empty():
		assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(19)


func test_the_registered_rows_start_at_their_defaults() -> void:
	F2Tunables.register_r56()
	for id: StringName in ROWS:
		if F2Tunables.has(id):  # the two unbuilt rows (ghost, recap) are not registered
			assert_bool(F2Tunables.get_b(id, not _default(id))).is_equal(_default(id))
	assert_bool(F2Tunables.R56_GHOST_DEFAULT or F2Tunables.R56_RECAP_DEFAULT).override_failure_message("an unbuilt row may never default ON").is_false()
