extends GdUnitTestSuite
## Run 63 G (G4, STORY > R63 PROFILE pinned ON and OFF in every case; R63 GRADES pinned too). The FINISHED save: the snapshot at the chapter's
## end, CONTINUE written back as the story's town step, NEW GAME clears it and keeps the bests, travel's beats exist for every area, and his
## own save (a COPY of C:/Users/gaige/calamity-saves-backup/r63_start/ in user://tests/) reads exactly as before: no FINISHED, CONTINUE as it was.

const GG_COPY: String = "C:/Users/gaige/calamity-saves-backup/r63_start/"
const T: String = "user://tests/r63g_prof/"

var _chain_path: String = ""
var _results: Dictionary = {}
var _xp: int = 0


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_PROFILE, true)
	F2Tunables.set_value(R63Scope.ROW_GRADES, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(T))
	for f: String in ["chain.cfg", "r63_profile.cfg", "r63_bests.cfg", "r63_grades.cfg"]:
		if FileAccess.file_exists(T + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(T + f))
	_chain_path = Chain.chain_path
	_results = GameState.boss_results.duplicate()
	_xp = Loadout.xp
	Chain.chain_path = T + "chain.cfg"
	R63Profile.profile_path = T + "r63_profile.cfg"
	R63Grades.reset_for_test()
	R63Grades.bests_path = T + "r63_bests.cfg"
	R63Grades.save_path = T + "r63_grades.cfg"
	R63Profile.log.clear()


func after_test() -> void:
	Chain.chain_path = _chain_path
	GameState.boss_results = _results
	Loadout.xp = _xp
	R63Profile.profile_path = "user://r63_profile.cfg"
	R63Profile.continuing = false
	R63Grades.reset_for_test()
	R63Grades.bests_path = "user://r63_bests.cfg"
	R63Grades.save_path = "user://r63_grades.cfg"
	F2Tunables.end_test()


func _finish_a_chapter() -> void:
	R63Grades.sheet("cairnspire")["done"] = true  # an area was played this game (a chain with none writes no FINISHED save)
	Chain.save_checkpoint({"step": "cairnspire", "name": "MORCANT", "class": "sword"})
	Loadout.xp = 777
	GameState.boss_results = {&"forest": &"killed", &"rimefang": &"killed", &"machine": &"killed", &"r59_boss": &"killed"}
	assert_bool(R63Profile.snapshot()).is_true()


func test_a_chain_with_no_area_played_writes_no_finished_save() -> void:
	Chain.save_checkpoint({"step": "cairnspire", "name": "MORCANT", "class": "sword"})
	assert_bool(R63Profile.snapshot()).is_false()  # the gate's chain tests reach Chain.finished() with no sheet: no FINISHED save lights CONTINUE
	assert_bool(R63Profile.finished()).is_false()


func test_the_row_gates_the_finished_save() -> void:
	F2Tunables.set_value(R63Scope.ROW_PROFILE, false)
	assert_bool(R63Profile.snapshot()).is_false()
	assert_bool(FileAccess.file_exists(T + "r63_profile.cfg")).is_false()
	assert_bool(R63Profile.finished()).is_false()
	assert_bool(R63Profile.travel_on()).is_false()
	assert_bool(R63Profile.write_town_checkpoint()).is_false()


func test_the_snapshot_keeps_the_arrival_and_continue_opens_the_town() -> void:
	_finish_a_chapter()
	Chain.clear_checkpoint()  # Chain.finished() right after the hook: CONTINUE had nothing (chain.gd:196)
	assert_bool(Chain.has_checkpoint()).is_false()
	assert_bool(R63Profile.finished()).is_true()
	var cp: Dictionary = R63Profile.snapshot_cp()
	assert_int(int(cp["xp"])).is_equal(777)
	assert_bool(bool(cp["kit_all"])).is_true()
	assert_dict(R63Profile.snapshot_results()).contains_key_value("r59_boss", "killed")
	assert_bool(R63Profile.chapter().has("grade")).is_true()  # the title's line under CONTINUE reads it
	assert_bool(R63Profile.write_town_checkpoint()).is_true()
	var back: Dictionary = Chain.load_checkpoint()
	assert_str(String(back["step"])).is_equal(R60Checkpoint.STEP_STORY)
	assert_str(String(back["story"])).is_equal("town")
	assert_bool(R60Checkpoint.step_known(back)).is_true()
	assert_int(int(back["xp"])).is_equal(777)
	assert_str(String(Chain.r59_load_path().get(&"machine", ""))).is_equal("killed")


func test_new_game_clears_the_finished_save_and_keeps_the_bests() -> void:
	_finish_a_chapter()
	var c: ConfigFile = ConfigFile.new()
	c.set_value("best", "snow", {"score": 5000, "grade": "B", "medal": 1, "time_f": 100})
	c.save(R63Grades.bests_path)
	R63Profile.clear()
	assert_bool(R63Profile.finished()).is_false()
	assert_int(int((R63Grades.bests()["snow"] as Dictionary)["score"])).is_equal(5000)
	R63Grades.begin(get_tree())  # the new game's place names
	assert_int(int((R63Grades.bests()["snow"] as Dictionary)["score"])).is_equal(5000)


func test_a_travel_beat_exists_for_every_area_and_a_refight_for_every_boss() -> void:
	for a: Variant in R62Map.areas():
		var id: String = String((a as Dictionary)["id"])
		if R63Profile.blocked(id, false):
			assert_str(R63Profile.beat_of(id, false)).is_equal("")  # fix 1: NOT YET
		else:
			assert_bool(JumpTo.beat(R63Profile.beat_of(id, false)).is_empty()).is_false()
		if R63Grades.has_boss(id):
			if R63Profile.blocked(id, true):
				assert_str(R63Profile.beat_of(id, true)).is_equal("")
			else:
				assert_bool(JumpTo.beat(R63Profile.beat_of(id, true)).is_empty()).is_false()
	assert_str(R63Profile.beat_of("home", true)).is_equal("")


## Run 63 G fix 1 (the lead 07:00): the Snow's travel and refight are cut for a FINISHED profile (a freeze from the town, 3 of 3 on
## d8e4422d6): no beat, travel() refuses before any scene change, every other area still travels.
func test_the_snow_is_not_yet_and_the_others_still_travel() -> void:
	_finish_a_chapter()
	assert_bool(R63Profile.blocked("snow", false)).is_true()
	assert_bool(R63Profile.blocked("snow", true)).is_true()
	assert_str(R63Profile.beat_of("snow", false)).is_equal("")
	assert_str(R63Profile.beat_of("snow", true)).is_equal("")
	assert_bool(R63Profile.travel(get_tree(), "snow", false)).is_false()
	assert_bool(R63Profile.travel(get_tree(), "snow", true)).is_false()
	for id: String in ["home", "forest", "deep", "wasteland", "cairnspire"]:
		assert_bool(R63Profile.blocked(id, false)).is_false()
		assert_str(R63Profile.beat_of(id, false)).is_not_empty()


func test_a_finished_continue_keeps_this_games_sheets() -> void:
	R63Grades.sheet("snow")["score"] = 1234
	R63Profile.continuing = true
	R63Grades.begin(get_tree())
	assert_int(int(R63Grades.sheet("snow")["score"])).is_equal(1234)
	R63Profile.continuing = false
	R63Grades.begin(get_tree())
	assert_int(int(R63Grades.sheet("snow")["score"])).is_equal(0)


func test_his_save_copy_reads_as_before_on_both_sides() -> void:
	if not DirAccess.dir_exists_absolute(GG_COPY):
		return  # the copy is made at the run's step 0 (a fresh machine has none)
	for f: String in ["chain.cfg"]:
		if FileAccess.file_exists(GG_COPY + f):
			DirAccess.copy_absolute(GG_COPY + f, ProjectSettings.globalize_path(T + f))
	var had: bool = Chain.has_checkpoint()
	for on: bool in [false, true]:
		F2Tunables.set_value(R63Scope.ROW_PROFILE, on)
		F2Tunables.set_value(R63Scope.ROW_GRADES, on)
		assert_bool(R63Profile.finished()).is_false()  # he never finished a chapter with the row: no FINISHED save
		assert_bool(Chain.has_checkpoint()).is_equal(had)  # CONTINUE lit or dim exactly as his file says
		assert_bool(R63Profile.write_town_checkpoint()).is_false()
		assert_bool(R63Grades.bests().is_empty()).is_true()
	assert_bool(FileAccess.file_exists(T + "r63_profile.cfg")).is_false()  # nothing written beside his copy
