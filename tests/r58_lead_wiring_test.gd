extends GdUnitTestSuite
## Run 58 lead (step 0 item 4): the three R58 rows exist in their tabs, OFF; they register at SETUP (Loadout.register_f2, right after
## R57Scope's rows); R58Scope keeps each row in its place: false with every row OFF, true with its row ON outside the finale, false in the
## finale; area(id) answers only for a registered `r58_<id>` row. A place per REAL scene path (Run 54 lesson 5).

const ROWS: Array[StringName] = [&"r58_tutorial", &"r58_boss_std", &"r58_flow"]
## [root script, scene, the place R54Scope / R55Scope must answer]: every path exists today (asserted).
const REAL_SCENES: Array[Array] = [
	["res://rooms/story/training.gd", "res://rooms/story/training.tscn", 3],  # the yard: the tutorial's story slot
	["res://rooms/story/street.gd", "res://rooms/story/street.tscn", 3],
	["res://rooms/forest/forest.gd", "res://rooms/forest/forest.tscn", 3],
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/trail.tscn", 1],
	["res://game/world/wasteland/eye_arena.gd", "res://rooms/boss/wasteland_eye.tscn", 2],
	["res://rooms/enemies/enemy_hall.gd", "res://rooms/enemies/enemy_hall.tscn", 0],
	["res://rooms/finale/finale.gd", "res://rooms/finale/finale.tscn", 4],  # the Hall: no R58 row
	["res://rooms/boss/desire_arena.gd", "res://rooms/boss/desire_arena.tscn", 4],
]


func before_test() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, false)
	R54Scope.force = -1
	R55Scope.force = -1


func after_test() -> void:
	R54Scope.force = -1
	R55Scope.force = -1
	F2Tunables.end_test()


func _all_on() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)


func _any() -> bool:
	return R58Scope.tutorial() or R58Scope.boss_std() or R58Scope.flow()


func _tab_of(id: StringName) -> String:
	for t: String in F2Tunables.tab_names():
		for r: Variant in F2Tunables.rows(t):
			if (r as Dictionary)["id"] == id:
				return t
	return ""


func test_rows_registered_in_their_tabs_off() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	var tabs: Dictionary = {&"r58_tutorial": "WORLD", &"r58_boss_std": Rimefang.TAB, &"r58_flow": "FEEL"}
	var labels: Dictionary = {&"r58_tutorial": "R58 TUTORIAL", &"r58_boss_std": "R58 BOSS STANDARD", &"r58_flow": "R58 FLOW"}
	for id: StringName in ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s registered?" % id).is_true()
		assert_str(_tab_of(id)).override_failure_message("%s's tab" % id).is_equal(String(tabs[id]))
		var r: Dictionary = F2Tunables.row(id)
		assert_str(String(r["label"])).is_equal(String(labels[id]))
		assert_str(String(r["desc"])).override_failure_message("%s's why-OFF text" % id).contains("OFF:")
		assert_bool(bool(r["default"])).override_failure_message("%s's default" % id).is_equal(_dflt(id))
		assert_bool(F2Tunables.get_b(id, not _dflt(id))).override_failure_message("%s's value" % id).is_equal(_dflt(id))
	assert_str(String(F2Tunables.section_of_tab.get(Rimefang.TAB, ""))).is_equal("BOSSES")
	assert_array(R58Scope.ROWS).is_equal(ROWS)


func test_defaults_are_off_at_step_0() -> void:
	# Step 0: every R58 row shipped OFF; the lead flips a default at a build (tools/r58/flip.py), which also edits this case.
	# R58: ON by default since Build 1
	assert_bool(F2Tunables.R58_TUTORIAL_DEFAULT).is_true()
	# R58: ON by default since Build 1 (the Forest-boss walk and the per-tick look passed with it ON)
	assert_bool(F2Tunables.R58_BOSS_STD_DEFAULT).is_true()
	# R58: ON by default since Build 1
	assert_bool(F2Tunables.R58_FLOW_DEFAULT).is_true()
	# The scope keeps each row in its place whatever the default: pinned OFF = false, pinned ON = true outside the finale (both sides pinned).
	for id: StringName in ROWS:
		F2Tunables.set_value(id, false)
	assert_bool(_any()).override_failure_message("every row pinned OFF").is_false()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)
	assert_bool(R58Scope.finale()).override_failure_message("the test boot is not the finale").is_false()
	assert_bool(R58Scope.tutorial() and R58Scope.boss_std() and R58Scope.flow()).override_failure_message("every row pinned ON").is_true()


func test_registration_is_idempotent() -> void:
	F2Tunables.set_value(&"r58_flow", true)
	R58Scope.register_f2()
	R58Scope.register_f2()
	for id: StringName in ROWS:
		var n: int = 0
		for t: String in F2Tunables.tab_names():
			for r: Variant in F2Tunables.rows(t):
				if (r as Dictionary)["id"] == id:
					n += 1
		assert_int(n).override_failure_message("%s rows" % id).is_equal(1)
	assert_bool(F2Tunables.get_b(&"r58_flow", false)).override_failure_message("a second register reset the value").is_true()


func test_registered_at_setup_in_every_entry_path() -> void:
	# Loadout.register_f2() runs in the Loadout autoload's _ready (every entry path: title, BEGIN, JUMP TO, a bare test boot).
	var lo: String = FileAccess.get_file_as_string("res://game/autoload/loadout.gd")
	assert_int(lo.count("R58Scope.register_f2()")).is_equal(1)
	var i_lo: int = lo.find("R58Scope.register_f2()")
	assert_int(lo.rfind("\nfunc ", i_lo)).override_failure_message("inside Loadout.register_f2()").is_equal(lo.rfind("\nfunc register_f2() -> void:", i_lo))
	assert_bool(lo.find("R57Scope.register_f2()") < i_lo).override_failure_message("after R57Scope's rows").is_true()
	assert_bool(lo.rfind("# R58 begin", i_lo) > lo.find("R57Scope.register_f2()")).is_true()
	assert_bool(lo.find("# R58 end", i_lo) > i_lo).is_true()


func test_every_row_off_means_nothing_acts_anywhere() -> void:
	for w: int in [0, 1, 2, 3, 4]:
		R55Scope.force = w
		assert_bool(_any()).override_failure_message("place %d" % w).is_false()


func test_each_row_on_acts_outside_the_finale_alone() -> void:
	var fns: Dictionary = {&"r58_tutorial": R58Scope.tutorial, &"r58_boss_std": R58Scope.boss_std, &"r58_flow": R58Scope.flow}
	for id: StringName in ROWS:
		for other: StringName in ROWS:
			F2Tunables.set_value(other, other == id)
		for w: int in [0, 1, 2, 3]:
			R55Scope.force = w
			for f: StringName in ROWS:
				assert_bool((fns[f] as Callable).call()).override_failure_message("%s ON: %s in place %d" % [id, f, w]).is_equal(f == id)


func test_the_finale_takes_no_r58_row() -> void:
	_all_on()
	R55Scope.force = 4
	assert_bool(R58Scope.finale()).is_true()
	assert_bool(_any()).override_failure_message("an R58 scope acts in the finale").is_false()


func test_area_needs_a_registered_row() -> void:
	R55Scope.force = 1
	assert_bool(R58Scope.area(&"r58t_nowhere")).override_failure_message("an unregistered row").is_false()
	F2Tunables.set_value(&"r58_lt_probe", true)  # a value without a row is still not a row
	assert_bool(R58Scope.area(&"lt_probe")).is_false()
	F2Tunables.add_toggle("WORLD", &"r58_lt_area", "R58 LT AREA", "test only", false)
	assert_bool(R58Scope.area(&"lt_area")).override_failure_message("registered, OFF").is_false()
	F2Tunables.set_value(&"r58_lt_area", true)
	for w: int in [0, 1, 2, 3]:
		R55Scope.force = w
		assert_bool(R58Scope.area(&"lt_area")).override_failure_message("registered, ON, place %d" % w).is_true()
	R55Scope.force = 4
	assert_bool(R58Scope.area(&"lt_area")).override_failure_message("the finale").is_false()


func test_a_place_per_real_scene_path() -> void:
	for row: Array in REAL_SCENES:
		var sp: String = String(row[0])
		var scene: String = String(row[1])
		assert_bool(FileAccess.file_exists(sp)).override_failure_message("no such script: %s" % sp).is_true()
		assert_bool(FileAccess.file_exists(scene)).override_failure_message("no such scene: %s" % scene).is_true()
		assert_str(FileAccess.get_file_as_string(scene)).override_failure_message("%s does not carry %s" % [scene, sp]).contains(sp)
		assert_int(R54Scope.place_of(sp, scene)).override_failure_message("where: %s | %s" % [sp, scene]).is_equal(int(row[2]))
		_all_on()
		R55Scope.force = int(row[2])
		assert_bool(R58Scope.finale()).override_failure_message("finale: %s" % scene).is_equal(int(row[2]) == 4)
		assert_bool(_any()).override_failure_message("R58 scopes in %s" % scene).is_equal(int(row[2]) != 4)


## A row's shipped default (the lead flips it at a build: never assert a literal outside test_defaults_are_off_at_step_0).
static func _dflt(id: StringName) -> bool:
	match id:
		&"r58_tutorial":
			return F2Tunables.R58_TUTORIAL_DEFAULT
		&"r58_boss_std":
			return F2Tunables.R58_BOSS_STD_DEFAULT
		&"r58_flow":
			return F2Tunables.R58_FLOW_DEFAULT
	return false
