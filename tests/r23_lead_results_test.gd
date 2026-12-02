extends GdUnitTestSuite
## Run 23 lead: the Trials results card keeps a BEST time (a whole run) and the most kills in user://trials_best.cfg; a beaten line is lit
## ("NEW BEST"), an unbeaten one shows the kept best. Tests use a temp path, never GG's folder.

const TMP: String = "user://tests/r23_trials_best.cfg"


func before_test() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	TrialsResults.best_path = TMP


func after_test() -> void:
	TrialsResults.best_path = TrialsResults.BEST_PATH
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))


func _run(time_s: float, kills: int, rooms: int = -1) -> Dictionary:
	return {"kills": kills, "ichor": 100, "deaths": 0, "time_s": time_s, "rooms": Trials.room_count() if rooms < 0 else rooms, "level_start": 1, "level": 1}


func _row(rows: Array[Array], label: String) -> Array:
	for r: Array in rows:
		if String(r[0]) == label:
			return r
	return []


func test_the_default_path_is_its_own_file_not_a_save() -> void:
	assert_str(TrialsResults.BEST_PATH).is_equal("user://trials_best.cfg")


func test_a_first_run_is_saved_and_lit() -> void:
	var b: Dictionary = TrialsResults.record_best(_run(99.0, 40), TMP)
	assert_bool(bool(b["time_beaten"])).is_true()
	assert_bool(bool(b["kills_beaten"])).is_true()
	var cfg: ConfigFile = ConfigFile.new()
	assert_int(cfg.load(TMP)).is_equal(OK)
	assert_int(int(cfg.get_value("best", "time_s", -1))).is_equal(99)
	assert_int(int(cfg.get_value("best", "kills", -1))).is_equal(40)
	var rows: Array[Array] = TrialsResults.build_rows(_run(99.0, 40), b)
	assert_str(String(_row(rows, "TIME")[2])).is_equal("NEW BEST")
	assert_str(String(_row(rows, "KILLS")[2])).is_equal("NEW BEST")


func test_a_slower_run_keeps_the_best_and_shows_it() -> void:
	var _b0: Dictionary = TrialsResults.record_best(_run(99.0, 40), TMP)
	var b: Dictionary = TrialsResults.record_best(_run(130.0, 30), TMP)
	assert_bool(bool(b["time_beaten"])).is_false()
	assert_bool(bool(b["kills_beaten"])).is_false()
	var rows: Array[Array] = TrialsResults.build_rows(_run(130.0, 30), b)
	assert_str(String(_row(rows, "TIME")[2])).is_equal("BEST  1:39")
	assert_str(String(_row(rows, "KILLS")[2])).is_equal("BEST  40")
	var cfg: ConfigFile = ConfigFile.new()
	assert_int(cfg.load(TMP)).is_equal(OK)
	assert_int(int(cfg.get_value("best", "time_s", -1))).is_equal(99)  # loaded back unchanged


func test_a_faster_run_beats_the_time_and_says_what_it_was() -> void:
	var _b0: Dictionary = TrialsResults.record_best(_run(99.0, 40), TMP)
	var b: Dictionary = TrialsResults.record_best(_run(80.0, 45), TMP)
	assert_bool(bool(b["time_beaten"])).is_true()
	assert_bool(bool(b["kills_beaten"])).is_true()
	var rows: Array[Array] = TrialsResults.build_rows(_run(80.0, 45), b)
	assert_str(String(_row(rows, "TIME")[2])).is_equal("NEW BEST  (WAS 1:39)")
	assert_str(String(_row(rows, "KILLS")[2])).is_equal("NEW BEST  (WAS 40)")
	var cfg: ConfigFile = ConfigFile.new()
	assert_int(cfg.load(TMP)).is_equal(OK)
	assert_int(int(cfg.get_value("best", "time_s", -1))).is_equal(80)
	assert_int(int(cfg.get_value("best", "kills", -1))).is_equal(45)


func test_an_unfinished_run_never_sets_the_time() -> void:
	var b: Dictionary = TrialsResults.record_best(_run(20.0, 5, 1), TMP)
	assert_bool(bool(b["time_beaten"])).is_false()
	assert_bool(bool(b["kills_beaten"])).is_true()


func test_the_header_sits_inside_the_frame() -> void:
	# the old card drew "THE TRIALS" at the panel's own left edge, across its border
	var src: String = FileAccess.get_file_as_string("res://rooms/trials/results.gd")
	assert_bool(src.contains("UiStyle.header(self, Vector2(r.position.x + 20.0")).is_true()
	assert_bool(TrialsResults.PANEL.end.y <= 360.0).is_true()
