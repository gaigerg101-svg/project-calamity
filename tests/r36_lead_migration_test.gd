extends GdUnitTestSuite
## Run 36 P0 (brief, p0_debt 4): the 12 rows Run 35 added reach a player whose saved F2 file was written by Run 34. New F2 rows need no MIGRATIONS
## entry: a key the file does not hold starts at the row's own default, and the next save writes it with its default (so a later default change
## follows it). The file is a Run 34-shaped one (version 2, Run 34 keys + their defaults, no r35 key) in the OS temp folder: GG's file is never touched.

const R34_KEYS: Dictionary = {"hero_body_new": true, "r34m_dash_charges": true, "r29_pixelfx": true}

var _path: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	_path = OS.get_temp_dir().path_join("calamity_r36_migration_%d.cfg" % Time.get_ticks_usec())


func after_test() -> void:
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.disk_in_headless = false
	F2Tunables.migrations = F2Tunables.MIGRATIONS
	F2Tunables.end_test()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func _write_r34() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("meta", "version", F2Tunables.SAVE_VERSION)
	for k: Variant in R34_KEYS.keys():
		cf.set_value("f2", String(k), R34_KEYS[k])
		cf.set_value("f2_defaults", String(k), R34_KEYS[k])
	assert_int(cf.save(_path)).is_equal(OK)


func _launch() -> void:
	F2Tunables.end_test()
	F2Tunables.save_path = _path
	F2Tunables.disk_in_headless = true
	F2Tunables.migrations = F2Tunables.MIGRATIONS
	R35Combat.register_f2()
	R35Move.register_f2()
	WingFlightFx.register_f2()
	R35Hud.register_f2()


func _r35_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Variant in F2Tunables.tabs.keys():
		for r: Variant in (F2Tunables.tabs[t] as Array):
			var d: Dictionary = r as Dictionary
			if String(d.get("label", "")).begins_with("R35 ") and d.get("kind", &"") == &"toggle":
				out.append(d)
	return out


func test_the_twelve_r35_toggles_and_numbers_start_at_their_defaults_on_a_run34_file() -> void:
	_write_r34()
	_launch()
	var rows: Array[Dictionary] = _r35_rows()
	assert_int(rows.size()).override_failure_message("R35 toggles registered: %d" % rows.size()).is_greater_equal(10)  # Run 45 W: R35 SKILL TREE was one of the 11 (the tree has no row now)
	for r: Dictionary in rows:
		var id: StringName = r["id"]
		assert_bool(F2Tunables.get_b(id, not bool(r["default"]))).override_failure_message("%s did not reach its default" % r["label"]).is_equal(bool(r["default"]))
	assert_float(F2Tunables.get_f(R35Combat.LASER_ROW, -1.0)).is_equal_approx(R35Combat.num("laser_damage_mult", 0.42), 0.001)
	# the Run 34 values are still the player's
	assert_bool(F2Tunables.get_b(&"r29_pixelfx", false)).is_true()


func test_the_next_save_writes_the_new_rows_with_their_defaults() -> void:
	_write_r34()
	_launch()
	F2Tunables.persist = true
	F2Tunables.set_value(R35Combat.HIT_ROW, true)  # any change saves the whole file
	var cf: ConfigFile = ConfigFile.new()
	assert_int(cf.load(_path)).is_equal(OK)
	assert_bool(cf.has_section_key("f2", String(R35Combat.HIT_ROW))).is_true()
	assert_bool(cf.has_section_key("f2_defaults", String(R35Combat.HIT_ROW))).is_true()
	assert_bool(cf.has_section_key("f2", "r29_pixelfx")).is_true()
