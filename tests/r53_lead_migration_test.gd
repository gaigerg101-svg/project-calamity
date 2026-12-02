extends GdUnitTestSuite
## Run 53 lead: MIGRATIONS[16] (SAVE_VERSION 16) switches every R53 row the lead turned ON once in a saved file written before Run 53; every row
## whose default is ON has its migration, and the BEGIN rows (showcase rule) are not migrated unless their default is ON.

const ROWS: Array[StringName] = [&"r53_flow", &"r53_flow_begin", &"r53_look", &"r53_look_begin", &"r53_audio", &"r53_world_anim"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


static func _default(id: StringName) -> bool:
	match id:
		&"r53_flow":
			return F2Tunables.R53_FLOW_DEFAULT
		&"r53_flow_begin":
			return F2Tunables.R53_FLOW_BEGIN_DEFAULT
		&"r53_look":
			return F2Tunables.R53_LOOK_DEFAULT
		&"r53_look_begin":
			return F2Tunables.R53_LOOK_BEGIN_DEFAULT
		&"r53_audio":
			return F2Tunables.R53_AUDIO_DEFAULT
		&"r53_world_anim":
			return F2Tunables.R53_WORLD_ANIM_DEFAULT
	return false


func test_version_16_holds_exactly_the_rows_turned_on() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(16, {}) as Dictionary
	for id: StringName in ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[16] and %s's default disagree" % id).is_equal(_default(id) and not (F2Tunables.MIGRATIONS.get(21, {}) as Dictionary).has(id))  # R58: a row ON by default since Run 58 migrates in MIGRATIONS[21]
		if tbl.has(id):
			assert_array(tbl[id] as Array).is_equal([false, true])
	if not tbl.is_empty():
		assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(16)


func test_the_registered_rows_start_at_their_defaults() -> void:
	F2Tunables.register_r53()
	for id: StringName in ROWS:
		assert_bool(F2Tunables.get_b(id, not _default(id))).is_equal(_default(id))
