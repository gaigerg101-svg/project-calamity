extends GdUnitTestSuite
## Run 44 lead: one MIGRATIONS entry per run, owned by the lead (Run 43 LEARNED 7). Version 6 holds every default Run 44 flips ON,
## so a saved file written before Run 44 that still says OFF is switched ON once (the r8 / r41_a migration tests prove the mechanism).


func test_version_6_holds_run_44_flips() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(6)  # Run 45: version 7 added on top
	var tbl: Dictionary = F2Tunables.MIGRATIONS.get(6, {}) as Dictionary
	assert_bool(tbl.has(&"r44a_living_world")).override_failure_message("MIGRATIONS[6] lacks r44a_living_world: %s" % [tbl]).is_true()
	assert_bool(tbl.has(&"r44a_wl_ground")).override_failure_message("MIGRATIONS[6] lacks r44a_wl_ground: %s" % [tbl]).is_true()
	assert_bool(tbl.has(&"r44d_hard_wasteland")).override_failure_message("MIGRATIONS[6] lacks r44d_hard_wasteland: %s" % [tbl]).is_true()
	for id: Variant in tbl.keys():
		var pair: Array = tbl[id] as Array
		assert_int(pair.size()).is_equal(2)
		assert_bool(pair[0] != pair[1]).override_failure_message("%s: old and new default are the same" % [id]).is_true()
