extends GdUnitTestSuite
## Run 63 lead (step 0, the OFF proof for lanes K, W, B, H, Z, G, A): the twelve R63 rows exist after setup (Loadout registers them on every
## entry path), each at its decided default (OFF at step 0), each on its tab; each R63Scope function is false with every row OFF and follows
## its own row only, both ways; registering twice keeps a value. At step 0 no game code asks R63Scope, so "rows OFF = main at Run 63's start
## node for node" is held by every older *_off_test (each pins the twelve R63 rows OFF); a lane whose hunk adds nodes adds its place's tree
## dump here.


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()
	for id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(id, false)
	# R64 begin: the two R64 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r64_off_test.gd is their proof
	R64Scope.register_f2()
	for r64_id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(r64_id, false)
	# R64 end


func after_test() -> void:
	for id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(id, false)


func test_rows_registered_off_by_default() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()
	assert_int(R63Scope.ROWS.size()).is_equal(17)  # R63S: twelve + lane S's five (MUSIC > R63 SMOOTH / SONGS, SOUND > R63 SFX / STEPS ALL / AMBIENCE)
	for id: StringName in R63Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered" % id).is_true()
		assert_bool(bool(F2Tunables.row(id).get("default", not _decided(id)))).override_failure_message("%s is not at its decided default (%s)" % [id, _decided(id)]).is_equal(_decided(id))
		var on_tab: bool = false
		for r: Dictionary in F2Tunables.tabs.get(String(R63Scope.TABS[id]), []):
			on_tab = on_tab or r["id"] == id
		assert_bool(on_tab).override_failure_message("%s is not on tab %s" % [id, R63Scope.TABS[id]]).is_true()
	# the flip: the decided default is the R63_*_DEFAULT const (tools/r63/flip.py writes it with MIGRATIONS[26]); a flipped row must be in MIGRATIONS[26]
	for id: StringName in R63Scope.ROWS:
		if _decided(id):
			assert_bool(F2Tunables.MIGRATIONS.get(26, {}).has(id)).override_failure_message("%s is ON by default but not in MIGRATIONS[26]" % id).is_true()


## The tabs the brief named: FEEL, SKILLS, WORLD, STORY, and BOSSES (the SNOW BOSS tab's section, as R62 BOSS ENDS).
func test_rows_on_their_tabs() -> void:
	assert_str(String(R63Scope.TABS[R63Scope.ROW_COMBAT])).is_equal(String(R61Scope.TABS[R61Scope.ROW_FEEL]))
	assert_str(String(R63Scope.TABS[R63Scope.ROW_THREE_WEAPONS])).is_equal("SKILLS")
	for id: StringName in [R63Scope.ROW_YARD, R63Scope.ROW_SNOW, R63Scope.ROW_WASTELAND, R63Scope.ROW_BEACONS, R63Scope.ROW_LIGHT]:
		assert_str(String(R63Scope.TABS[id])).is_equal("WORLD")
	for id: StringName in [R63Scope.ROW_LAST_FIGHT, R63Scope.ROW_GRADES, R63Scope.ROW_PROFILE]:
		assert_str(String(R63Scope.TABS[id])).is_equal("STORY")
	assert_str(String(R63Scope.TABS[R63Scope.ROW_BOSS_FS])).is_equal(Rimefang.TAB)
	assert_str(String(R63Scope.TABS[R63Scope.ROW_BOSS_WH])).is_equal(Rimefang.TAB)
	assert_str(String(F2Tunables.section_of_tab.get(Rimefang.TAB, ""))).is_equal("BOSSES")
	# R63S begin
	for id: StringName in [R63Scope.ROW_SMOOTH, R63Scope.ROW_SONGS]:
		assert_str(String(R63Scope.TABS[id])).is_equal(String(R61Scope.TABS[R61Scope.ROW_SONGS]))
	for id: StringName in [R63Scope.ROW_SFX, R63Scope.ROW_STEPS_ALL, R63Scope.ROW_AMBIENCE]:
		assert_str(String(R63Scope.TABS[id])).is_equal(String(R61Scope.TABS[R61Scope.ROW_SFX]))
	# R63S end


## Each row's decided default (its const), so this proof holds before and after the lead's flip of any subset.
func _decided(id: StringName) -> bool:
	match id:
		R63Scope.ROW_COMBAT: return F2Tunables.R63_COMBAT_DEFAULT
		R63Scope.ROW_THREE_WEAPONS: return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		R63Scope.ROW_YARD: return F2Tunables.R63_YARD_DEFAULT
		R63Scope.ROW_SNOW: return F2Tunables.R63_SNOW_DEFAULT
		R63Scope.ROW_WASTELAND: return F2Tunables.R63_WASTELAND_DEFAULT
		R63Scope.ROW_BEACONS: return F2Tunables.R63_BEACONS_DEFAULT
		R63Scope.ROW_LIGHT: return F2Tunables.R63_LIGHT_DEFAULT
		R63Scope.ROW_BOSS_FS: return F2Tunables.R63_BOSS_FS_DEFAULT
		R63Scope.ROW_BOSS_WH: return F2Tunables.R63_BOSS_WH_DEFAULT
		R63Scope.ROW_LAST_FIGHT: return F2Tunables.R63_LAST_FIGHT_DEFAULT
		R63Scope.ROW_GRADES: return F2Tunables.R63_GRADES_DEFAULT
		R63Scope.ROW_PROFILE: return F2Tunables.R63_PROFILE_DEFAULT
		# R63S begin
		R63Scope.ROW_SMOOTH: return F2Tunables.R63_SMOOTH_DEFAULT
		R63Scope.ROW_SONGS: return F2Tunables.R63_SONGS_DEFAULT
		R63Scope.ROW_SFX: return F2Tunables.R63_SFX_DEFAULT
		R63Scope.ROW_STEPS_ALL: return F2Tunables.R63_STEPS_ALL_DEFAULT
		R63Scope.ROW_AMBIENCE: return F2Tunables.R63_AMBIENCE_DEFAULT
		# R63S end
	return false


func test_registered_by_loadout_at_setup() -> void:
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	for id: StringName in R63Scope.ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered by Loadout.register_f2 (setup)" % id).is_true()


func test_register_twice_keeps_values() -> void:
	F2Tunables.set_value(R63Scope.ROW_GRADES, true)
	R63Scope.register_f2()
	assert_bool(R63Scope.grades()).is_true()


## No migration at step 0: the lead flips later with MIGRATIONS[26]; until then no R63 row is in any migration.
func test_no_migration_before_the_flip() -> void:
	for v: int in F2Tunables.MIGRATIONS:
		for id: StringName in R63Scope.ROWS:
			if not _decided(id):
				assert_bool((F2Tunables.MIGRATIONS[v] as Dictionary).has(id)).override_failure_message("%s is OFF by default but in MIGRATIONS[%d]" % [id, v]).is_false()


## Each scope function follows its own row only, both ways: ON with its row ON (the others OFF), OFF again with it OFF.
func test_scope_follows_each_row_both_ways() -> void:
	var fns: Array[Callable] = [R63Scope.combat, R63Scope.three_weapons, R63Scope.yard, R63Scope.snow, R63Scope.wasteland, R63Scope.beacons,
		R63Scope.light, R63Scope.boss_fs, R63Scope.boss_wh, R63Scope.last_fight, R63Scope.grades, R63Scope.profile,
		R63Scope.smooth, R63Scope.songs, R63Scope.sfx, R63Scope.steps_all, R63Scope.ambience]  # R63S
	assert_int(fns.size()).is_equal(R63Scope.ROWS.size())
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R63 scope acts with every row OFF").is_false()
	for i: int in R63Scope.ROWS.size():
		F2Tunables.set_value(R63Scope.ROWS[i], true)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s ON: scope %d answers wrong" % [R63Scope.ROWS[i], j]).is_equal(i == j)
		F2Tunables.set_value(R63Scope.ROWS[i], false)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s OFF again: scope %d answers wrong" % [R63Scope.ROWS[i], j]).is_false()
	for id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(id, true)
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R63 scope is OFF with every row ON").is_true()


## The rows OFF leave the older rows alone: pinning the twelve R63 rows OFF changes no value of any R62 row (the defaults they ship with).
func test_off_rows_leave_r62_rows_alone() -> void:
	F2Tunables.clear_for_test()
	Loadout.register_f2()
	var before: Dictionary = {}
	for id: StringName in R62Scope.ROWS:
		before[id] = F2Tunables.get_b(id, false)
	for id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(id, false)
	for id: StringName in R62Scope.ROWS:
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s moved when the R63 rows were pinned OFF" % id).is_equal(bool(before[id]))
