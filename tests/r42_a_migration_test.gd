extends GdUnitTestSuite
## Run 42 A (the lead 12:25, the Wasteland ON): F2 WORLD > R41 WASTELAND REBUILT, R41 WASTELAND PASS, R42 ARRIVALS and R42 NEW ASSETS are ON by default and GG's saved F2 file gets them (CLAUDE.md: "a new default must reach
## GG's saved settings"). F2Tunables.SAVE_VERSION is 4 and MIGRATIONS[4] holds the four rows [false, true]: a file written before version 4 that still says OFF is switched ON once; a choice made after that (a
## version 4 file saying OFF while its [f2_defaults] says ON) is kept; R43 CLIMB-OUT SNOW (T1 redone) is in MIGRATIONS[5] (Run 43: ON), not in 4. The files are in the OS temp folder (tests/r41_a_migration_test.gd is the model).

const ROWS: Array[StringName] = [&"r41b_wasteland_rebuilt", &"r41b_wasteland_pass", &"r42a_arrivals", &"r42a_new_assets"]
var _path: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	_path = OS.get_temp_dir().path_join("calamity_r42_migration_%d.cfg" % Time.get_ticks_usec())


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
	WastelandRoom.register_f2()


func test_the_table_names_the_four_rows_for_version_4_and_t1_for_version_5() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(4)
	var t4: Dictionary = F2Tunables.MIGRATIONS.get(4, {}) as Dictionary
	for r: StringName in ROWS:
		assert_bool(t4.has(r)).override_failure_message("MIGRATIONS[4] lacks %s: %s" % [r, t4]).is_true()
		assert_array(t4[r] as Array).is_equal([false, true])
	assert_bool(t4.has(WastelandRoom.T1_ROW)).override_failure_message("T1 has its own entry in version 5, not 4").is_false()
	var t5: Dictionary = F2Tunables.MIGRATIONS.get(5, {}) as Dictionary  # Run 43: the redone climb-out is ON
	assert_array(t5.get(WastelandRoom.T1_ROW, []) as Array).is_equal([false, true])


func test_a_version_3_file_holding_the_rows_off_gets_them_on_once_and_t1_too_since_version_5() -> void:
	var vals: Dictionary = {&"keep_me": 7.0}
	var defs: Dictionary = {&"keep_me": 1.0}
	for r: StringName in ROWS:
		vals[r] = false
		defs[r] = false
	vals[WastelandRoom.T1_ROW] = false
	defs[WastelandRoom.T1_ROW] = false
	_write(vals, 3, defs)
	_launch()
	assert_int(F2Tunables.loaded_version).is_equal(3)
	for r: StringName in ROWS:
		assert_bool(F2Tunables.get_b(r, false)).override_failure_message("%s stayed OFF in GG's file" % r).is_true()
	assert_bool(F2Tunables.get_b(WastelandRoom.T1_ROW, false)).override_failure_message("T1 stayed OFF in GG's file").is_true()
	assert_float(F2Tunables.get_f(&"keep_me", -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)


func test_a_choice_made_after_the_migration_is_kept() -> void:
	var vals: Dictionary = {}
	var defs: Dictionary = {}
	for r: StringName in ROWS:
		vals[r] = false  # he turned it off by hand ...
		defs[r] = true  # ... on a version 4 file whose defaults already said ON
	_write(vals, 4, defs)
	_launch()
	for r: StringName in ROWS:
		assert_bool(F2Tunables.get_b(r, true)).override_failure_message("%s: his choice was overwritten" % r).is_false()


## Run 43 (T1 redone, ON): a version-4 file that holds the old default (OFF) gets the new one once; a version-5 file where he turned it off by hand keeps his choice.
func test_t1_comes_on_once_for_a_version_4_file_and_his_choice_after_that_is_kept() -> void:
	_write({WastelandRoom.T1_ROW: false}, 4, {WastelandRoom.T1_ROW: false})
	_launch()
	assert_int(F2Tunables.loaded_version).is_equal(4)
	assert_bool(F2Tunables.get_b(WastelandRoom.T1_ROW, false)).override_failure_message("T1 stayed OFF in a version 4 file").is_true()
	_write({WastelandRoom.T1_ROW: false}, 5, {WastelandRoom.T1_ROW: true})
	_launch()
	assert_bool(F2Tunables.get_b(WastelandRoom.T1_ROW, true)).override_failure_message("his version 5 choice was overwritten").is_false()
