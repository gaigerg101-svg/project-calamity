extends GdUnitTestSuite
## Run 61 lead (step 0, the OFF proof for lanes O, F, B, S, D): the eight R61 rows exist after setup (Loadout registers them on every entry
## path), each at its decided default (OFF at step 0), each on its tab; each R61Scope function is false with every row OFF and follows its own
## row only; registering twice keeps a value. At step 0 no game code asks R61Scope, so "rows OFF = v3-r60-final node for node" is held by
## tests/r60_off_test.gd (every older *_off_test pins the R61 rows OFF); a lane whose hunk adds nodes adds its place's tree dump here.


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	for id: StringName in R61Scope.ROWS:
		F2Tunables.set_value(id, false)
	# R62 begin: the seven R62 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r62_off_test.gd is their proof
	R62Scope.register_f2()
	for r62_id: StringName in R62Scope.ROWS:
		F2Tunables.set_value(r62_id, false)
	# R62 end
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
	for id: StringName in R61Scope.ROWS:
		F2Tunables.set_value(id, false)


func test_rows_registered_off_by_default() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	assert_int(R61Scope.ROWS.size()).is_equal(9)  # Run 61 M: + r61_songs
	for id: StringName in R61Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered" % id).is_true()
		assert_bool(bool(F2Tunables.row(id).get("default", not _decided(id)))).override_failure_message("%s is not at its decided default (%s)" % [id, _decided(id)]).is_equal(_decided(id))
		var on_tab: bool = false
		for r: Dictionary in F2Tunables.tabs.get(String(R61Scope.TABS[id]), []):
			on_tab = on_tab or r["id"] == id
		assert_bool(on_tab).override_failure_message("%s is not on tab %s" % [id, R61Scope.TABS[id]]).is_true()
	# Run 61 flip proof: the decided default is the R61_*_DEFAULT const (flip.py writes it with MIGRATIONS[24]); a flipped row must be in MIGRATIONS[24]
	for id: StringName in R61Scope.ROWS:
		if _decided(id):
			assert_bool(F2Tunables.MIGRATIONS.get(24, {}).has(id)).override_failure_message("%s is ON by default but not in MIGRATIONS[24]" % id).is_true()


# Run 61 flip proof: the step-0 case "every R61 row OFF by default" is retired at the first flip (as r60_off_test's at Run 60's flip):
# test_rows_registered_off_by_default reads each row's decided default from its const and asserts a flipped row is in MIGRATIONS[24].


## Run 61 flip proof: each row's decided default (its const), so this proof holds before and after the lead's flip of any subset.
func _decided(id: StringName) -> bool:
	match id:
		R61Scope.ROW_YARD: return F2Tunables.R61_YARD_DEFAULT
		R61Scope.ROW_MENU: return F2Tunables.R61_MENU_DEFAULT
		R61Scope.ROW_DEATH: return F2Tunables.R61_DEATH_DEFAULT
		R61Scope.ROW_FEEL: return F2Tunables.R61_FEEL_DEFAULT
		R61Scope.ROW_NO_CHOICE: return F2Tunables.R61_NO_CHOICE_DEFAULT
		R61Scope.ROW_ROUTE: return F2Tunables.R61_ROUTE_DEFAULT
		R61Scope.ROW_SNOW: return F2Tunables.R61_SNOW_DEFAULT
		R61Scope.ROW_SFX: return F2Tunables.R61_SFX_DEFAULT
		R61Scope.ROW_SONGS: return F2Tunables.R61_SONGS_DEFAULT
	return false


func test_registered_by_loadout_at_setup() -> void:
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	for id: StringName in R61Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered by Loadout.register_f2 (setup)" % id).is_true()


func test_register_twice_keeps_values() -> void:
	F2Tunables.set_value(R61Scope.ROW_SFX, true)
	R61Scope.register_f2()
	assert_bool(R61Scope.sfx()).is_true()


func test_scope_follows_each_row_only() -> void:
	var fns: Array[Callable] = [R61Scope.yard, R61Scope.menu, R61Scope.death, R61Scope.feel, R61Scope.no_choice, R61Scope.route, R61Scope.snow, R61Scope.sfx, R61Scope.songs]
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R61 scope acts with every row OFF").is_false()
	for i: int in R61Scope.ROWS.size():
		F2Tunables.set_value(R61Scope.ROWS[i], true)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s ON: scope %d answers wrong" % [R61Scope.ROWS[i], j]).is_equal(i == j)
		F2Tunables.set_value(R61Scope.ROWS[i], false)
