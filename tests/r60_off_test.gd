extends GdUnitTestSuite
## Run 60 lead (step 0, the OFF proof for lanes O, B, D, F, S, M): the six R60 rows exist after setup (Loadout registers them on every entry
## path), each OFF by default, each on its tab; each R60Scope function is false with every row OFF and follows its own row only; registering
## twice keeps a value. At step 0 no game code asks R60Scope, so "rows OFF = v3-r59-final node for node" is held by tests/r59_off_test.gd
## (every older *_off_test pins the R60 rows OFF); a lane whose hunk adds nodes adds its place's tree dump here.


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)
	# R61 begin: the eight R61 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r61_off_test.gd is their proof
	R61Scope.register_f2()
	for r61_id: StringName in R61Scope.ROWS:
		F2Tunables.set_value(r61_id, false)
	# R61 end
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
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)


func test_rows_registered_off_by_default() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	assert_int(R60Scope.ROWS.size()).is_equal(6)
	for id: StringName in R60Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered" % id).is_true()
		assert_bool(bool(F2Tunables.row(id).get("default", not _decided(id)))).override_failure_message("%s is not at its decided default (%s)" % [id, _decided(id)]).is_equal(_decided(id))
		var on_tab: bool = false
		for r: Dictionary in F2Tunables.tabs.get(String(R60Scope.TABS[id]), []):
			on_tab = on_tab or r["id"] == id
		assert_bool(on_tab).override_failure_message("%s is not on tab %s" % [id, R60Scope.TABS[id]]).is_true()
	# Run 60 flip proof: the decided default is the R60_*_DEFAULT const (flip.py writes it with MIGRATIONS[23]); a flipped row must be in MIGRATIONS[23]
	for id: StringName in R60Scope.ROWS:
		if _decided(id):
			assert_bool(F2Tunables.MIGRATIONS.get(23, {}).has(id)).override_failure_message("%s is ON by default but not in MIGRATIONS[23]" % id).is_true()


## Run 60 flip proof: each row's decided default (its const), so this proof holds before and after the lead's flip of any subset.
func _decided(id: StringName) -> bool:
	match id:
		R60Scope.ROW_OPENING: return F2Tunables.R60_OPENING_DEFAULT
		R60Scope.ROW_FRAME: return F2Tunables.R60_FRAME_DEFAULT
		R60Scope.ROW_CHECKPOINTS: return F2Tunables.R60_CHECKPOINTS_DEFAULT
		R60Scope.ROW_UPGRADES: return F2Tunables.R60_UPGRADES_DEFAULT
		R60Scope.ROW_SFX: return F2Tunables.R60_SFX_DEFAULT
		R60Scope.ROW_MUSIC: return F2Tunables.R60_MUSIC_DEFAULT
	return false


func test_registered_by_loadout_at_setup() -> void:
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	for id: StringName in R60Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered by Loadout.register_f2 (setup)" % id).is_true()


func test_register_twice_keeps_values() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	R60Scope.register_f2()
	assert_bool(R60Scope.sfx()).is_true()


func test_scope_follows_each_row_only() -> void:
	var fns: Array[Callable] = [R60Scope.opening, R60Scope.frame, R60Scope.checkpoints, R60Scope.upgrades, R60Scope.sfx, R60Scope.music]
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R60 scope acts with every row OFF").is_false()
	for i: int in R60Scope.ROWS.size():
		F2Tunables.set_value(R60Scope.ROWS[i], true)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s ON: scope %d answers wrong" % [R60Scope.ROWS[i], j]).is_equal(i == j)
		F2Tunables.set_value(R60Scope.ROWS[i], false)
