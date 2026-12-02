extends GdUnitTestSuite
## Run 08 B2 (the Run 07 grapple bug, progress.md 11:55: GG's saved GRAPPLE PRESET = BALANCED hid a new default). The F2 file
## (F2Tunables) pins every row's value, so new defaults must still reach GG:
##   * an old file (no version) holding an OLD default gets the NEW default (MIGRATIONS table);
##   * an old file holding a value GG changed himself keeps it;
##   * a file written since Run 08 carries the defaults it was saved with: an untouched value follows a changed default on
##     its own, a changed one stays;
##   * a current file with current defaults is read back exactly and not rewritten;
##   * a missing or broken file gives the defaults.
## Every file here lives in the OS temp folder: GG's user://f2_tunables.cfg is never read or written.

const NUM: StringName = &"r8_probe_number"
const TOG: StringName = &"r8_probe_toggle"
const KEEP: StringName = &"r8_probe_kept"

var _path: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	_path = OS.get_temp_dir().path_join("calamity_r8_migration_%d.cfg" % Time.get_ticks_usec())


func after_test() -> void:
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.disk_in_headless = false
	F2Tunables.end_test()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


## A file as an older build wrote it. `version` < 0: no [meta] at all (before Run 08). `defaults` empty: no [f2_defaults].
func _write(values: Dictionary, version: int, defaults: Dictionary = {}) -> void:
	var cf: ConfigFile = ConfigFile.new()
	if version >= 0:
		cf.set_value("meta", "version", version)
	for k: Variant in values.keys():
		cf.set_value("f2", String(k), values[k])
	for k: Variant in defaults.keys():
		cf.set_value("f2_defaults", String(k), defaults[k])
	assert_int(cf.save(_path)).is_equal(OK)


## The next launch: everything forgotten, this test's file read, the rows registered with TODAY's defaults.
func _launch(table: Dictionary = {}, num_default: float = 5.0, tog_default: bool = false) -> void:
	F2Tunables.end_test()
	F2Tunables.save_path = _path
	F2Tunables.disk_in_headless = true
	F2Tunables.migrations = table
	F2Tunables.add_number("R8", NUM, "PROBE NUMBER", "probe", 0.0, 10.0, 1.0, num_default)
	F2Tunables.add_toggle("R8", TOG, "PROBE TOGGLE", "probe", tog_default)
	F2Tunables.add_number("R8", KEEP, "PROBE KEPT", "probe", 0.0, 10.0, 1.0, 1.0)


func test_never_touches_ggs_file() -> void:
	_launch()
	assert_str(F2Tunables.save_path).is_not_equal(F2Tunables.SAVE_PATH)
	assert_bool(F2Tunables.save_path.begins_with("user://")).is_false()


func test_old_file_holding_an_old_default_gets_the_new_default() -> void:
	# before Run 08 (no version): the number was saved at its old default 2, the toggle at its old default true
	_write({NUM: 2.0, TOG: true, KEEP: 7.0}, -1)
	_launch({1: {NUM: [2.0, 5.0], TOG: [true, false]}})
	assert_int(F2Tunables.loaded_version).is_equal(0)
	assert_float(F2Tunables.get_f(NUM, -1.0)).override_failure_message("old default 2 kept: %s" % F2Tunables.value(NUM)).is_equal(5.0)
	assert_bool(F2Tunables.get_b(TOG, true)).override_failure_message("old default ON kept").is_false()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("a row with no table entry changed").is_equal(7.0)
	assert_bool(F2Tunables.migrated.has(NUM) and F2Tunables.migrated.has(TOG)).is_true()


func test_old_file_holding_a_value_gg_changed_keeps_it() -> void:
	_write({NUM: 3.0, TOG: false}, -1)  # GG set 3 (old default 2) and switched the toggle OFF (old default ON)
	_launch({1: {NUM: [2.0, 5.0], TOG: [true, false]}}, 5.0, true)
	assert_float(F2Tunables.get_f(NUM, -1.0)).is_equal(3.0)
	assert_bool(F2Tunables.get_b(TOG, true)).override_failure_message("GG's OFF lost").is_false()
	assert_bool(F2Tunables.migrated.is_empty()).override_failure_message("migrated: %s" % F2Tunables.migrated).is_true()


func test_saved_defaults_move_untouched_values_and_keep_changed_ones() -> void:
	# written by Run 08 when the number's default was 2 and the toggle's ON; GG had changed only KEEP (default 1 -> 9)
	_write({NUM: 2.0, TOG: true, KEEP: 9.0}, F2Tunables.SAVE_VERSION, {NUM: 2.0, TOG: true, KEEP: 1.0})
	_launch({}, 5.0, false)  # today the defaults are 5 and OFF; no table entry needed
	assert_float(F2Tunables.get_f(NUM, -1.0)).override_failure_message("untouched value did not follow the new default").is_equal(5.0)
	assert_bool(F2Tunables.get_b(TOG, true)).is_false()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("GG's own 9 lost").is_equal(9.0)
	# a scene reload re-adds the rows: GG's choice made after the launch stays
	F2Tunables.set_value(NUM, 2.0)
	F2Tunables.add_number("R8", NUM, "PROBE NUMBER", "probe", 0.0, 10.0, 1.0, 5.0)
	assert_float(F2Tunables.get_f(NUM, -1.0)).override_failure_message("re-adding a row undid GG's change").is_equal(2.0)


func test_current_file_is_read_back_exactly_and_not_rewritten() -> void:
	_write({NUM: 4.0, TOG: true, KEEP: 1.0}, F2Tunables.SAVE_VERSION, {NUM: 5.0, TOG: false, KEEP: 1.0})
	var before: String = FileAccess.get_file_as_string(_path)
	_launch({1: {NUM: [4.0, 6.0]}})  # a table for older files must not touch a current one
	assert_int(F2Tunables.loaded_version).is_equal(F2Tunables.SAVE_VERSION)
	assert_float(F2Tunables.get_f(NUM, -1.0)).is_equal(4.0)
	assert_bool(F2Tunables.get_b(TOG, false)).is_true()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).is_equal(1.0)
	assert_bool(F2Tunables.migrated.is_empty()).override_failure_message("migrated: %s" % F2Tunables.migrated).is_true()
	assert_str(FileAccess.get_file_as_string(_path)).override_failure_message("loading rewrote the file").is_equal(before)


func test_missing_file_gives_the_defaults() -> void:
	_launch()
	assert_int(F2Tunables.loaded_version).is_equal(-1)
	assert_float(F2Tunables.get_f(NUM, -1.0)).is_equal(5.0)
	assert_bool(F2Tunables.get_b(TOG, true)).is_false()
	assert_bool(FileAccess.file_exists(_path)).override_failure_message("loading created a file").is_false()


func test_broken_file_gives_the_defaults() -> void:
	var f: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	f.store_string("[f2\nr8_probe_number = = (( not a config file")
	f.close()
	_launch()
	assert_int(F2Tunables.loaded_version).is_equal(-1)
	assert_float(F2Tunables.get_f(NUM, -1.0)).is_equal(5.0)
	assert_bool(F2Tunables.get_b(TOG, true)).is_false()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).is_equal(1.0)


func test_saving_writes_the_version_and_each_rows_default() -> void:
	_launch()
	F2Tunables.persist = true
	F2Tunables.set_value(NUM, 8.0)
	var cf: ConfigFile = ConfigFile.new()
	assert_int(cf.load(_path)).is_equal(OK)
	assert_int(int(cf.get_value("meta", "version", -1))).is_equal(F2Tunables.SAVE_VERSION)
	assert_float(float(cf.get_value("f2", String(NUM), -1.0))).is_equal(8.0)
	assert_float(float(cf.get_value("f2_defaults", String(NUM), -1.0))).is_equal(5.0)
	assert_bool(bool(cf.get_value("f2_defaults", String(TOG), true))).is_false()
	# and the next launch, with the number's default changed to 6: GG's 8 stays, the untouched KEEP follows a new default 3
	F2Tunables.end_test()
	F2Tunables.save_path = _path
	F2Tunables.disk_in_headless = true
	F2Tunables.add_number("R8", NUM, "PROBE NUMBER", "probe", 0.0, 10.0, 1.0, 6.0)
	F2Tunables.add_number("R8", KEEP, "PROBE KEPT", "probe", 0.0, 10.0, 1.0, 3.0)
	assert_float(F2Tunables.get_f(NUM, -1.0)).is_equal(8.0)
	assert_float(F2Tunables.get_f(KEEP, -1.0)).is_equal(3.0)


func test_the_real_table_is_well_formed() -> void:
	for v: Variant in F2Tunables.MIGRATIONS.keys():
		assert_bool(v is int and int(v) >= 1 and int(v) <= F2Tunables.SAVE_VERSION).override_failure_message("bad version %s" % v).is_true()
		var table: Dictionary = F2Tunables.MIGRATIONS[v]
		for id: Variant in table.keys():
			var pair: Variant = table[id]
			assert_bool(pair is Array and (pair as Array).size() == 2).override_failure_message("%s: %s" % [id, pair]).is_true()


## Run 16 D (GG: "Aura: remove it from the body entirely. Keep only an eye aura"): GG's file holds every old AURA row (he may have turned the
## aura on, picked a Run 14 style or a Run 13 look by hand). Those rows are retired: nothing registers them, so no saved value can bring the body
## aura back. The eye trail lives on NEW rows, so it starts at its own defaults (ON, length x1, sheen 2), and his other values are kept.
func test_run_16_saved_aura_rows_cannot_bring_the_body_aura_back() -> void:
	var old: Dictionary = {&"r12d_aura": true, &"r13d_aura_smoke": true, &"r14c_aura_style": 1.0, &"r15c_aura_look": 1.0, &"r15c_aura_sheen": 4.0, KEEP: 7.0}
	_write(old, F2Tunables.SAVE_VERSION, {&"r12d_aura": true, &"r13d_aura_smoke": true, &"r14c_aura_style": 0.0, &"r15c_aura_look": 0.0, &"r15c_aura_sheen": 2.0, KEEP: 1.0})
	_launch(F2Tunables.MIGRATIONS)
	EyeTrail.register_f2()
	for id: StringName in [&"r12d_aura", &"r13d_aura_smoke", &"r14c_aura_style", &"r15c_aura_look", &"r15c_aura_sheen"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is still an F2 row" % id).is_false()
	assert_bool(EyeTrail.on()).is_true()
	assert_int(EyeTrail.sheen()).is_equal(2)
	assert_float(F2Tunables.get_f(EyeTrail.LEN_ROW, -1.0)).is_equal(1.0)
	assert_float(F2Tunables.get_f(KEEP, -1.0)).is_equal(7.0)


## Run 16 C: the Hall's camera framing (0.4). The old row BOSS FRAMING was registered at 0.0 by the screen-sized Chamber and at 0.3 by the Ledge,
## so GG's file can hold 0.0 against a recorded default of 0.3: that reads as his own choice and is kept. The Hall's weight lives on a NEW row,
## so that saved value cannot hide it, and his old row keeps its value.
func test_run_16_hall_framing_reaches_a_file_with_an_old_boss_framing() -> void:
	_write({&"camera_boss_weight": 0.0, KEEP: 7.0}, F2Tunables.SAVE_VERSION, {&"camera_boss_weight": 0.3, KEEP: 1.0})
	_launch(F2Tunables.MIGRATIONS)
	PixelCamera.register_hall_row()
	F2Tunables.add_number(PixelCamera.BOSS_TAB, &"camera_boss_weight", "BOSS FRAMING", "probe", 0.0, 0.8, 0.05, 0.3)
	assert_float(F2Tunables.get_f(PixelCamera.HALL_ROW, -1.0)).override_failure_message("the saved BOSS FRAMING hid the Hall's framing").is_equal(PixelCamera.HALL_WEIGHT)
	assert_float(F2Tunables.get_f(&"camera_boss_weight", -1.0)).override_failure_message("GG's own BOSS FRAMING lost").is_equal(0.0)
	assert_float(F2Tunables.get_f(KEEP, -1.0)).is_equal(7.0)


## Run 16 C s3: GLOW LOOK's default went from 1 (smooth) to 4 (stepped rings with dithered borders). A file that still holds the old default
## gets the new look; a look GG picked himself stays.
func test_run_16_glow_look_reaches_a_file_that_held_the_old_default() -> void:
	_write({PostGrade.LOOK_ROW: 1.0, KEEP: 7.0}, F2Tunables.SAVE_VERSION, {PostGrade.LOOK_ROW: 1.0, KEEP: 1.0})
	_launch(F2Tunables.MIGRATIONS)
	F2Tunables.add_number("LIGHT", PostGrade.LOOK_ROW, "GLOW LOOK", "probe", 1.0, 4.0, 1.0, PostGrade.LOOK_DEFAULT)
	assert_float(F2Tunables.get_f(PostGrade.LOOK_ROW, -1.0)).override_failure_message("a file with the old smooth glow keeps it: the new default did not reach it").is_equal(PostGrade.LOOK_DEFAULT)
	assert_float(F2Tunables.get_f(KEEP, -1.0)).is_equal(7.0)
	_write({PostGrade.LOOK_ROW: 2.0}, F2Tunables.SAVE_VERSION, {PostGrade.LOOK_ROW: 1.0})
	_launch(F2Tunables.MIGRATIONS)
	F2Tunables.add_number("LIGHT", PostGrade.LOOK_ROW, "GLOW LOOK", "probe", 1.0, 4.0, 1.0, PostGrade.LOOK_DEFAULT)
	assert_float(F2Tunables.get_f(PostGrade.LOOK_ROW, -1.0)).override_failure_message("GG's own GLOW LOOK lost").is_equal(2.0)


## Run 13 (version 2): GG's file of 10 Nov kept BOW SLOW and BEAM ROOT on, with their [f2_defaults] saying OFF, so they read as his own choice. Version 2 forces them
## OFF once; a file written since version 2 keeps whatever it says.
func test_version_2_turns_the_run_05_slow_switches_off_once() -> void:
	var slow: StringName = &"r5c_bow_slow"
	var root: StringName = &"r5c_beam_root"
	_write({slow: true, root: true, KEEP: 7.0}, 1, {slow: false, root: false, KEEP: 1.0})
	_launch(F2Tunables.MIGRATIONS)
	F2Tunables.add_toggle("R8", slow, "BOW SLOW", "probe", false)
	F2Tunables.add_toggle("R8", root, "BEAM ROOT", "probe", false)
	assert_int(F2Tunables.loaded_version).is_equal(1)
	assert_bool(F2Tunables.get_b(slow, true)).override_failure_message("bow slow kept ON").is_false()
	assert_bool(F2Tunables.get_b(root, true)).override_failure_message("beam root kept ON").is_false()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	assert_bool(F2Tunables.migrated.has(slow) and F2Tunables.migrated.has(root)).is_true()
	# switched ON again after the migration (a version 2 file): kept
	_write({slow: true}, 2, {slow: false})
	_launch(F2Tunables.MIGRATIONS)
	F2Tunables.add_toggle("R8", slow, "BOW SLOW", "probe", false)
	assert_bool(F2Tunables.get_b(slow, false)).override_failure_message("a choice made after version 2 was undone").is_true()


# R58 begin
## Run 58 (version 21): the seven old BEGIN / showcase rows are ON by default since Run 58. A version 20 file holds them OFF (their old default): each is switched
## ON once by MIGRATIONS[21] (read before any row registers: the table alone does it); a version 21 file that holds one OFF keeps it (GG's own choice).
const R58_OLD_ROWS: Array[StringName] = [&"r55_world_art", &"r26c_yard_sky", &"r52_forest_enemies", &"r55_begin", &"r52_forest_rooms", &"r54_begin", &"r53_flow_begin"]


func test_version_21_turns_the_seven_old_rows_on_once() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(21)
	var vals: Dictionary = {KEEP: 7.0}
	var defs: Dictionary = {KEEP: 1.0}
	for id: StringName in R58_OLD_ROWS:
		vals[id] = false
		defs[id] = false
	_write(vals, 20, defs)
	_launch(F2Tunables.MIGRATIONS)
	assert_int(F2Tunables.loaded_version).is_equal(20)
	for id: StringName in R58_OLD_ROWS:
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s kept OFF from a version 20 file" % id).is_true()
		assert_bool(F2Tunables.migrated.has(id)).override_failure_message("%s not migrated" % id).is_true()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	# switched OFF again after the migration (a version 21 file): kept
	_write({&"r55_world_art": false}, 21, {&"r55_world_art": true})
	_launch(F2Tunables.MIGRATIONS)
	assert_bool(F2Tunables.get_b(&"r55_world_art", true)).override_failure_message("a choice made after version 21 was undone").is_false()
# R58 end


# R59 begin
## Run 59 (version 22): the R59 rows the lead turned ON (MIGRATIONS[22], read from the table so a later flip needs no edit here). A version 21 file holds
## them OFF (their old default): each is switched ON once; a version 22 file that holds one OFF keeps it (GG's own choice).
func test_version_22_turns_the_r59_rows_on_once() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(22)
	assert_bool(F2Tunables.MIGRATIONS.has(22)).override_failure_message("MIGRATIONS[22] missing").is_true()
	var table: Dictionary = F2Tunables.MIGRATIONS[22]
	assert_bool(table.has(&"r59_talk_key") and table.has(&"r59_fades") and table.has(&"r59_tutorial") and table.has(&"r59_title") and table.has(&"r59_path") and not table.has(&"r59_final_boss")).override_failure_message("MIGRATIONS[22] = %s" % [table]).is_true()
	var vals: Dictionary = {KEEP: 7.0}
	var defs: Dictionary = {KEEP: 1.0}
	for id: Variant in table.keys():
		assert_str(str(table[id])).override_failure_message("%s is not [false, true]" % id).is_equal(str([false, true]))
		vals[id] = false
		defs[id] = false
	_write(vals, 21, defs)
	_launch(F2Tunables.MIGRATIONS)
	assert_int(F2Tunables.loaded_version).is_equal(21)
	for id: Variant in table.keys():
		assert_bool(F2Tunables.get_b(StringName(str(id)), false)).override_failure_message("%s kept OFF from a version 21 file" % id).is_true()
		assert_bool(F2Tunables.migrated.has(id)).override_failure_message("%s not migrated" % id).is_true()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	# switched OFF again after the migration (a version 22 file): kept
	_write({&"r59_talk_key": false}, 22, {&"r59_talk_key": true})
	_launch(F2Tunables.MIGRATIONS)
	assert_bool(F2Tunables.get_b(&"r59_talk_key", true)).override_failure_message("a choice made after version 22 was undone").is_false()
# R59 end


# R60 begin
## Run 60 (version 23, the flip proof): the R60 rows the lead turns ON (MIGRATIONS[23], read from the table, so any subset the lead flips needs no edit
## here; r59_final_boss may be in it). Before the flip (SAVE_VERSION 22) there is nothing to prove. A version 22 file holds them OFF (their old default):
## each is switched ON once; a version 23 file that holds one OFF keeps it (GG's own choice), as version 22 did.
func test_version_23_turns_the_r60_rows_on_once() -> void:
	if F2Tunables.SAVE_VERSION < 23:
		assert_bool(F2Tunables.MIGRATIONS.has(23)).override_failure_message("MIGRATIONS[23] without SAVE_VERSION 23").is_false()
		return
	assert_bool(F2Tunables.MIGRATIONS.has(23)).override_failure_message("MIGRATIONS[23] missing").is_true()
	var table: Dictionary = F2Tunables.MIGRATIONS[23]
	assert_bool(table.is_empty()).is_false()
	var allowed: Array[StringName] = [&"r60_opening", &"r60_frame", &"r60_checkpoints", &"r60_upgrades", &"r60_sfx", &"r60_music", &"r59_final_boss"]
	var vals: Dictionary = {KEEP: 7.0}
	var defs: Dictionary = {KEEP: 1.0}
	for id: Variant in table.keys():
		assert_bool(allowed.has(StringName(str(id)))).override_failure_message("%s is not an R60 flip row" % id).is_true()
		assert_str(str(table[id])).override_failure_message("%s is not [false, true]" % id).is_equal(str([false, true]))
		vals[id] = false
		defs[id] = false
	_write(vals, 22, defs)
	_launch(F2Tunables.MIGRATIONS)
	assert_int(F2Tunables.loaded_version).is_equal(22)
	for id: Variant in table.keys():
		assert_bool(F2Tunables.get_b(StringName(str(id)), false)).override_failure_message("%s kept OFF from a version 22 file" % id).is_true()
		assert_bool(F2Tunables.migrated.has(id)).override_failure_message("%s not migrated" % id).is_true()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	# switched OFF again after the migration (a version 23 file): kept
	var one: StringName = StringName(str(table.keys()[0]))
	_write({one: false}, 23, {one: true})
	_launch(F2Tunables.MIGRATIONS)
	assert_bool(F2Tunables.get_b(one, true)).override_failure_message("a choice made after version 23 was undone").is_false()
# R60 end


# R61 begin
## Run 61 (version 24, the flip proof): the R61 rows the lead turns ON (MIGRATIONS[24], read from the table, so any subset the lead flips needs no edit
## here). Before the flip (SAVE_VERSION 23) there is nothing to prove. A version 23 file holds them OFF (their old default): each is switched ON once;
## a version 24 file that holds one OFF keeps it (GG's own choice), as version 23 did.
func test_version_24_turns_the_r61_rows_on_once() -> void:
	if F2Tunables.SAVE_VERSION < 24:
		assert_bool(F2Tunables.MIGRATIONS.has(24)).override_failure_message("MIGRATIONS[24] without SAVE_VERSION 24").is_false()
		return
	assert_bool(F2Tunables.MIGRATIONS.has(24)).override_failure_message("MIGRATIONS[24] missing").is_true()
	var table: Dictionary = F2Tunables.MIGRATIONS[24]
	assert_bool(table.is_empty()).is_false()
	var vals: Dictionary = {KEEP: 7.0}
	var defs: Dictionary = {KEEP: 1.0}
	for id: Variant in table.keys():
		assert_bool(R61Scope.ROWS.has(StringName(str(id)))).override_failure_message("%s is not an R61 flip row" % id).is_true()
		assert_str(str(table[id])).override_failure_message("%s is not [false, true]" % id).is_equal(str([false, true]))
		vals[id] = false
		defs[id] = false
	_write(vals, 23, defs)
	_launch(F2Tunables.MIGRATIONS)
	assert_int(F2Tunables.loaded_version).is_equal(23)
	for id: Variant in table.keys():
		assert_bool(F2Tunables.get_b(StringName(str(id)), false)).override_failure_message("%s kept OFF from a version 23 file" % id).is_true()
		assert_bool(F2Tunables.migrated.has(id)).override_failure_message("%s not migrated" % id).is_true()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	# switched OFF again after the migration (a version 24 file): kept
	var one: StringName = StringName(str(table.keys()[0]))
	_write({one: false}, 24, {one: true})
	_launch(F2Tunables.MIGRATIONS)
	assert_bool(F2Tunables.get_b(one, true)).override_failure_message("a choice made after version 24 was undone").is_false()
# R61 end


# R62 begin
## Run 62 (version 25, the flip proof): the R62 rows the lead turns ON (MIGRATIONS[25], read from the table, so any subset the lead flips needs no edit
## here). Before the flip (SAVE_VERSION 24) there is nothing to prove. A version 24 file holds them OFF (their old default): each is switched ON once;
## every other saved value is left alone; a version 25 file that holds one OFF keeps it (GG's own choice), as version 24 did.
func test_version_25_turns_the_r62_rows_on_once() -> void:
	if F2Tunables.SAVE_VERSION < 25:
		assert_bool(F2Tunables.MIGRATIONS.has(25)).override_failure_message("MIGRATIONS[25] without SAVE_VERSION 25").is_false()
		return
	assert_bool(F2Tunables.MIGRATIONS.has(25)).override_failure_message("MIGRATIONS[25] missing").is_true()
	var table: Dictionary = F2Tunables.MIGRATIONS[25]
	assert_bool(table.is_empty()).is_false()
	var vals: Dictionary = {KEEP: 7.0, &"r61_menu": false}
	var defs: Dictionary = {KEEP: 1.0, &"r61_menu": true}
	for id: Variant in table.keys():
		assert_bool(R62Scope.ROWS.has(StringName(str(id)))).override_failure_message("%s is not an R62 flip row" % id).is_true()
		assert_str(str(table[id])).override_failure_message("%s is not [false, true]" % id).is_equal(str([false, true]))
		vals[id] = false
		defs[id] = false
	_write(vals, 24, defs)
	_launch(F2Tunables.MIGRATIONS)
	assert_int(F2Tunables.loaded_version).is_equal(24)
	for id: Variant in table.keys():
		assert_bool(F2Tunables.get_b(StringName(str(id)), false)).override_failure_message("%s kept OFF from a version 24 file" % id).is_true()
		assert_bool(F2Tunables.migrated.has(id)).override_failure_message("%s not migrated" % id).is_true()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	assert_bool(F2Tunables.get_b(&"r61_menu", true)).override_failure_message("an older row GG saved OFF in a version 24 file was turned ON").is_false()
	# switched OFF again after the migration (a version 25 file): kept
	var one: StringName = StringName(str(table.keys()[0]))
	_write({one: false}, 25, {one: true})
	_launch(F2Tunables.MIGRATIONS)
	assert_bool(F2Tunables.get_b(one, true)).override_failure_message("a choice made after version 25 was undone").is_false()
# R62 end


# R63 begin
## Run 63 (version 26, the flip proof): the R63 rows the lead turns ON (MIGRATIONS[26], read from the table). Before the flip (SAVE_VERSION 25)
## there is nothing to prove. A version 25 file holds them OFF: each is switched ON once; every other saved value is left alone; a version 26
## file that holds one OFF keeps it. The copy of GG's folder is read in tests/r63_flip_migration_test.gd.
func test_version_26_turns_the_r63_rows_on_once() -> void:
	if F2Tunables.SAVE_VERSION < 26:
		assert_bool(F2Tunables.MIGRATIONS.has(26)).override_failure_message("MIGRATIONS[26] without SAVE_VERSION 26").is_false()
		return
	assert_bool(F2Tunables.MIGRATIONS.has(26)).override_failure_message("MIGRATIONS[26] missing").is_true()
	var table: Dictionary = F2Tunables.MIGRATIONS[26]
	assert_bool(table.is_empty()).is_false()
	var vals: Dictionary = {KEEP: 7.0, &"r62_map": false}
	var defs: Dictionary = {KEEP: 1.0, &"r62_map": true}
	for id: Variant in table.keys():
		assert_bool(R63Scope.ROWS.has(StringName(str(id)))).override_failure_message("%s is not an R63 flip row" % id).is_true()
		assert_str(str(table[id])).override_failure_message("%s is not [false, true]" % id).is_equal(str([false, true]))
		vals[id] = false
		defs[id] = false
	_write(vals, 25, defs)
	_launch(F2Tunables.MIGRATIONS)
	assert_int(F2Tunables.loaded_version).is_equal(25)
	for id: Variant in table.keys():
		assert_bool(F2Tunables.get_b(StringName(str(id)), false)).override_failure_message("%s kept OFF from a version 25 file" % id).is_true()
		assert_bool(F2Tunables.migrated.has(id)).override_failure_message("%s not migrated" % id).is_true()
	assert_float(F2Tunables.get_f(KEEP, -1.0)).override_failure_message("an unrelated choice of GG's changed").is_equal(7.0)
	assert_bool(F2Tunables.get_b(&"r62_map", true)).override_failure_message("an older row GG saved OFF in a version 25 file was turned ON").is_false()
	var one: StringName = StringName(str(table.keys()[0]))
	_write({one: false}, 26, {one: true})
	_launch(F2Tunables.MIGRATIONS)
	assert_bool(F2Tunables.get_b(one, true)).override_failure_message("a choice made after version 26 was undone").is_false()
# R63 end
