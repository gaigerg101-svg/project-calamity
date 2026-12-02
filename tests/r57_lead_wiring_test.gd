extends GdUnitTestSuite
## Run 57 lead (step 0 item 7): the three R57 rows exist in their tabs, OFF; they register at SETUP (Loadout.register_f2 beside R42Enemies',
## the top of Story.register_f2); R57Scope keeps each row in its place (no R57 row acts in the finale; wasteland_boss() and moonshot() only in
## the new boss's own arena; ON is harmless until lane W's arena exists). A place per REAL scene path (Run 54 lesson 5).

const ROWS: Array[StringName] = [&"r57_boss", &"r57_no_fall", &"r57_moonshot", &"r57_lines"]
## [root script, scene, the place R54Scope / R55Scope must answer]: every path exists today (asserted).
const REAL_SCENES: Array[Array] = [
	["res://game/world/wasteland/eye_arena.gd", "res://rooms/boss/wasteland_eye.tscn", 2],  # the Eye's arena: the Wasteland
	["res://game/world/wasteland/wasteland_room.gd", "res://rooms/wasteland/place44.tscn", 2],
	["res://rooms/story/street.gd", "res://rooms/story/street.tscn", 3],  # the spar with Seren (the no-fall awakening's place)
	["res://rooms/story/training.gd", "res://rooms/story/training.tscn", 3],
	["res://rooms/story/road.gd", "res://rooms/story/road.tscn", 3],  # the road and the old bridge
	["res://rooms/story/awakening29.gd", "res://rooms/story/awakening29.tscn", 3],  # the fall's awakening (OFF side of R57 NO FALL)
	["res://rooms/forest/forest.gd", "res://rooms/forest/forest.tscn", 3],
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/trail.tscn", 1],
	["res://rooms/enemies/enemy_hall.gd", "res://rooms/enemies/enemy_hall.tscn", 0],
	["res://rooms/finale/finale.gd", "res://rooms/finale/finale.tscn", 4],  # the Hall: no R57 row
	["res://rooms/boss/desire_arena.gd", "res://rooms/boss/desire_arena.tscn", 4],
]


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	R57Scope.register_story()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, false)
	R54Scope.force = -1
	R55Scope.force = -1
	R57Scope.force_arena = -1


func after_test() -> void:
	R54Scope.force = -1
	R55Scope.force = -1
	R57Scope.force_arena = -1
	F2Tunables.end_test()


func _all_on() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)


func _any() -> bool:
	return R57Scope.boss_on() or R57Scope.wasteland_boss() or R57Scope.no_fall() or R57Scope.moonshot()


func _tab_of(id: StringName) -> String:
	for t: String in F2Tunables.tab_names():
		for r: Variant in F2Tunables.rows(t):
			if (r as Dictionary)["id"] == id:
				return t
	return ""


func test_rows_registered_in_their_tabs_off() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	R57Scope.register_story()
	var tabs: Dictionary = {&"r57_boss": Rimefang.TAB, &"r57_no_fall": "STORY", &"r57_moonshot": "WORLD", &"r57_lines": "STORY"}
	var labels: Dictionary = {&"r57_boss": "R57 WASTELAND BOSS", &"r57_no_fall": "R57 NO FALL", &"r57_moonshot": "R57 MOONSHOT", &"r57_lines": "R57 WASTELAND LINES"}
	for id: StringName in ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s registered?" % id).is_true()
		assert_str(_tab_of(id)).override_failure_message("%s's tab" % id).is_equal(String(tabs[id]))
		var r: Dictionary = F2Tunables.row(id)
		assert_str(String(r["label"])).is_equal(String(labels[id]))
		assert_bool(bool(r["default"])).override_failure_message("%s's default" % id).is_equal(_dflt(id))  # the lead flips a default in F2Tunables.R57_*_DEFAULT (tools/r57/flip.py)
		assert_bool(F2Tunables.get_b(id, not _dflt(id))).override_failure_message("%s's value" % id).is_equal(_dflt(id))
	assert_str(String(F2Tunables.section_of_tab.get(Rimefang.TAB, ""))).is_equal("BOSSES")
	assert_array(R57Scope.ROWS).is_equal(ROWS)


func test_registration_is_idempotent() -> void:
	F2Tunables.set_value(&"r57_boss", true)
	R57Scope.register_f2()
	R57Scope.register_f2()
	R57Scope.register_story()
	for id: StringName in ROWS:
		var n: int = 0
		for t: String in F2Tunables.tab_names():
			for r: Variant in F2Tunables.rows(t):
				if (r as Dictionary)["id"] == id:
					n += 1
		assert_int(n).override_failure_message("%s rows" % id).is_equal(1)
	assert_bool(F2Tunables.get_b(&"r57_boss", false)).override_failure_message("a second register reset the value").is_true()


func test_registered_at_setup_in_every_entry_path() -> void:
	# Loadout.register_f2() runs in the Loadout autoload's _ready (every entry path: title, BEGIN, JUMP TO, a bare test boot);
	# Story.register_f2() is the title's setup. Each holds its ONE R57 call inside the R57 markers.
	var lo: String = FileAccess.get_file_as_string("res://game/autoload/loadout.gd")
	var st: String = FileAccess.get_file_as_string("res://game/story/story.gd")
	assert_int(lo.count("R57Scope.register_f2()")).is_equal(1)
	assert_int(st.count("R57Scope.register_story()")).is_equal(1)
	var i_lo: int = lo.find("R57Scope.register_f2()")
	assert_int(lo.rfind("\nfunc ", i_lo)).override_failure_message("inside Loadout.register_f2()").is_equal(lo.rfind("\nfunc register_f2() -> void:", i_lo))
	assert_bool(lo.find("R42Enemies.register_f2()") < i_lo).override_failure_message("after R42Enemies' rows").is_true()
	assert_bool(lo.rfind("# R57 begin", i_lo) > lo.find("R42Enemies.register_f2()")).is_true()
	assert_bool(lo.find("# R57 end", i_lo) > i_lo).is_true()
	var i_st: int = st.find("R57Scope.register_story()")
	var i_fn: int = st.find("static func register_f2() -> void:")
	assert_bool(i_fn >= 0 and i_fn < i_st and st.find("Kit.register_f2()", i_fn) > i_st).override_failure_message("the top of Story.register_f2()").is_true()
	assert_bool(st.rfind("# R57 begin", i_st) > i_fn and st.find("# R57 end", i_st) > i_st).is_true()
	var ti: String = FileAccess.get_file_as_string("res://rooms/showcase/title.gd")
	assert_int(ti.count("Story.register_f2()")).override_failure_message("the title registers the STORY rows").is_greater_equal(1)


func test_every_row_off_means_nothing_acts_anywhere() -> void:
	for w: int in [0, 1, 2, 3, 4]:
		for a: int in [-1, 0, 1]:
			R55Scope.force = w
			R57Scope.force_arena = a
			assert_bool(_any()).override_failure_message("place %d / arena %d" % [w, a]).is_false()


func test_the_finale_takes_no_r57_row() -> void:
	_all_on()
	R55Scope.force = 4
	for a: int in [-1, 0, 1]:
		R57Scope.force_arena = a
		assert_bool(R57Scope.finale()).is_true()
		assert_bool(_any()).override_failure_message("the finale / arena %d" % a).is_false()


func test_boss_on_waits_for_the_arena_scene() -> void:
	var exists: bool = ResourceLoader.exists(R57Scope.BOSS_SCENE)  # false at step 0, true once lane W adds it: both pass
	F2Tunables.set_value(&"r57_boss", true)
	for w: int in [0, 1, 2, 3]:
		R55Scope.force = w
		assert_bool(R57Scope.boss_on()).override_failure_message("boss_on in place %d" % w).is_equal(exists)
	F2Tunables.set_value(&"r57_boss", false)
	R55Scope.force = 2
	assert_bool(R57Scope.boss_on()).is_false()


func test_wasteland_boss_follows_the_arena_flag() -> void:
	var exists: bool = ResourceLoader.exists(R57Scope.BOSS_SCENE)
	_all_on()
	R55Scope.force = 2
	R57Scope.force_arena = 0
	assert_bool(R57Scope.in_arena()).is_false()
	assert_bool(R57Scope.wasteland_boss() or R57Scope.moonshot()).is_false()
	R57Scope.force_arena = 1
	assert_bool(R57Scope.in_arena()).is_true()
	assert_bool(R57Scope.wasteland_boss()).is_equal(exists)
	assert_bool(R57Scope.moonshot()).is_equal(exists)
	F2Tunables.set_value(&"r57_boss", false)  # the boss row OFF: neither the boss's code nor the wreck, whatever the arena says
	assert_bool(R57Scope.wasteland_boss() or R57Scope.moonshot()).is_false()
	F2Tunables.set_value(&"r57_boss", true)
	F2Tunables.set_value(&"r57_moonshot", false)
	assert_bool(R57Scope.moonshot()).is_false()


func test_in_arena_reads_the_tree() -> void:
	var keep: Node = get_tree().current_scene
	get_tree().current_scene = null
	assert_bool(R57Scope.in_arena()).is_false()
	get_tree().current_scene = keep
	assert_bool(R57Scope.in_arena()).is_equal(keep != null and keep.scene_file_path == R57Scope.BOSS_SCENE)
	assert_str(R57Scope.BOSS_SCENE).is_not_equal(R57Scope.EYE_SCENE)  # the Eye's arena is never the new boss's
	assert_str(R57Scope.EYE_SCENE).is_equal(EyeArena.SCENE)


func test_no_fall_is_its_own_row_and_never_the_finale() -> void:
	F2Tunables.set_value(&"r57_no_fall", true)
	for w: int in [0, 1, 2, 3]:
		R55Scope.force = w
		assert_bool(R57Scope.no_fall()).override_failure_message("no_fall in place %d" % w).is_true()
		assert_bool(R57Scope.boss_on() or R57Scope.wasteland_boss() or R57Scope.moonshot()).is_false()
	R55Scope.force = 4
	assert_bool(R57Scope.no_fall()).is_false()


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
		assert_bool(R57Scope.finale()).override_failure_message("finale: %s" % scene).is_equal(int(row[2]) == 4)
		if int(row[2]) == 4:
			assert_bool(_any()).override_failure_message("an R57 scope acts in %s" % scene).is_false()


## A row's shipped default (the lead flips it at a build: never assert a literal).
static func _dflt(id: StringName) -> bool:
	match id:
		&"r57_boss":
			return F2Tunables.R57_BOSS_DEFAULT
		&"r57_no_fall":
			return F2Tunables.R57_NO_FALL_DEFAULT
		&"r57_moonshot":
			return F2Tunables.R57_MOONSHOT_DEFAULT
		&"r57_lines":
			return F2Tunables.R57_LINES_DEFAULT
	return false
