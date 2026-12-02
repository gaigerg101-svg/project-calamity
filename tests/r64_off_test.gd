extends GdUnitTestSuite
## Run 64 R (the rows at setup, the OFF proof for lanes K, R, B, H): the two R64 rows exist after setup (Loadout registers them on every entry
## path), each at its decided default (OFF until the lead's flip at 3:05), each on its tab; each R64Scope function is false with every row OFF
## and follows its own row only, both ways; registering twice keeps a value; pinning them OFF moves no R63 row. "Rows OFF = main at Run 64's
## start node for node" is held by every older *_off_test (each pins the two R64 rows OFF: r52_e, r52_w, r53 .. r62, r62_b_den_pan, r63).


func before_test() -> void:
	F2Tunables.clear_for_test()
	R64Scope.register_f2()
	for id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(id, false)


func after_test() -> void:
	for id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(id, false)


func test_rows_registered_at_decided_default() -> void:
	F2Tunables.clear_for_test()
	R64Scope.register_f2()
	assert_int(R64Scope.ROWS.size()).is_equal(2)
	for id: StringName in R64Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered" % id).is_true()
		assert_bool(bool(F2Tunables.row(id).get("default", not _decided(id)))).override_failure_message("%s is not at its decided default (%s)" % [id, _decided(id)]).is_equal(_decided(id))
		var on_tab: bool = false
		for r: Dictionary in F2Tunables.tabs.get(String(R64Scope.TABS[id]), []):
			on_tab = on_tab or r["id"] == id
		assert_bool(on_tab).override_failure_message("%s is not on tab %s" % [id, R64Scope.TABS[id]]).is_true()
	# the flip: the decided default is the R64_*_DEFAULT const (the lead writes it with MIGRATIONS[27]); a flipped row must be in MIGRATIONS[27]
	for id: StringName in R64Scope.ROWS:
		if _decided(id):
			assert_bool(F2Tunables.MIGRATIONS.get(27, {}).has(id)).override_failure_message("%s is ON by default but not in MIGRATIONS[27]" % id).is_true()


## The tabs the brief named: FEEL (as R63 COMBAT) and BOSSES (the SNOW BOSS tab's section, as R63 FOREST + SNOW BOSS).
func test_rows_on_their_tabs() -> void:
	assert_str(String(R64Scope.TABS[R64Scope.ROW_POLISH])).is_equal(String(R63Scope.TABS[R63Scope.ROW_COMBAT]))
	assert_str(String(R64Scope.TABS[R64Scope.ROW_CONTACT])).is_equal(Rimefang.TAB)
	assert_str(String(F2Tunables.section_of_tab.get(Rimefang.TAB, ""))).is_equal("BOSSES")


## Each row's decided default (its const), so this proof holds before and after the lead's flip.
func _decided(id: StringName) -> bool:
	match id:
		R64Scope.ROW_POLISH: return F2Tunables.R64_POLISH_DEFAULT
		R64Scope.ROW_CONTACT: return F2Tunables.R64_CONTACT_DEFAULT
	return false


func test_registered_by_loadout_at_setup() -> void:
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	for id: StringName in R64Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered by Loadout.register_f2 (setup)" % id).is_true()


func test_register_twice_keeps_values() -> void:
	F2Tunables.set_value(R64Scope.ROW_CONTACT, true)
	R64Scope.register_f2()
	assert_bool(R64Scope.contact()).is_true()


## No migration before the flip: an R64 row OFF by default is in no migration.
func test_no_migration_before_the_flip() -> void:
	for v: int in F2Tunables.MIGRATIONS:
		for id: StringName in R64Scope.ROWS:
			if not _decided(id):
				assert_bool((F2Tunables.MIGRATIONS[v] as Dictionary).has(id)).override_failure_message("%s is OFF by default but in MIGRATIONS[%d]" % [id, v]).is_false()


## Each scope function follows its own row only, both ways.
func test_scope_follows_each_row_both_ways() -> void:
	var fns: Array[Callable] = [R64Scope.polish, R64Scope.contact]
	assert_int(fns.size()).is_equal(R64Scope.ROWS.size())
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R64 scope acts with every row OFF").is_false()
	for i: int in R64Scope.ROWS.size():
		F2Tunables.set_value(R64Scope.ROWS[i], true)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s ON: scope %d answers wrong" % [R64Scope.ROWS[i], j]).is_equal(i == j)
		F2Tunables.set_value(R64Scope.ROWS[i], false)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s OFF again: scope %d answers wrong" % [R64Scope.ROWS[i], j]).is_false()


## The rows OFF leave the older rows alone: pinning the two R64 rows OFF changes no value of any R63 row (the defaults they ship with).
func test_off_rows_leave_r63_rows_alone() -> void:
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	var before: Dictionary = {}
	for id: StringName in R63Scope.ROWS:
		before[id] = F2Tunables.get_b(id, false)
	for id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(id, false)
	for id: StringName in R63Scope.ROWS:
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s moved when the R64 rows were pinned OFF" % id).is_equal(bool(before[id]))
