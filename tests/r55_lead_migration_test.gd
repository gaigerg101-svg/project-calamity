extends GdUnitTestSuite
## Run 55 lead: MIGRATIONS[18] (SAVE_VERSION 18) switches every R55 row the lead turned ON once in a saved file written before Run 55; a row
## has its migration exactly when its default is ON; R55 WORLD ART (painted scenery waits for GG's word) and R55 BEGIN PARTS (the showcase) are
## never migrated.

const ROWS: Array[StringName] = [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


static func _default(id: StringName) -> bool:
	match id:
		&"r55_attack_sets":
			return F2Tunables.R55_ATTACK_SETS_DEFAULT
		&"r55_enemy_anim":
			return F2Tunables.R55_ENEMY_ANIM_DEFAULT
		&"r55_new_enemies":
			return F2Tunables.R55_NEW_ENEMIES_DEFAULT
		&"r55_world_art":
			return F2Tunables.R55_WORLD_ART_DEFAULT
		&"r55_begin":
			return F2Tunables.R55_BEGIN_DEFAULT
	return false


func test_version_18_holds_exactly_the_rows_turned_on() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(18, {}) as Dictionary
	for id: StringName in ROWS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[18] and %s's default disagree" % id).is_equal(_default(id) and not (F2Tunables.MIGRATIONS.get(21, {}) as Dictionary).has(id))  # R58: a row ON by default since Run 58 migrates in MIGRATIONS[21]
		if tbl.has(id):
			assert_array(tbl[id] as Array).is_equal([false, true])
	if not tbl.is_empty():
		assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(18)
	assert_bool(F2Tunables.R55_WORLD_ART_DEFAULT).is_true()  # R58: ON by default since Run 58 (was: painted scenery: GG turns it on himself (an APPROVE row))
	assert_bool(F2Tunables.R55_BEGIN_DEFAULT).is_true()  # R58: ON by default since Run 58 (was: the showcase route)


func test_the_registered_rows_start_at_their_defaults() -> void:
	F2Tunables.register_r55()
	for id: StringName in ROWS:
		assert_bool(F2Tunables.get_b(id, not _default(id))).is_equal(_default(id))
