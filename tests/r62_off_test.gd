extends GdUnitTestSuite
## Run 62 lead (step 0, the OFF proof for lanes T, M, D, F, B): the seven R62 rows exist after setup (Loadout registers them on every entry
## path), each at its decided default (OFF at step 0), each on its tab; each R62Scope function is false with every row OFF and follows its own
## row only, both ways; registering twice keeps a value. At step 0 no game code asks R62Scope, so "rows OFF = v3-r61-final node for node" is
## held by tests/r61_off_test.gd (every older *_off_test pins the R62 rows OFF); a lane whose hunk adds nodes adds its place's tree dump here.


func before_test() -> void:
	F2Tunables.clear_for_test()
	R62Scope.register_f2()
	for id: StringName in R62Scope.ROWS:
		F2Tunables.set_value(id, false)
	# R63 begin: the twelve R63 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r63_off_test.gd is their proof
	R63Scope.register_f2()
	for r63_id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(r63_id, false)
	# R63 end
	# R64 begin: the two R64 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r64_off_test.gd is their proof
	R64Scope.register_f2()
	for r64_id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(r64_id, false)
	# R64 end


func after_test() -> void:
	for id: StringName in R62Scope.ROWS:
		F2Tunables.set_value(id, false)


func test_rows_registered_off_by_default() -> void:
	F2Tunables.clear_for_test()
	R62Scope.register_f2()
	assert_int(R62Scope.ROWS.size()).is_equal(7)
	for id: StringName in R62Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered" % id).is_true()
		assert_bool(bool(F2Tunables.row(id).get("default", not _decided(id)))).override_failure_message("%s is not at its decided default (%s)" % [id, _decided(id)]).is_equal(_decided(id))
		var on_tab: bool = false
		for r: Dictionary in F2Tunables.tabs.get(String(R62Scope.TABS[id]), []):
			on_tab = on_tab or r["id"] == id
		assert_bool(on_tab).override_failure_message("%s is not on tab %s" % [id, R62Scope.TABS[id]]).is_true()
	# the flip: the decided default is the R62_*_DEFAULT const (tools/r62/flip.py writes it with MIGRATIONS[25]); a flipped row must be in MIGRATIONS[25]
	for id: StringName in R62Scope.ROWS:
		if _decided(id):
			assert_bool(F2Tunables.MIGRATIONS.get(25, {}).has(id)).override_failure_message("%s is ON by default but not in MIGRATIONS[25]" % id).is_true()


## The tabs the brief named: STORY, WORLD, the tab of R59 TITLE / R59 PATH (the brief's "UI"), and BOSSES (the SNOW BOSS tab's section).
func test_rows_on_their_tabs() -> void:
	assert_str(String(R62Scope.TABS[R62Scope.ROW_NO_DIALOGUE])).is_equal("STORY")
	assert_str(String(R62Scope.TABS[R62Scope.ROW_TITLES])).is_equal("WORLD")
	assert_str(String(R62Scope.TABS[R62Scope.ROW_MAP])).is_equal(R59Scope.UI_TAB)
	assert_str(String(R62Scope.TABS[R62Scope.ROW_CONCISE])).is_equal(R59Scope.UI_TAB)
	assert_str(String(R62Scope.TABS[R62Scope.ROW_BOSS_ENDS])).is_equal(Rimefang.TAB)
	assert_str(String(R62Scope.TABS[R62Scope.ROW_DASH_KEY])).is_equal(String(R61Scope.TABS[R61Scope.ROW_FEEL]))
	assert_str(String(R62Scope.TABS[R62Scope.ROW_SLING])).is_equal(String(R61Scope.TABS[R61Scope.ROW_FEEL]))
	assert_str(String(F2Tunables.section_of_tab.get(Rimefang.TAB, ""))).is_equal("BOSSES")


# Run 62 flip proof: the step-0 case "every R62 row OFF by default" is retired at the flip (as r61_off_test's at Run 61's flip):
# test_rows_registered_off_by_default reads each row's decided default from its const and asserts a flipped row is in MIGRATIONS[25].


## Each row's decided default (its const), so this proof holds before and after the lead's flip of any subset.
func _decided(id: StringName) -> bool:
	match id:
		R62Scope.ROW_NO_DIALOGUE: return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		R62Scope.ROW_TITLES: return F2Tunables.R62_TITLES_DEFAULT
		R62Scope.ROW_MAP: return F2Tunables.R62_MAP_DEFAULT
		R62Scope.ROW_CONCISE: return F2Tunables.R62_CONCISE_DEFAULT
		R62Scope.ROW_BOSS_ENDS: return F2Tunables.R62_BOSS_ENDS_DEFAULT
		R62Scope.ROW_DASH_KEY: return F2Tunables.R62_DASH_KEY_DEFAULT
		R62Scope.ROW_SLING: return F2Tunables.R62_SLING_DEFAULT
	return false


func test_registered_by_loadout_at_setup() -> void:
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	for id: StringName in R62Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered by Loadout.register_f2 (setup)" % id).is_true()


func test_register_twice_keeps_values() -> void:
	F2Tunables.set_value(R62Scope.ROW_MAP, true)
	R62Scope.register_f2()
	assert_bool(R62Scope.map()).is_true()


## Each scope function follows its own row only, both ways: ON with its row ON (the others OFF), OFF again with it OFF.
func test_scope_follows_each_row_both_ways() -> void:
	var fns: Array[Callable] = [R62Scope.no_dialogue, R62Scope.titles, R62Scope.map, R62Scope.concise, R62Scope.boss_ends, R62Scope.dash_key, R62Scope.sling]
	assert_int(fns.size()).is_equal(R62Scope.ROWS.size())
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R62 scope acts with every row OFF").is_false()
	for i: int in R62Scope.ROWS.size():
		F2Tunables.set_value(R62Scope.ROWS[i], true)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s ON: scope %d answers wrong" % [R62Scope.ROWS[i], j]).is_equal(i == j)
		F2Tunables.set_value(R62Scope.ROWS[i], false)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s OFF again: scope %d answers wrong" % [R62Scope.ROWS[i], j]).is_false()
	# every row ON at once: every scope answers true
	for id: StringName in R62Scope.ROWS:
		F2Tunables.set_value(id, true)
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R62 scope is OFF with every row ON").is_true()
