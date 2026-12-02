extends GdUnitTestSuite
## Run 41 (the lead): F2 WORLD > R37 SNOW PASS and R37 SNOW LIFE are ON by default, and GG's saved F2 file gets them (CLAUDE.md: "a new default must reach GG's saved settings").
## F2Tunables.SAVE_VERSION is 3 and MIGRATIONS[3] holds both rows [false, true]: a file written before version 3 that still says OFF (the old default) is switched ON once; a choice made after
## that (a version 3 file saying OFF while its [f2_defaults] says ON) is kept. The files are in the OS temp folder: GG's file is never touched (tests/r8_settings_migration_test.gd is the model).

var _path: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	_path = OS.get_temp_dir().path_join("calamity_r41_migration_%d.cfg" % Time.get_ticks_usec())


func after_test() -> void:
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.disk_in_headless = false
	F2Tunables.migrations = F2Tunables.MIGRATIONS
	F2Tunables.end_test()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func _write(values: Dictionary, version: int, defaults: Dictionary) -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("meta", "version", version)
	for k: Variant in values.keys():
		cf.set_value("f2", String(k), values[k])
	for k: Variant in defaults.keys():
		cf.set_value("f2_defaults", String(k), defaults[k])
	assert_int(cf.save(_path)).is_equal(OK)


func _launch() -> void:
	F2Tunables.end_test()
	F2Tunables.save_path = _path
	F2Tunables.disk_in_headless = true
	F2Tunables.migrations = F2Tunables.MIGRATIONS
	SnowRoom.register_f2()
	SnowPass.register_f2()
	SnowLife.register_f2()


func test_the_table_names_both_rows_for_version_3() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(3)
	var t3: Dictionary = F2Tunables.MIGRATIONS.get(3, {}) as Dictionary
	assert_bool(t3.has(SnowPass.ROW) and t3.has(SnowLife.ROW)).override_failure_message("MIGRATIONS[3]: %s" % t3).is_true()
	assert_array(t3[SnowPass.ROW] as Array).is_equal([false, true])
	assert_array(t3[SnowLife.ROW] as Array).is_equal([false, true])
	assert_bool(SnowLife.DEFAULT_ON).is_true()


func test_a_version_2_file_holding_both_rows_off_gets_them_on_once() -> void:
	_write({SnowPass.ROW: false, SnowLife.ROW: false, &"keep_me": 7.0}, 2, {SnowPass.ROW: false, SnowLife.ROW: false, &"keep_me": 1.0})
	_launch()
	assert_int(F2Tunables.loaded_version).is_equal(2)
	assert_bool(F2Tunables.get_b(SnowPass.ROW, false)).override_failure_message("SNOW PASS stayed OFF in GG's file").is_true()
	assert_bool(F2Tunables.get_b(SnowLife.ROW, false)).override_failure_message("SNOW LIFE stayed OFF in GG's file").is_true()
	assert_float(F2Tunables.get_f(&"keep_me", -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	assert_bool(F2Tunables.migrated.has(SnowPass.ROW) and F2Tunables.migrated.has(SnowLife.ROW)).is_true()


func test_a_version_3_file_where_he_turned_them_off_keeps_them_off() -> void:
	_write({SnowPass.ROW: false, SnowLife.ROW: false}, 3, {SnowPass.ROW: true, SnowLife.ROW: true})
	_launch()
	assert_int(F2Tunables.loaded_version).is_equal(3)
	assert_bool(F2Tunables.get_b(SnowPass.ROW, true)).override_failure_message("GG's own OFF was undone").is_false()
	assert_bool(F2Tunables.get_b(SnowLife.ROW, true)).override_failure_message("GG's own OFF was undone").is_false()


func test_a_missing_file_starts_on() -> void:
	_launch()
	assert_bool(F2Tunables.get_b(SnowPass.ROW, false)).is_true()
	assert_bool(F2Tunables.get_b(SnowLife.ROW, false)).is_true()
