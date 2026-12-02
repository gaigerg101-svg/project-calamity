extends GdUnitTestSuite
## Run 63 flip proof (the lead's flip helper, docs/goal63/FLIP_PROOF.md): MIGRATIONS[26] / SAVE_VERSION 26 on
##   (a) a FRESH profile (no saved file): every flipped R63 row is ON, lane S's STEPS ALL and AMBIENCE stay OFF;
##   (b) a COPY of GG's folder (C:/Users/gaige/calamity-saves-backup/r63_start/, read only) copied into user://tests/r63flip/:
##       every flipped R63 row lands ON; no other saved value changes (the cfg is saved again and diffed key by key: every changed key is
##       printed as R63FLIP_DIFF); his loadout.cfg and chain.cfg are not rewritten; a save with ONE weapon owns the other two (R63 THREE
##       WEAPONS writes nothing: owning is a rule); no FINISHED profile is invented (R63 PROFILE);
##   (c) a version 25 file that holds the R63 rows OFF (a Run 63 build played before the flip) turns each ON once; a version 26 file that
##       holds one OFF keeps it.
## GG's real user folder is never read or written: only the backup copy is read, and only user://tests/ is written.

const SRC: String = "C:/Users/gaige/calamity-saves-backup/r63_start/"
const DIR: String = "user://tests/r63flip/"
const STAY_OFF: Array[StringName] = [&"r63_steps_all", &"r63_ambience"]

var _f2_copy: String = ""
var _f2_out: String = ""
var _chain_was: String = ""
var _profile_was: String = ""
var _loadout_was: String = ""


func before_test() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))
	_f2_copy = DIR + "f2_tunables.cfg"
	_f2_out = DIR + "f2_tunables_after.cfg"
	_chain_was = Chain.chain_path
	_profile_was = R63Profile.profile_path
	_loadout_was = Loadout.save_path
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.disk_in_headless = false
	F2Tunables.end_test()
	Chain.chain_path = _chain_was
	R63Profile.profile_path = _profile_was
	Loadout.save_path = _loadout_was
	Loadout.reset_to_defaults()
	R63Weapons.reset()


func _flipped() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in (F2Tunables.MIGRATIONS.get(26, {}) as Dictionary).keys():
		out.append(StringName(str(id)))
	return out


## The next launch reading `path` with TODAY's MIGRATIONS and every row the game registers at setup (Loadout.register_f2: every entry path).
func _launch(path: String) -> void:
	F2Tunables.end_test()
	F2Tunables.save_path = path
	F2Tunables.disk_in_headless = true
	F2Tunables.migrations = F2Tunables.MIGRATIONS
	Loadout.register_f2()
	R63Scope.register_f2()


func _copy(name: String, to: String) -> bool:
	var src: String = SRC + name
	if not FileAccess.file_exists(src):
		return false
	var b: PackedByteArray = FileAccess.get_file_as_bytes(src)
	var f: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
	return true


func test_the_table_is_the_flip() -> void:
	assert_int(F2Tunables.SAVE_VERSION).is_greater_equal(26)  # Run 64: 27 adds the R64 rows on top
	var ids: Array[StringName] = _flipped()
	assert_int(ids.size()).is_equal(15)
	for id: StringName in ids:
		assert_bool(R63Scope.ROWS.has(id)).override_failure_message("%s is not an R63 row" % id).is_true()
		assert_str(str(F2Tunables.MIGRATIONS[26][id])).override_failure_message("%s is not [false, true]" % id).is_equal(str([false, true]))
	for id: StringName in STAY_OFF:
		assert_bool(ids.has(id)).override_failure_message("%s must stay OFF (not in MIGRATIONS[26])" % id).is_false()
	for id: StringName in R63Scope.ROWS:
		if not STAY_OFF.has(id):
			assert_bool(ids.has(id)).override_failure_message("%s is an R63 row missing from MIGRATIONS[26]" % id).is_true()


func test_a_fresh_profile_has_every_flipped_row_on() -> void:
	_launch(DIR + "none.cfg")
	assert_int(F2Tunables.loaded_version).is_equal(-1)
	for id: StringName in _flipped():
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s OFF on a fresh profile" % id).is_true()
	for id: StringName in STAY_OFF:
		assert_bool(F2Tunables.get_b(id, true)).override_failure_message("%s ON on a fresh profile" % id).is_false()
	assert_bool(R63Scope.combat() and R63Scope.three_weapons() and R63Scope.profile() and R63Scope.sfx()).is_true()
	assert_bool(FileAccess.file_exists(DIR + "none.cfg")).override_failure_message("reading a missing file wrote one").is_false()


func test_his_copy_turns_every_r63_row_on_and_nothing_else() -> void:
	if not _copy("f2_tunables.cfg", _f2_copy):
		push_warning("R63FLIP no copy of his folder at %s: case skipped" % SRC)
		return
	var before: ConfigFile = ConfigFile.new()
	assert_int(before.load(_f2_copy)).is_equal(OK)
	_launch(_f2_copy)
	assert_int(F2Tunables.loaded_version).is_equal(int(before.get_value("meta", "version", 0)))
	for id: StringName in _flipped():
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s OFF on his copy" % id).is_true()
	for id: StringName in STAY_OFF:
		assert_bool(F2Tunables.get_b(id, true)).override_failure_message("%s ON on his copy" % id).is_false()
	# the copy saved again by today's code, diffed key by key
	F2Tunables.save_path = _f2_out
	F2Tunables.persist = true
	F2Tunables._save()
	var after: ConfigFile = ConfigFile.new()
	assert_int(after.load(_f2_out)).is_equal(OK)
	var changed: Array[String] = []
	var bad: Array[String] = []
	for k: String in before.get_section_keys("f2"):
		var a: Variant = before.get_value("f2", k)
		if not after.has_section_key("f2", k):
			print("R63FLIP_DIFF dropped %s (was %s; a transient / info row: not saved by any build)" % [k, str(a)])
			if not F2Tunables.transient.has(StringName(k)) and F2Tunables.row(StringName(k)).get("kind", &"") != &"info":
				bad.append("dropped " + k)
			continue
		var b: Variant = after.get_value("f2", k)
		if not F2Tunables._same(a, b):
			changed.append("%s %s -> %s" % [k, str(a), str(b)])
			if not R63Scope.ROWS.has(StringName(k)):
				bad.append("%s %s -> %s" % [k, str(a), str(b)])
	var added: Array[String] = []
	for k: String in after.get_section_keys("f2"):
		if not before.has_section_key("f2", k):
			added.append("%s=%s" % [k, str(after.get_value("f2", k))])
	for c: String in changed:
		print("R63FLIP_DIFF changed ", c)
	print("R63FLIP_DIFF version %s -> %s; %d saved values; changed %d; added %d: %s" % [str(before.get_value("meta", "version", 0)),
		str(after.get_value("meta", "version", 0)), before.get_section_keys("f2").size(), changed.size(), added.size(), ", ".join(added)])
	print("R63FLIP_DIFF migrated (Run 08 table + saved defaults): %s" % str(F2Tunables.migrated))
	assert_array(bad).override_failure_message("a saved value of his that is not an R63 row changed: %s" % str(bad)).is_empty()
	for k: String in added:
		var id: StringName = StringName(k.get_slice("=", 0))
		if R63Scope.ROWS.has(id):
			assert_bool(bool(after.get_value("f2", String(id)))).override_failure_message("%s saved OFF" % k).is_equal(not STAY_OFF.has(id))


func test_his_one_weapon_save_owns_three_and_nothing_is_rewritten() -> void:
	if not (_copy("loadout.cfg", DIR + "loadout.cfg") and _copy("chain.cfg", DIR + "chain.cfg")):
		push_warning("R63FLIP no copy of his folder at %s: case skipped" % SRC)
		return
	var lo_bytes: PackedByteArray = FileAccess.get_file_as_bytes(DIR + "loadout.cfg")
	var ch_bytes: PackedByteArray = FileAccess.get_file_as_bytes(DIR + "chain.cfg")
	_launch(DIR + "none.cfg")
	Loadout.save_path = DIR + "loadout.cfg"
	Chain.chain_path = DIR + "chain.cfg"
	R63Profile.profile_path = DIR + "r63_profile.cfg"
	R63Weapons.reset()
	assert_bool(Loadout.load_saved()).is_true()
	print("R63FLIP his weapon in hand: %s" % Loadout.weapon)
	for w: StringName in R63Weapons.WEAPONS:
		assert_bool(R63Weapons.owns(w)).override_failure_message("his save does not own %s with THREE WEAPONS ON" % w).is_true()
	assert_bool(R63Profile.finished()).override_failure_message("a FINISHED profile was invented").is_false()
	assert_bool(R63Profile.write_town_checkpoint()).is_false()
	assert_bool(FileAccess.file_exists(DIR + "r63_profile.cfg")).override_failure_message("a profile file was written").is_false()
	Loadout.save()  # headless: persist is false, nothing may be written
	assert_bool(FileAccess.get_file_as_bytes(DIR + "loadout.cfg") == lo_bytes).override_failure_message("loadout.cfg rewritten").is_true()
	assert_bool(FileAccess.get_file_as_bytes(DIR + "chain.cfg") == ch_bytes).override_failure_message("chain.cfg rewritten").is_true()


func test_a_version_25_file_with_the_rows_off_turns_them_on_once() -> void:
	var p: String = DIR + "v25.cfg"
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("meta", "version", 25)
	cf.set_value("f2", "r61_menu", false)
	cf.set_value("f2_defaults", "r61_menu", true)
	for id: StringName in R63Scope.ROWS:
		cf.set_value("f2", String(id), false)
		cf.set_value("f2_defaults", String(id), false)
	assert_int(cf.save(p)).is_equal(OK)
	_launch(p)
	for id: StringName in _flipped():
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s kept OFF from a version 25 file" % id).is_true()
		assert_bool(F2Tunables.migrated.has(id)).override_failure_message("%s not migrated" % id).is_true()
	for id: StringName in STAY_OFF:
		assert_bool(F2Tunables.get_b(id, true)).is_false()
	assert_bool(F2Tunables.get_b(&"r61_menu", true)).override_failure_message("an older row he saved OFF was turned ON").is_false()
	var one: StringName = _flipped()[0]
	var cf2: ConfigFile = ConfigFile.new()
	cf2.set_value("meta", "version", 26)
	cf2.set_value("f2", String(one), false)
	cf2.set_value("f2_defaults", String(one), true)
	assert_int(cf2.save(p)).is_equal(OK)
	_launch(p)
	assert_bool(F2Tunables.get_b(one, true)).override_failure_message("a choice made after version 26 was undone").is_false()
