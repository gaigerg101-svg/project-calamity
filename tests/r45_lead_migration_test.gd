extends GdUnitTestSuite
## Run 45 lead: MIGRATIONS[7] holds every default Run 45 flips ON (the lead's, one entry per run), so a saved file written before
## Run 45 that still says OFF is switched ON once; and each row's own default is ON now (the owner lanes flipped them).

const FLIPS: Array[StringName] = [&"r45m_attacks", &"r45m_ichor", &"r45b_boss_death", &"r45b_rimefang_new", &"r45b_serpent_new", &"r45w_locks"]


func test_version_7_holds_run_45_flips() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(7)  # Run 46: 8
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(7, {}) as Dictionary
	for id: StringName in FLIPS:
		assert_bool(tbl.has(id)).override_failure_message("MIGRATIONS[7] lacks %s: %s" % [id, tbl]).is_true()
	for id: Variant in tbl.keys():
		var pair: Array = tbl[id] as Array
		assert_int(pair.size()).is_equal(2)
		assert_bool(pair[0] != pair[1]).override_failure_message("%s: old and new default are the same" % [id]).is_true()
