extends GdUnitTestSuite
## Run 35 lane U, item 7 (brief: "Every session writes user://playtest/<date_time>.json ... minutes per beat, each death with its room and killer, each time he stood still > 10 s with the place,
## the weapon picked, where the session ended"): the log object, its file, and the Esc > SAVE LOG item. Tests write only under user://tests/ (`PlaytestLog.dir`).

var _log: PlaytestLog = null


func before_test() -> void:
	# R58F begin
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)  # Run 58 F: SAVE LOG stands in Run 57's player menu here; tests/r58_f_flow_test.gd holds FEEL > R58 FLOW's ON side (test mode only)
	# R58F end
	PlaytestLog.dir = "user://tests/playtest/"
	PlaytestLog.force = true
	PlaytestLog.reset_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	JumpTo.data()  # load data/test/jumps.json
	_log = PlaytestLog.new()
	add_child(_log)
	_r60_pin_rows()  # Run 60 flip proof
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	_r60_unpin_rows()  # Run 60 flip proof
	if is_instance_valid(_log):
		_log.free()
	_log = null
	# R58F begin
	F2Tunables.end_test()
	# R58F end
	var d: DirAccess = DirAccess.open(PlaytestLog.dir)  # the test's own folder (user://tests/playtest/): no files left behind
	if d != null:
		for f: String in d.get_files():
			d.remove(f)
	PlaytestLog.instance = null
	PlaytestLog.force = false
	PlaytestLog.dir = "user://playtest/"
	Loadout.reset_to_defaults()


func _read(path: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v as Dictionary if v is Dictionary else {}


func test_a_a_session_writes_its_file_with_the_agreed_fields() -> void:
	assert_str(_log.path).starts_with("user://tests/playtest/")
	assert_str(_log.path).ends_with(".json")
	assert_bool(FileAccess.file_exists(_log.path)).is_true()
	var d: Dictionary = _read(_log.path)
	for k: String in ["version", "started", "build", "weapon", "beats", "deaths", "stills", "end", "play_seconds"]:
		assert_bool(d.has(k)).override_failure_message("no field %s" % k).is_true()
	assert_int(int(d["version"])).is_equal(1)
	assert_str(String(d["weapon"])).is_equal(String(Loadout.weapon))


func test_b_minutes_per_beat_add_up_from_unpaused_ticks() -> void:
	_log.note_beat("home")
	for i: int in 120:
		_log.step(Vector2(i * 10, 0), false)  # moving: never still
	_log.note_beat("town")
	for i: int in 60:
		_log.step(Vector2(i * 10, 0), false)
	var snap: Dictionary = _log.snapshot()
	var by_id: Dictionary = {}
	for b: Variant in (snap["beats"] as Array):
		by_id[String((b as Dictionary)["id"])] = float((b as Dictionary)["minutes"])
	assert_float(float(snap["play_seconds"])).is_equal_approx(3.0, 0.1)
	var total: float = 0.0
	for id: Variant in by_id:
		total += float(by_id[id])
	assert_float(total * 60.0).override_failure_message("beats %s" % [by_id]).is_equal_approx(3.0, 0.1)


func test_c_standing_still_over_ten_seconds_is_logged_once_with_the_place_and_a_cutscene_is_not() -> void:
	var at: Vector2 = Vector2(500.0, 40.0)
	for i: int in 400:
		_log.step(at, true)  # his input is taken (a cutscene, a held unlock): never counted
	assert_int((_log.data["stills"] as Array).size()).is_equal(0)
	for i: int in 700:
		_log.step(at + Vector2(float(i % 2), 0.0), false)  # a pixel of jitter is still standing
	var stills: Array = _log.data["stills"] as Array
	assert_int(stills.size()).override_failure_message("stills: %s" % [stills]).is_equal(1)
	var s0: Dictionary = stills[0] as Dictionary
	assert_float(float(s0["seconds"])).is_greater_equal(10.0)
	assert_bool(s0.has("room") and s0.has("beat") and s0.has("x") and s0.has("y")).is_true()
	_log.step(at + Vector2(40.0, 0.0), false)  # he moves: the next stop can be logged again
	for i: int in 700:
		_log.step(at + Vector2(40.0, 0.0), false)
	assert_int((_log.data["stills"] as Array).size()).is_equal(2)


func test_d_a_death_has_its_room_and_the_last_thing_that_hit_him() -> void:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var foe: Node2D = Node2D.new()
	foe.name = "Mawroot"
	add_child(foe)
	_log._on_hit(foe, hero, Vector2.ZERO, 1)
	_log.record_death(Vector2(1234.0, 56.0))
	var d0: Dictionary = (_log.data["deaths"] as Array)[0] as Dictionary
	assert_str(String(d0["killer"])).is_equal("Mawroot")
	assert_int(int(d0["x"])).is_equal(1234)
	assert_bool(d0.has("room") and d0.has("beat") and d0.has("t")).is_true()
	_log.record_death(Vector2(10.0, 0.0))  # no hit seen since: honest about it
	assert_str(String(((_log.data["deaths"] as Array)[1] as Dictionary)["killer"])).is_equal("unknown")
	_log._on_hazard(Vector2.ZERO, 1)
	_log.record_death(Vector2.ZERO)
	assert_str(String(((_log.data["deaths"] as Array)[2] as Dictionary)["killer"])).is_equal("hazard")
	var saved: Dictionary = _read(_log.path)  # a death saves at once
	assert_int((saved["deaths"] as Array).size()).is_equal(3)
	foe.free()
	MoveKit.drop(hero)


func test_e_forest_beats_come_from_the_hero_s_x_and_other_rooms_by_name() -> void:
	assert_str(PlaytestLog.beat_at("forest", 100.0)).is_equal("forest_edge")
	assert_str(PlaytestLog.beat_at("forest", 1400.0)).is_equal("forest_shrine")
	assert_str(PlaytestLog.beat_at("forest", 1500.0)).override_failure_message("Run 45 W: the Gold Bloom beat starts at x 1500 (data/test/jumps.json forest_bloom)").is_equal("forest_bloom")
	assert_str(PlaytestLog.beat_at("home28", 100.0)).is_equal("home28")


func test_f_save_log_is_an_esc_item_only_while_a_log_is_being_written() -> void:
	PlaytestLog.force = false
	PlaytestLog.instance = null
	var pm: PauseMenu = PauseMenu.new()
	add_child(pm)
	assert_bool(pm.item_ids().has(PauseMenu.SAVELOG_ITEM)).is_false()  # headless / tests: the six items stay six
	PlaytestLog.force = true
	PlaytestLog.instance = _log
	var ids: Array[StringName] = pm.item_ids()
	assert_bool(ids.has(PauseMenu.SAVELOG_ITEM)).is_true()
	assert_int(ids.find(PauseMenu.SAVELOG_ITEM)).is_equal(ids.find(&"quit") - 1)
	assert_int(HintTable.word_count(PauseMenu.ITEM_NAMES[PauseMenu.SAVELOG_ITEM])).is_less_equal(2)
	pm.free()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_frame"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
	return false
