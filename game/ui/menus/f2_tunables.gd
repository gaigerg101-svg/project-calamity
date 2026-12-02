class_name F2Tunables
extends RefCounted
## Night 02 contract: any lane adds tunable rows to the F2 playtest menu without editing playtest_menu.gd.
## Lane A (owner of playtest_menu.gd) shows every registered tab after the built-in tabs; lane B only calls add_*.
##
##   F2Tunables.add_number("LIGHT", &"light_rim_px", "RIM WIDTH", "rim light width in pixels", 0.0, 4.0, 1.0, 1.0)
##   var rim: float = F2Tunables.get_f(&"light_rim_px", 1.0)      # read it every frame, or pass a setter
##
## Values are saved in user://f2_tunables.cfg (section "f2") and come back on the next launch. Re-adding a row (a scene
## reload) keeps the current value. get_f / get_b work before or without registration (they return the fallback).
##
## Run 08 B2, saved-settings migration (Run 07, progress.md 11:55: GG's saved GRAPPLE PRESET = BALANCED hid a new default). The
## file pins EVERY row's value, the untouched ones too, so a changed default never reached GG. Since Run 08 the file also holds
## [meta] version = SAVE_VERSION and [f2_defaults] (each row's default when the file was written). On load:
##   * a value GG changed himself (not equal to the default it was saved with) is always kept;
##   * a value that still equals the default it was saved with takes the row's NEW default when the row registers;
##   * a file older than SAVE_VERSION has no [f2_defaults]: MIGRATIONS (per version: id -> [old default, new default]) is used,
##     a saved value equal to the old default becomes the new default.
## A missing or broken file: every row starts at its default. `python tools/f2_defaults_diff.py <old tag> HEAD` lists changed defaults.

const SAVE_PATH: String = "user://f2_tunables.cfg"
const SAVE_VERSION: int = 27  # Run 64: 27 = the R64 rows the lead turned ON; Run 63: 26 = the R63 rows the lead turned ON; Run 62: 25 = the R62 rows the lead turned ON; Run 61: 24 = the R61 rows the lead turned ON; Run 60: 23 = the R60 rows the lead turned ON; Run 59: 22 = the R59 rows the lead turned ON; Run 58: 21 = the seven old BEGIN/showcase rows ON (r55_world_art, r26c_yard_sky, r52_forest_enemies, r55_begin, r52_forest_rooms, r54_begin, r53_flow_begin); Run 57: 20 = the R57 rows the lead turned ON; Run 56: 19 = the R56 rows the lead turned ON; Run 55: 18 = the R55 rows the lead turned ON; Run 54: 17 = the R54 rows the lead turned ON; Run 53: 16 = the R53 rows the lead turned ON; Run 52: 15 = the R52 rows the lead turned ON; Run 51: 14 = the R51 rows the lead turned ON; Run 50: 13 = the R50 rows the lead turned ON; Run 48: 10 = the lying breath + the finale camera settle; 11 = GG 24 Nov: no hero wings; Run 49: 12 = the rig leopard + the den
## Version 5 (Run 43, the lead): F2 WORLD > R43 CLIMB-OUT SNOW (the climb out of the Forest redone with drawn firs, drifts and snow roots) and F2 BOSSES > R43 DRAWN SOLDIERS (the Wasteland soldiers drawn as their own) are ON by default; a file written before version 5 holds them OFF, so each is switched ON once.
## version -> {id: [old default, new default]}, applied in order to files saved before that version. Version 1 (Run 08): no row
## changed its default from Run 05 to Run 08 (tools/f2_defaults_diff.py; changed behaviour got a NEW row, e.g. GRAPPLE STYLE).
## Add an entry here only for a row whose old default a pre-Run-08 file may still hold; newer files migrate on their own.
## Version 2 (Run 13, lead approved; docs/goal13/LANE_E_NOTES.md): GG's file still had the Run 05 switches BOW SLOW and BEAM ROOT on although their
## defaults have been OFF since Runs 09/10, and its [f2_defaults] recorded OFF, so the file looked like GG's own choice. They broke the locked rule "no normal
## attack slows him" (a bow shot dropped him to 144 px/s). A file written before version 2 has them forced OFF once; a choice made after that is kept.
## Version 3 (Run 41, the lead): F2 WORLD > R37 SNOW PASS and R37 SNOW LIFE are ON by default (the Snow is in BEGIN's route); a file written before version 3 holds them OFF (their old default), so each is switched ON once.
const MIGRATIONS: Dictionary = {1: {&"r5c_beam_root": [true, false]}, 2: {&"r5c_bow_slow": [true, false], &"r5c_beam_root": [true, false]}, 3: {&"r37_snow_pass": [false, true], &"r37e_snow_life": [false, true]}, 4: {&"r41b_wasteland_rebuilt": [false, true], &"r41b_wasteland_pass": [false, true], &"r42a_arrivals": [false, true], &"r42a_new_assets": [false, true]}, 5: {&"r43e_drawn_soldiers": [false, true], &"r43e_eye_motion": [false, true], &"r42a_t1_climb": [false, true]}, 6: {&"r44a_living_world": [false, true], &"r44a_wl_ground": [false, true], &"r44d_hard_wasteland": [false, true]}, 7: {&"r45m_attacks": [false, true], &"r45m_ichor": [false, true], &"r45b_boss_death": [false, true], &"r45b_rimefang_new": [false, true], &"r45b_serpent_new": [false, true], &"r45w_locks": [false, true]}, 8: {&"r46f_new_fight": [false, true]}, 9: {&"r47f_fluid_hall": [false, true], &"r47f_fluid_cloister": [false, true], &"r47f_fluid_fall": [false, true], &"r47a_leopard_swing": [false, true]}, 10: {&"r48_lying_breath": [false, true], &"r48_settle": [false, true]}, 11: {&"r48w_no_wings": [false, true]}, 12: {&"r49_rig_anim": [false, true], &"r49_den": [false, true]}, 13: {&"r50_frames": [false, true], &"r50_telegraphs": [false, true], &"r50_new_attacks": [false, true]}, 14: {&"r51_strings": [false, true], &"r51_fixes": [false, true], &"r51_transitions": [false, true]}, 15: {&"r52_snow_enemies": [false, true], &"r52_snow_rooms": [false, true], &"r52_rimefang": [false, true]}, 16: {&"r53_flow": [false, true], &"r53_look": [false, true], &"r53_audio": [false, true], &"r53_world_anim": [false, true]}, 17: {&"r54_fixes": [false, true], &"r54_move_fixes": [false, true], &"r54_boss_fixes": [false, true], &"r54_boss_polish": [false, true], &"r54_gameplay": [false, true], &"r54_ui": [false, true], &"r54_enemies": [false, true]}, 18: {&"r55_enemy_anim": [false, true], &"r55_attack_sets": [false, true], &"r55_new_enemies": [false, true]}, 19: {&"r56_assets": [false, true], &"r56_backgrounds": [false, true], &"r56_anim": [false, true]}, 20: {&"r57_boss": [false, true], &"r57_no_fall": [false, true]}, 21: {&"r55_world_art": [false, true], &"r26c_yard_sky": [false, true], &"r52_forest_enemies": [false, true], &"r55_begin": [false, true], &"r52_forest_rooms": [false, true], &"r54_begin": [false, true], &"r53_flow_begin": [false, true], &"r58_tutorial": [false, true], &"r58_flow": [false, true], &"r58_ridge": [false, true], &"r58_boss_std": [false, true]}, 22: {&"r59_talk_key": [false, true], &"r59_fades": [false, true], &"r59_tutorial": [false, true], &"r59_title": [false, true], &"r59_path": [false, true]}, 23: {&"r60_opening": [false, true], &"r60_frame": [false, true], &"r60_checkpoints": [false, true], &"r60_upgrades": [false, true], &"r60_sfx": [false, true], &"r60_music": [false, true], &"r59_final_boss": [false, true]}, 24: {&"r61_yard": [false, true], &"r61_menu": [false, true], &"r61_death": [false, true], &"r61_feel": [false, true], &"r61_no_choice": [false, true], &"r61_route": [false, true], &"r61_snow": [false, true], &"r61_sfx": [false, true], &"r61_songs": [false, true]}, 25: {&"r62_no_dialogue": [false, true], &"r62_titles": [false, true], &"r62_map": [false, true], &"r62_concise": [false, true], &"r62_boss_ends": [false, true], &"r62_dash_key": [false, true], &"r62_sling": [false, true]}, 26: {&"r63_combat": [false, true], &"r63_three_weapons": [false, true], &"r63_yard": [false, true], &"r63_snow": [false, true], &"r63_wasteland": [false, true], &"r63_beacons": [false, true], &"r63_light": [false, true], &"r63_boss_fs": [false, true], &"r63_boss_wh": [false, true], &"r63_last_fight": [false, true], &"r63_grades": [false, true], &"r63_profile": [false, true], &"r63_smooth": [false, true], &"r63_songs": [false, true], &"r63_sfx": [false, true]}, 27: {&"r64_polish": [false, true], &"r64_contact": [false, true]}}  # Run 10 (lane C): the beam no longer roots him (no attack stops him)
static var migrations: Dictionary = MIGRATIONS  ## tests swap in their own table
static var loaded_version: int = -1  ## version of the file read: -1 none (missing / broken), 0 before Run 08
static var migrated: Dictionary = {}  ## id -> [saved value, value used] for every saved value replaced by a new default
static var _disk_defaults: Dictionary = {}  ## id -> the default the row had when the file was written (until the row registers)
## Where the values are kept. A test points it at a scratch file (Night 02 A2: the skill toggles are saved between runs).
static var save_path: String = SAVE_PATH

## tab title -> Array of row dictionaries {id, kind (&"number" or &"toggle"), label, desc, lo, hi, step, default}
static var tabs: Dictionary = {}
static var _values: Dictionary = {}  ## id -> float or bool
static var _setters: Dictionary = {}  ## id -> Callable
static var _loaded: bool = false
## Tests switch this off (clear_for_test) so a test never overwrites the values GG saved in user://f2_tunables.cfg.
static var persist: bool = true
## Night 02 A2: a headless run (the tests, the tape probe) neither reads nor writes the saved file, so what GG saved (UNLOCK ALL
## off, a changed mana number) can never change a test result. A test of the file itself sets this true.
static var disk_in_headless: bool = false


## Run 03 contract (main, 8 Nov): the F2 menu shows 6 sections; every tab (built-in or registered) belongs to one.
## A tab not in the table goes to CHEATS. Lane A's new tabs: AIR, DASH, AWAKEN, ACCESSORIES (PLAYER); HITS, REACH, BEAM,
## TIERS (COMBAT). Lane B's: WORM (BOSSES), MENU (WORLD). Lane B (owner of the menus) draws the sections.
## Run 04: LOCO (PLAYER, lane A's OLD / NEW switch), IMPACT (COMBAT, lane B's impact tiers).
## Run 04B: LOOK, AIM (PLAYER), MELEE (COMBAT), TILES (WORLD).
## Run 05: BODY (PLAYER, lane A: HERO BODY NEW), FEEL + ARCS (COMBAT, lane B: M1-M6, arcs, finishers), PATHS + PROJ (COMBAT, lane C).
## Run 06: LOADOUT (PLAYER, lane C: weapon, RMB alternate, dash mode, 2 accessories), TEST (CHEATS, lane C: test mode, unlock all, tier slider),
## FX (COMBAT, lane B: dash looks, effect OLD / NEW). Lane A keeps BODY (layers, distance-driven run, aim-when-aimed rows).
const SECTIONS: Array[String] = ["PLAYER", "COMBAT", "BOSSES", "WORLD", "SOUND", "CHEATS"]
static var section_of_tab: Dictionary = {
	"MOVE": "PLAYER", "ANIM": "PLAYER", "AIR": "PLAYER", "DASH": "PLAYER", "AWAKEN": "PLAYER", "GRAPPLE": "PLAYER",
	"ACCESSORIES": "PLAYER", "RELICS": "PLAYER", "KEYS": "PLAYER", "LOCO": "PLAYER", "LOOK": "PLAYER", "AIM": "PLAYER",
	"BODY": "PLAYER", "LOADOUT": "PLAYER",
	"WEAPONS": "COMBAT", "SPECIALS": "COMBAT", "MANA": "COMBAT", "PARRY": "COMBAT", "HITS": "COMBAT", "REACH": "COMBAT",
	"BEAM": "COMBAT", "TIERS": "COMBAT", "IMPACT": "COMBAT", "MELEE": "COMBAT",
	"FEEL": "COMBAT", "ARCS": "COMBAT", "PATHS": "COMBAT", "PROJ": "COMBAT", "FX": "COMBAT",
	"FOREST BOSS": "BOSSES", "DESIRE": "BOSSES", "WORM": "BOSSES", "BOSS FEEL": "BOSSES",
	"WORLD": "WORLD", "LIGHT": "WORLD", "WEATHER": "WORLD", "CAMERA": "WORLD", "MENU": "WORLD", "TILES": "WORLD",
	"SOUND": "SOUND",
	"CHEATS": "CHEATS", "SKILLS": "CHEATS", "DEBUG": "CHEATS", "TEST": "CHEATS",
}
## Rows marked here sit under the page's "Advanced" row (rarely used numbers). id -> true.
static var advanced: Dictionary = {}
## Run 04B B1 (the red box): a transient row is never written to user://f2_tunables.cfg and never read back from it: it starts at its default on
## every launch, so a debug switch left ON (a capture once saved SHOW REACH into GG's file) can never stick again. A `--f2.<id>=` argument and the
## menu still set it for the run. id -> true.
static var transient: Dictionary = {}
static var _from_disk: Dictionary = {}  ## ids whose value came from the saved file (a transient one is reset to its default when registered)
static var _from_cmd: Dictionary = {}  ## ids set by a `--f2.<id>=` argument (kept)


static func section_of(tab: String) -> String:
	return String(section_of_tab.get(tab, "CHEATS"))


static func mark_advanced(id: StringName) -> void:
	advanced[id] = true


static func is_advanced(id: StringName) -> bool:
	return advanced.has(id)


## Call BEFORE add_number / add_toggle for the row (see `transient`).
static func mark_transient(id: StringName) -> void:
	transient[id] = true


static func add_number(tab: String, id: StringName, label: String, desc: String, lo: float, hi: float, step: float,
		default: float, setter: Callable = Callable()) -> void:
	_add(tab, {"id": id, "kind": &"number", "label": label, "desc": desc, "lo": lo, "hi": hi, "step": step,
		"default": default}, setter)


static func add_toggle(tab: String, id: StringName, label: String, desc: String, default: bool,
		setter: Callable = Callable()) -> void:
	_add(tab, {"id": id, "kind": &"toggle", "label": label, "desc": desc, "default": default}, setter)


## Night 02 A2: a read-only row (kind &"info"): `text` is shown as its value. The KEYS tab uses it. Never saved, always rewritten.
static func add_info(tab: String, id: StringName, label: String, text: String, desc: String) -> void:
	_add(tab, {"id": id, "kind": &"info", "label": label, "desc": desc, "default": text}, Callable())
	_values[id] = text


static func _add(tab: String, row: Dictionary, setter: Callable) -> void:
	_load()
	var id: StringName = row["id"]
	if not tabs.has(tab):
		tabs[tab] = []
	var rows: Array = tabs[tab]
	var found: int = -1
	for i: int in rows.size():
		if (rows[i] as Dictionary)["id"] == id:
			found = i
	if found >= 0:
		rows[found] = row
	else:
		rows.append(row)
	if transient.has(id) and _from_disk.has(id) and not _from_cmd.has(id):
		_values[id] = row["default"]  # a transient row never takes a value from the saved file
		_from_disk.erase(id)
	if _disk_defaults.has(id):
		# Run 08 B2: once per launch, when the row first registers. Untouched (saved value = the default it was saved with) and
		# the default has changed since: the new default. Anything else GG set stays.
		var old_d: Variant = _disk_defaults[id]
		if _from_disk.has(id) and not _from_cmd.has(id) and not _same(old_d, row["default"]) and _same(_values.get(id), old_d):
			migrated[id] = [_values[id], row["default"]]
			_values[id] = row["default"]
		_disk_defaults.erase(id)
	if not _values.has(id):
		_values[id] = row["default"]
	if setter.is_valid():
		_setters[id] = setter
		setter.call(_values[id])


static func tab_names() -> Array[String]:
	var out: Array[String] = []
	for t: Variant in tabs.keys():
		out.append(String(t))
	return out


static func rows(tab: String) -> Array:
	return tabs.get(tab, [])


static func row(id: StringName) -> Dictionary:
	for t: Variant in tabs.keys():
		for r: Variant in (tabs[t] as Array):
			if (r as Dictionary)["id"] == id:
				return r
	return {}


static func has(id: StringName) -> bool:
	return not row(id).is_empty()


static func value(id: StringName) -> Variant:
	_load()
	return _values.get(id, null)


static func get_f(id: StringName, fallback: float) -> float:
	_load()
	var v: Variant = _values.get(id, null)
	return float(v) if v != null else fallback


static func get_b(id: StringName, fallback: bool) -> bool:
	_load()
	var v: Variant = _values.get(id, null)
	return bool(v) if v != null else fallback


static func set_value(id: StringName, v: Variant) -> void:
	_load()
	var r: Dictionary = row(id)
	if not r.is_empty() and r["kind"] == &"info":
		return
	if not r.is_empty() and r["kind"] == &"number":
		v = clampf(float(v), float(r["lo"]), float(r["hi"]))
	_values[id] = v
	var s: Callable = _setters.get(id, Callable())
	if s.is_valid():
		s.call(v)
	_save()


## Left/right in the menu: numbers step by their step, toggles flip.
static func step(id: StringName, dir: int) -> void:
	var r: Dictionary = row(id)
	if r.is_empty():
		return
	if r["kind"] == &"toggle":
		set_value(id, not get_b(id, bool(r["default"])))
	else:
		var st: float = float(r["step"])
		var v: float = get_f(id, float(r["default"])) + st * float(dir)
		set_value(id, snappedf(v, st) if st > 0.0 else v)


static func reset(id: StringName) -> void:
	var r: Dictionary = row(id)
	if not r.is_empty():
		set_value(id, r["default"])


static func reset_tab(tab: String) -> void:
	for r: Variant in rows(tab):
		reset((r as Dictionary)["id"])


static func value_text(id: StringName) -> String:
	var r: Dictionary = row(id)
	if r.is_empty():
		return ""
	if r["kind"] == &"info":
		return str(_values.get(id, r["default"]))
	if r["kind"] == &"toggle":
		return "ON" if get_b(id, bool(r["default"])) else "OFF"
	var v: float = get_f(id, float(r["default"]))
	return str(int(roundf(v))) if float(r["step"]) >= 1.0 else ("%.2f" % v)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if _disk_ok():
		_read_file(save_path)
	_apply_cmdline()


## Run 08 B2: reads the saved values, the defaults they were saved with, and runs MIGRATIONS on a file older than SAVE_VERSION.
static func _read_file(path: String) -> void:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(path) != OK or not cf.has_section("f2"):
		return  # missing or broken: every row starts at its default
	loaded_version = int(cf.get_value("meta", "version", 0))
	for k: String in cf.get_section_keys("f2"):
		_values[StringName(k)] = cf.get_value("f2", k)
		_from_disk[StringName(k)] = true
	if cf.has_section("f2_defaults"):
		for k: String in cf.get_section_keys("f2_defaults"):
			_disk_defaults[StringName(k)] = cf.get_value("f2_defaults", k)
	for v: int in range(loaded_version + 1, SAVE_VERSION + 1):
		var table: Dictionary = migrations.get(v, {})
		for key: Variant in table.keys():
			var id: StringName = StringName(String(key))
			var pair: Array = table[key]
			if _from_disk.has(id) and _same(_values[id], pair[0]):
				migrated[id] = [_values[id], pair[1]]
				_values[id] = pair[1]


## Run 08 B2: a saved value against a default (numbers with a small tolerance; a bool only equals a bool).
static func _same(a: Variant, b: Variant) -> bool:
	var num_a: bool = a is float or a is int
	var num_b: bool = b is float or b is int
	if num_a and num_b:
		return absf(float(a) - float(b)) < 0.0001
	if typeof(a) != typeof(b):
		return false
	return a == b


## Run 03 main: a tape run (a capture: `-- --tape=...`) never reads or writes GG's saved file, so a reel shows the defaults
## and never changes what GG saved.
static func _disk_ok() -> bool:
	return (disk_in_headless or DisplayServer.get_name() != "headless") and not _tape_run()


static func _tape_run() -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tape"):
			return true
	return false


## Run 03 main: `-- --f2.<id>=<value>` sets one row for this run (on / off / true / false, or a number), e.g. a reel
## segment with `--f2.golem_new_skin=off`. Nothing is saved in such a run.
static func _apply_cmdline() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--f2."):
			continue
		var s: String = a.trim_prefix("--f2.")
		var eq: int = s.find("=")
		if eq <= 0:
			continue
		var text: String = s.substr(eq + 1).to_lower()
		var v: Variant = text.to_float()
		if text in ["on", "true", "yes"]:
			v = true
		elif text in ["off", "false", "no"]:
			v = false
		_values[StringName(s.substr(0, eq))] = v
		_from_cmd[StringName(s.substr(0, eq))] = true
		persist = false


static func _save() -> void:
	if not persist or not _disk_ok():
		return
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("meta", "version", SAVE_VERSION)
	for k: Variant in _values.keys():
		var id: StringName = StringName(String(k))
		var r: Dictionary = row(id)
		if r.get("kind", &"") == &"info" or transient.has(id):
			continue
		cf.set_value("f2", String(k), _values[k])
		if not r.is_empty():
			cf.set_value("f2_defaults", String(k), r["default"])  # Run 08 B2: lets a later launch tell untouched from changed
		elif _disk_defaults.has(id):
			cf.set_value("f2_defaults", String(k), _disk_defaults[id])  # a row not registered this launch keeps its saved default
	cf.save(save_path)


## Tests: forget everything (no file is touched).
static func clear_for_test() -> void:
	tabs = {}
	_values = {}
	_setters = {}
	_from_disk = {}
	_from_cmd = {}
	_disk_defaults = {}
	migrated = {}
	loaded_version = -1
	_loaded = true
	persist = false
	_values[&"hero_body_new"] = false  # Run 05: the suites keep testing on the rig body; PixelLab-body tests (r5_a*, r5_main_*) turn it on
	_values[&"r48w_no_wings"] = false  # Run 48 W: the suites keep testing the wings (the OFF side of AIR > R48 NO WINGS); tests/r48_w_* turn it on


## Tests, when done: forget the test rows and read the saved file again on the next use.
static func end_test() -> void:
	tabs = {}
	_values = {}
	_setters = {}
	_from_disk = {}
	_from_cmd = {}
	_disk_defaults = {}
	migrated = {}
	loaded_version = -1
	migrations = MIGRATIONS
	_loaded = false
	persist = true


# R48 begin: the Run 48 rows (lane F). Registered at STARTUP by Loadout.register_f2 (every entry path: the F2 menu shows them from the title
# screen, before any Desire room loads; Run 21 lesson 3) and again by their owners' setups (DesireVisual.register_f2, PixelCamera._ready),
# so a test that clears the table and builds Desire or a camera has them too. Re-registering keeps the value. Every default is OFF: the lead
# flips R48_LYING_DEFAULT / R48_SETTLE_DEFAULT (and adds MIGRATIONS[10]) after his look; FLINCH stays OFF (GG keeps the freeze).
const R48_LYING: StringName = &"r48_lying_breath"
const R48_FLINCH: StringName = &"r48_flinch"
const R48_SETTLE: StringName = &"r48_settle"
const R48_LYING_DEFAULT: bool = true  # Run 48 lead: ON after the lead's look (MIGRATIONS[10])
const R48_FLINCH_DEFAULT: bool = false
const R48_SETTLE_DEFAULT: bool = true  # Run 48 lead: ON after F's probe (base-y 1 px reversals Fall 12.6/min, Cloister 2.7/min -> 0) (MIGRATIONS[10])


const R48M_LEOPARD_STAGGER: StringName = &"r48m_leopard_stagger"  ## lane M's row (its reader: rimefang_clips.gd _dir_for, an # R48 hunk)
const R48M_LEOPARD_STAGGER_DEFAULT: bool = false  ## the lead's look decides


static func register_r48() -> void:
	register_r48_desire()
	register_r48_camera()
	register_r48_snow()
	register_r49()  # Run 49 F: the two SNOW BOSS rows of Run 49, at the same startup call
	register_r50()  # Run 50 lead: the three SNOW BOSS rows of Run 50 (OFF until the lead's look), at the same startup call
	register_r51()  # Run 51 lead: the three SNOW BOSS rows of Run 51 (OFF until the lead's look), at the same startup call
	# R52 begin
	register_r52()  # Run 52 lead: R52 RIMEFANG (SNOW BOSS) + the four WORLD rows (enemies, rooms), OFF until the lead's look, at the same startup call
	# R52 end
	# R53 begin
	register_r53()  # Run 53 lead: the six R53 rows (flow, look, audio, world anim; Snow + Wasteland scope, BEGIN rows apart), OFF until the lead's look, at the same startup call
	# R53 end
	# R54 begin
	register_r54()  # Run 54 lead: the eight R54 rows (fixes, movement, gameplay, bosses, UI, the BEGIN parts), OFF until the lead's look, at the same startup call
	# R54 end
	# R55 begin
	register_r55()  # Run 55 lead: the five R55 rows (attack sets, enemy animation, new enemies, world art, the BEGIN parts), OFF until the lead's look, at the same startup call
	# R55 end
	# R56 begin
	register_r56()  # Run 56 lead: the six R56 rows (the lesson format, the ghost, the recap, the painted backgrounds, the first minutes' animation, the asset polish), OFF until the meters and the lead's look, at the same startup call
	# R56 end


static func register_r48_snow() -> void:
	add_toggle("SNOW BOSS", R48M_LEOPARD_STAGGER, "R48 STAGGER IN-BETWEENS", "ON (Run 48): Rimefang's stagger buckle and its rise are drawn (one drawn in-between each, 1 tick, between the two drawings that snapped) from assets/bosses/rimefang_r48m/. OFF: Run 47's clips exactly", R48M_LEOPARD_STAGGER_DEFAULT)


static func register_r48_desire() -> void:
	add_toggle("DESIRE", R48_LYING, "R48 LYING BREATH", "ON (Run 48): the ending: it breathes on the shore with 7 drawings (6/5 ticks). OFF: Run 47's 4-drawing ping-pong exactly", R48_LYING_DEFAULT)
	add_toggle("DESIRE", R48_FLINCH, "R48 FLINCH", "ON (Run 48): while a landed hit freezes Desire, its frozen drawing shakes by whole pixels, 2 -> 0 (side to side in the Hall and the Cloister, up and down in the Fall) in place of the 1 px jitter, the outline flash as before; its body, hitbox, hurtbox, the freeze's length and every timing unchanged. OFF (default, GG keeps the freeze): Run 47's freeze exactly", R48_FLINCH_DEFAULT)


static func register_r48_camera() -> void:
	add_toggle("CAMERA", R48_SETTLE, "R48 SETTLE", "ON (Run 48): in the finale's rooms (the Hall, the Cloister, the Fall) the camera's height holds until its goal moves 2 px (no +-1 px shiver while Desire floats). OFF: Run 47's camera exactly; every other room is the same either way", R48_SETTLE_DEFAULT)
# R48 end


# R49 begin: the Run 49 rows (lane F registers both, in setup, so every entry path shows them; lanes R and A read them). Defaults OFF: the lead flips
# R49_RIG_ANIM_DEFAULT / R49_DEN_DEFAULT (and adds MIGRATIONS[12]) after his look. Re-registering keeps the value.
const R49_RIG_ANIM: StringName = &"r49_rig_anim"  ## lane R reads it (rimefang_clips.gd _dir_for, an # R49 hunk)
const R49_DEN: StringName = &"r49_den"  ## lane A reads it (snow_pass.gd boss_scene(), snow_jump.gd) and lane F (the den's brain, R49Bt*)
const R49_RIG_ANIM_DEFAULT: bool = true  # Run 49 lead: ON after the lead looked at every rig clip beside Run 47/46 (MIGRATIONS[12])
const R49_DEN_DEFAULT: bool = true  # Run 49 lead: ON, painted and judged beside the shaft (MIGRATIONS[12])


static func register_r49() -> void:
	add_toggle("SNOW BOSS", R49_RIG_ANIM, "R49 RIG ANIMATION", "ON (Run 49): every Rimefang move is baked from the one approved leopard drawing on the offline rig (the spots never redraw) from assets/bosses/rimefang_r49/, where a rig twin of the clip exists. OFF: Run 47/48's clips exactly", R49_RIG_ANIM_DEFAULT)
	add_toggle("SNOW BOSS", R49_DEN, "R49 DEN", "ON (Run 49): the Snow route's boss room is the 1920 x 1080 den and its fight is the Run 49 one (ported selector, lateral phase break, flame pounce, the bouncing ball that is gold only in its parry window). OFF: the R46 frozen shaft and its fight exactly", R49_DEN_DEFAULT)
# R49 end


# R50 begin: the Run 50 rows (the lead registers all three in setup; lanes T, R and N read them). Defaults OFF: the lead flips each
# R50_*_DEFAULT (and adds MIGRATIONS[13]) after his per-tick look. Re-registering keeps the value.
const R50_TELEGRAPHS: StringName = &"r50_telegraphs"  ## lane T: data/bosses/rimefang_r50.json laid over the table (RimefangR46.r46_data), the coil, the mark, the gait
const R50_FRAMES: StringName = &"r50_frames"  ## lane R: rimefang_clips.gd _dir_for reads assets/bosses/rimefang_r50/ twins
const R50_NEW_ATTACKS: StringName = &"r50_new_attacks"  ## lane N: data/bosses/rimefang_r50_moves.json laid over the table, R50Moves, the n_* clips
const R50_TELEGRAPHS_DEFAULT: bool = true  # Run 50 lead: ON after the per-tick look at every jump attack + the person bot (MIGRATIONS[13])
const R50_FRAMES_DEFAULT: bool = true  # Run 50 lead: ON after the per-tick look at every clip beside Run 49 (MIGRATIONS[13])
const R50_NEW_ATTACKS_DEFAULT: bool = true  # Run 50 lead: ON after the per-tick look at the tail sweep, charge rake and wall swipe + the person bot in full fights (MIGRATIONS[13])


static func register_r50() -> void:
	add_toggle("SNOW BOSS", R50_TELEGRAPHS, "R50 TELEGRAPHS", "ON (Run 50): Rimefang's jump attacks wind up for 45 ticks the first time and 36+ after, hold a coil you can see, mark where they land from the first tick, and fly at most 7.5 px a tick; it speeds up and brakes over ground. OFF: Run 49's timing exactly", R50_TELEGRAPHS_DEFAULT)
	add_toggle("SNOW BOSS", R50_FRAMES, "R50 FRAMES", "ON (Run 50): the gallop, the coil, one looping flight clip, the pounce and the rake re-baked with even spacing (rimefang_r50 twins). OFF: Run 49's rig clips exactly", R50_FRAMES_DEFAULT)
	add_toggle("SNOW BOSS", R50_NEW_ATTACKS, "R50 NEW ATTACKS", "ON (Run 50): the tail sweep and the charge rake join Rimefang's moves. OFF: Run 49's move list exactly", R50_NEW_ATTACKS_DEFAULT)
# R50 end
# R51 begin: the lead (Run 51). Three SNOW BOSS rows, OFF until the lead's per-tick look; a row's default flips in R51_*_DEFAULT (and MIGRATIONS[14]).
# Every reader uses its R51_*_DEFAULT as the fallback, so a flipped default holds where a test or a tool skipped registration.
const R51_TRANSITIONS: StringName = &"r51_transitions"  ## lane R: RimefangClips.resolve serves bridge drawings between moves and tempo twins; multi-row clips
const R51_STRINGS: StringName = &"r51_strings"  ## lane T: data/bosses/rimefang_r51.json laid over the table (RimefangR46.r50_data bit 16): strings by phase, gaps, punish windows
const R51_FIXES: StringName = &"r51_fixes"  ## lane Q: the audit's look-changing fixes
const R51_TRANSITIONS_DEFAULT: bool = true  # Run 51 lead: ON after the per-tick looks (bridges, slam twins, turn), the pop table (only the allowed whip over 48 px), Q's all-ON audit and a fair frame-time re-measure (no cost), MIGRATIONS[14]
const R51_STRINGS_DEFAULT: bool = true  # Run 51 lead: ON after the per-tick look at the strings + 60 paired person fights (51 %, masher 0), MIGRATIONS[14]
const R51_FIXES_DEFAULT: bool = true  # Run 51 lead: ON after the per-tick look at every fix + the all-rows-ON audit pass, MIGRATIONS[14]


static func register_r51() -> void:
	add_toggle("SNOW BOSS", R51_TRANSITIONS, "R51 TRANSITIONS", "ON (Run 51): Rimefang goes from one move into the next through drawn in-betweens (a skid into the climb, a push-off into the rake), and the shorter tempos have their own drawings. OFF: Run 50's clips and cuts exactly", R51_TRANSITIONS_DEFAULT)
	add_toggle("SNOW BOSS", R51_STRINGS, "R51 STRINGS", "ON (Run 51): in later phases Rimefang strings two or three attacks together, each with its full warning, with shorter gaps and a clear opening after. OFF: Run 50's single moves exactly", R51_STRINGS_DEFAULT)
	add_toggle("SNOW BOSS", R51_FIXES, "R51 FIXES", "ON (Run 51): the fixes from the per-tick audit of every Rimefang move and state. OFF: Run 50 exactly", R51_FIXES_DEFAULT)
# R51 end
# R52 begin: the lead (Run 52). Five rows, OFF until the lead's per-tick look; a default flips in R52_*_DEFAULT (and MIGRATIONS[15]).
# Every reader uses its R52_*_DEFAULT as the fallback. The Forest rows stay OFF by the showcase rule (two BEGIN walks PASS on the final code + the look).
const R52_RIMEFANG: StringName = &"r52_rimefang"  ## lane R: data/bosses/rimefang_r52.json (RimefangR46.r50_data bit 32, after R51's file), the far legs, the cuts left, hits, death, no wall launch
const R52_SNOW_ENEMIES: StringName = &"r52_snow_enemies"  ## lane E: assets/enemies_r52/<snow sheets> + data/enemies_r52/<snow ids>.json
const R52_FOREST_ENEMIES: StringName = &"r52_forest_enemies"  ## lane E: the same for the Forest ids
const R52_SNOW_ROOMS: StringName = &"r52_snow_rooms"  ## lane W: the room audit's Snow fixes
const R52_FOREST_ROOMS: StringName = &"r52_forest_rooms"  ## lane W: the BEGIN-route (Forest, Sapheart) fixes
const R52_RIMEFANG_DEFAULT: bool = true  # Run 52 lead: ON after the per-tick looks (far legs, kill from the plea, claws coil), 60 paired person fights identical ON vs OFF (46 %), masher 0, the OFF proof 12/12, R's 55-suite sweep, Build 1's HALL + den walks, MIGRATIONS[15]
const R52_SNOW_ENEMIES_DEFAULT: bool = true  # Run 52 lead: ON after the per-tick looks of every Snow enemy, Build 1's BEGIN walk (PASS, every room's worst frame better than step 0) and the 119-suite sweep, MIGRATIONS[15]
# R58 begin
const R52_FOREST_ENEMIES_DEFAULT: bool = true  # ON by default since Run 58 (docs/goal58/OFF_ROWS_READ.md, OFF_ROWS_READ2.md: the BEGIN walk passes with all seven ON), MIGRATIONS[21]
# R58 end
const R52_SNOW_ROOMS_DEFAULT: bool = true  # Run 52 lead: ON after the per-tick join looks, Build 1's BEGIN walk (joins 874 -> 120 ms worst) and the sweep, MIGRATIONS[15]
# R58 begin
const R52_FOREST_ROOMS_DEFAULT: bool = true  # ON by default since Run 58 (docs/goal58/OFF_ROWS_READ.md, OFF_ROWS_READ2.md: the BEGIN walk passes with all seven ON), MIGRATIONS[21]
# R58 end


static func register_r52() -> void:
	add_toggle("SNOW BOSS", R52_RIMEFANG, "R52 RIMEFANG", "ON (Run 52): Rimefang's far legs drawn, the last cuts smoothed, hits and its death drawn per tick, no wall launch in the den. Needs R51 STRINGS ON. OFF: Run 51 exactly", R52_RIMEFANG_DEFAULT)
	add_toggle("WORLD", R52_SNOW_ENEMIES, "R52 SNOW ENEMIES", "ON (Run 52): the Snow enemies move on more drawings, wind up before they strike, freeze, then strike, and show where a blow came from. OFF: Run 51's sheets and timings", R52_SNOW_ENEMIES_DEFAULT)
# R58 begin
	add_toggle("WORLD", R52_FOREST_ENEMIES, "R52 FOREST ENEMIES", "ON (Run 52; the default since Run 58): the same for the Forest enemies. OFF: Run 51", R52_FOREST_ENEMIES_DEFAULT)
# R58 end
	add_toggle("WORLD", R52_SNOW_ROOMS, "R52 SNOW ROOMS", "ON (Run 52): the fixes from the per-tick audit of the Snow rooms. OFF: Run 51", R52_SNOW_ROOMS_DEFAULT)
# R58 begin
	add_toggle("WORLD", R52_FOREST_ROOMS, "R52 FOREST ROOMS", "ON (Run 52; the default since Run 58): the fixes from the per-tick audit of the Forest and Sapheart. OFF: Run 51", R52_FOREST_ROOMS_DEFAULT)
# R58 end


## The art hook's rows, read ONCE on the main thread (EnemyArt._load runs on a worker): 1 = Snow ON, 2 = Forest ON.
static func r52_enemy_rows() -> int:
	return (1 if get_b(R52_SNOW_ENEMIES, R52_SNOW_ENEMIES_DEFAULT) else 0) | (2 if get_b(R52_FOREST_ENEMIES, R52_FOREST_ENEMIES_DEFAULT) else 0)
# R52 end
# R53 begin: the lead (Run 53). Six rows, OFF until the lead's per-tick look; a default flips in R53_*_DEFAULT (and MIGRATIONS[16]).
# REDTEAM 1: r53_flow / r53_look / r53_audio / r53_world_anim act ONLY while R53Scope.snow() (a Snow room or a Wasteland place); the BEGIN route
# (the Forest, the Deep, Sapheart) reads only the *_begin rows (R53 WORLD ANIM's BEGIN parts read R53 LOOK BEGIN). Desire, the Hall, the Fall: never.
const R53_FLOW: StringName = &"r53_flow"  ## lane F: Snow flow fixes, feel (hit stop, knockback, shake), camera framing
const R53_FLOW_BEGIN: StringName = &"r53_flow_begin"  ## lane F: the same on the BEGIN route (OFF: showcase)
const R53_LOOK: StringName = &"r53_look"  ## lane V: Snow light, grade, depth, particles, bands
const R53_LOOK_BEGIN: StringName = &"r53_look_begin"  ## lane V: the same on the BEGIN route (OFF: showcase)
const R53_AUDIO: StringName = &"r53_audio"  ## lane A: ambience, foley, hit layering, music flow (inaudible while lead.mute_all)
const R53_WORLD_ANIM: StringName = &"r53_world_anim"  ## lane A: environment reactions (Snow; BEGIN parts also need R53 LOOK BEGIN)
const R53_FLOW_DEFAULT: bool = true  # Run 53 lead: ON at Build 1 after the per-tick looks (landing ease, kills fly), the 68/70 sweep, S2 FLOW alone 1.25 hits (OFF 1.50), every Snow/Wasteland room no worse ON, BEGIN/HALL/den walks PASS, MIGRATIONS[16]
# R58 begin
const R53_FLOW_BEGIN_DEFAULT: bool = true  # ON by default since Run 58 (docs/goal58/OFF_ROWS_READ.md, OFF_ROWS_READ2.md: the BEGIN walk passes with all seven ON), MIGRATIONS[21]
# R58 end
const R53_LOOK_DEFAULT: bool = true  # Run 53 lead: ON at Build 1 after the looks beside OFF (lights that read, depth falloff, the cavern, the frozen hand, front silhouettes), the 47/49 sweep, every Snow room's worst frame under step 0, walks PASS, MIGRATIONS[16]
const R53_LOOK_BEGIN_DEFAULT: bool = false
const R53_AUDIO_DEFAULT: bool = true  # Run 53 lead: ON at Build 1 (silent while lead.mute_all), after the renders ON vs OFF (no louder, peaks <= -1 dB, <= 24 voices), the 69/71 sweep, MIGRATIONS[16]
const R53_WORLD_ANIM_DEFAULT: bool = true  # Run 53 lead: ON at Build 1 (Snow + Wasteland; the BEGIN parts still need R53 LOOK BEGIN) after the per-tick looks (puffs, lantern, flags, rings), the sweep, MIGRATIONS[16]


static func register_r53() -> void:
	add_toggle("WORLD", R53_FLOW, "R53 FLOW", "ON (Run 53): the Snow and the Wasteland flow like a finished game: hits land with weight, the camera frames climbs and drops, the audit's flow fixes. OFF: Run 52", R53_FLOW_DEFAULT)
# R58 begin
	add_toggle("WORLD", R53_FLOW_BEGIN, "R53 FLOW BEGIN", "ON (Run 53; the default since Run 58): the same flow and feel on the BEGIN route (the Forest, Sapheart). OFF: Run 52", R53_FLOW_BEGIN_DEFAULT)
# R58 end
	add_toggle("WORLD", R53_LOOK, "R53 LOOK", "ON (Run 53): the Snow and the Wasteland lit and deep: lights that light, far bands paler and cooler, a front band, one particle layer per area, new painted bands. OFF: Run 52", R53_LOOK_DEFAULT)
	add_toggle("WORLD", R53_LOOK_BEGIN, "R53 LOOK BEGIN", "ON (Run 53): the same light and depth on the BEGIN route. OFF (the showcase default): Run 52", R53_LOOK_BEGIN_DEFAULT)
	add_toggle("MUSIC", R53_AUDIO, "R53 AUDIO", "ON (Run 53): ambience beds per area, footsteps per surface, layered hits, music that flows room to room. Silent while the game is muted. OFF: Run 52's sound", R53_AUDIO_DEFAULT)
	add_toggle("WORLD", R53_WORLD_ANIM, "R53 WORLD ANIM", "ON (Run 53): the world reacts: snow puffs and grass bend where you run, branches shake and lanterns swing when struck, banners and chains sway. OFF: Run 52", R53_WORLD_ANIM_DEFAULT)


## A row's saved value with its R53 default as the fallback (scope is R53Scope's job: R53Scope.flow() / look() / audio() / world_anim()).
static func r53_row(id: StringName) -> bool:
	var fb: bool = false
	match id:
		R53_FLOW: fb = R53_FLOW_DEFAULT
		R53_FLOW_BEGIN: fb = R53_FLOW_BEGIN_DEFAULT
		R53_LOOK: fb = R53_LOOK_DEFAULT
		R53_LOOK_BEGIN: fb = R53_LOOK_BEGIN_DEFAULT
		R53_AUDIO: fb = R53_AUDIO_DEFAULT
		R53_WORLD_ANIM: fb = R53_WORLD_ANIM_DEFAULT
	return get_b(id, fb)
# R53 end

# R54 begin: the lead (Run 54). Eight rows, OFF until the lead's look; a default flips in R54_*_DEFAULT (and MIGRATIONS[17]).
# REDTEAM 1: every R54 hunk in a shared file asks R54Scope (fixes / fixes_look / move_fixes / move_fixes_proven / move_assists / gameplay /
# boss_fixes / boss_polish / ui / ui_menu), never a row: the finale takes only R54 BOSS FIXES; the BEGIN route's non-defect parts wait for R54 BEGIN PARTS.
const R54_FIXES: StringName = &"r54_fixes"  ## lane Q: world / enemy / room bug fixes, everywhere but the finale
const R54_MOVE_FIXES: StringName = &"r54_move_fixes"  ## lane M: movement BUGS (an eaten input, a snag, a stuck state)
const R54_MOVE_ASSISTS: StringName = &"r54_move_assists"  ## lane M: the feel numbers GG tries (OFF: GG's feel)
const R54_GAMEPLAY: StringName = &"r54_gameplay"  ## lane M: combat / checkpoint / retry consistency
const R54_BOSS_FIXES: StringName = &"r54_boss_fixes"  ## lane B: boss bug fixes (Desire: fixes only)
const R54_BOSS_POLISH: StringName = &"r54_boss_polish"  ## lane B: Rimefang / Sapheart / Eye / Serpent polish
const R54_UI: StringName = &"r54_ui"  ## lane Q (UI half): HUD, menus, text, prompts
const R54_BEGIN: StringName = &"r54_begin"  ## the BEGIN route's non-defect parts of the rows above (OFF: the showcase)
const R54_ENEMIES: StringName = &"r54_enemies"  ## lane E (GG live, 28 Nov 17:48): enemy attacks parryable at times, reworked attack clips, a new enemy type
const R54_FIXES_DEFAULT: bool = true  # Run 54 lead: ON at Build 1 (18:20): every repro re-run on main red OFF / green ON; Build 1's HALL walk PASS 89.3 s and BEGIN walk with the rows ON reached the ending in 932.6 s (its one fail is the Snow walk bot standing behind a cairn step after its first REAL hook swing: a bot route written for the old teleport, lane M); MIGRATIONS[17]
const R54_MOVE_FIXES_DEFAULT: bool = true  # Run 54 lead: ON at Build 1 (18:20): every repro re-run on main red OFF / green ON; Build 1's HALL walk PASS 89.3 s and BEGIN walk with the rows ON reached the ending in 932.6 s (its one fail is the Snow walk bot standing behind a cairn step after its first REAL hook swing: a bot route written for the old teleport, lane M); MIGRATIONS[17]
const R54_MOVE_ASSISTS_DEFAULT: bool = false
const R54_GAMEPLAY_DEFAULT: bool = true  # Run 54 lead: ON (18:22): M6 on main: the parry-catch probe 11 of 11 follow-up gold blows land OFF, 5 of 11 ON (the 5 sit inside the catch's 8-tick freeze); inert in the finale without R54 BOSS FIXES; death to control measured 0.50 s in 10 areas (no change); the BEGIN route's part waits for R54 BEGIN PARTS; MIGRATIONS[17]
const R54_BOSS_FIXES_DEFAULT: bool = true  # Run 54 lead: ON at Build 1 (18:20): every repro re-run on main red OFF / green ON; Build 1's HALL walk PASS 89.3 s and BEGIN walk with the rows ON reached the ending in 932.6 s (its one fail is the Snow walk bot standing behind a cairn step after its first REAL hook swing: a bot route written for the old teleport, lane M); MIGRATIONS[17]
const R54_BOSS_POLISH_DEFAULT: bool = true  # Run 54 lead: ON at Build 1 (18:20): every repro re-run on main red OFF / green ON; Build 1's HALL walk PASS 89.3 s and BEGIN walk with the rows ON reached the ending in 932.6 s (its one fail is the Snow walk bot standing behind a cairn step after its first REAL hook swing: a bot route written for the old teleport, lane M); MIGRATIONS[17]
const R54_UI_DEFAULT: bool = true  # Run 54 lead: ON (18:52): the UI probe's 24 stills OFF beside ON looked at (Tab: dim labels readable; F1: the pixel font, no second font; nothing overlaps), r54_q_ui_test red then green; never in the finale; MIGRATIONS[17]
# R58 begin
const R54_BEGIN_DEFAULT: bool = true  # ON by default since Run 58 (docs/goal58/OFF_ROWS_READ.md, OFF_ROWS_READ2.md: the BEGIN walk passes with all seven ON), MIGRATIONS[21]
# R58 end
const R54_ENEMIES_DEFAULT: bool = true  # Run 54 lead: ON (18:52, GG live 28 Nov 'more parriable at times'): the per-tick strip red beside gold looked at (same 36-tick tell and 11-tick strike, the rim / star / reach line in parry gold), r54_e_parry_test red then green, nobody parrying = Run 53 tick for tick; the Snow, the Wasteland, the Enemy Hall, the Trials; never the finale; the BEGIN showcase scenes wait for R54 BEGIN PARTS; MIGRATIONS[17]


static func register_r54() -> void:
	add_toggle("WORLD", R54_FIXES, "R54 FIXES", "ON (Run 54): the world's bugs fixed (rooms, enemies, hazards, joins). OFF: Run 53", R54_FIXES_DEFAULT)
	add_toggle("WORLD", R54_MOVE_FIXES, "R54 MOVE FIXES", "ON (Run 54): movement bugs fixed: eaten inputs, snags, stuck states. Your feel numbers are untouched. OFF: Run 53", R54_MOVE_FIXES_DEFAULT)
	add_toggle("WORLD", R54_MOVE_ASSISTS, "R54 MOVE ASSISTS", "ON (Run 54, for you to try): the forgiveness numbers from the research (coyote, buffers, corner correction). OFF (the default): your feel", R54_MOVE_ASSISTS_DEFAULT)
	add_toggle("WORLD", R54_GAMEPLAY, "R54 GAMEPLAY", "ON (Run 54): one rule for hurt, retry and checkpoints in the Snow and the Wasteland. OFF: Run 53", R54_GAMEPLAY_DEFAULT)
	add_toggle("SNOW BOSS", R54_BOSS_FIXES, "R54 BOSS FIXES", "ON (Run 54): boss bugs fixed (Desire: fixes only, nothing new). OFF: Run 53", R54_BOSS_FIXES_DEFAULT)
	add_toggle("SNOW BOSS", R54_BOSS_POLISH, "R54 BOSS POLISH", "ON (Run 54): Rimefang, the Eye and the Serpent polished (the Sapheart's part waits for R54 BEGIN PARTS). OFF: Run 53", R54_BOSS_POLISH_DEFAULT)
	add_toggle("WORLD", R54_UI, "R54 UI", "ON (Run 54): the UI audit's fixes: text size, contrast, overlaps, prompts that name the real key. OFF: Run 53", R54_UI_DEFAULT)
	add_toggle("WORLD", R54_ENEMIES, "R54 ENEMY ATTACKS", "ON (Run 54, your note of 28 Nov): enemies' heavy attacks are parryable at set times (a gold tell: parry it), reworked attack animations, a new enemy type in the Enemy Hall. OFF: Run 53", R54_ENEMIES_DEFAULT)
# R58 begin
	add_toggle("WORLD", R54_BEGIN, "R54 BEGIN PARTS", "ON (Run 54; the default since Run 58): the parts of the R54 rows that change how the BEGIN route looks or plays. OFF: only its bug fixes", R54_BEGIN_DEFAULT)
# R58 end


## A row's saved value with its R54 default as the fallback (where it acts is R54Scope's job).
static func r54_row(id: StringName) -> bool:
	var fb: bool = false
	match id:
		R54_FIXES: fb = R54_FIXES_DEFAULT
		R54_MOVE_FIXES: fb = R54_MOVE_FIXES_DEFAULT
		R54_MOVE_ASSISTS: fb = R54_MOVE_ASSISTS_DEFAULT
		R54_GAMEPLAY: fb = R54_GAMEPLAY_DEFAULT
		R54_BOSS_FIXES: fb = R54_BOSS_FIXES_DEFAULT
		R54_BOSS_POLISH: fb = R54_BOSS_POLISH_DEFAULT
		R54_UI: fb = R54_UI_DEFAULT
		R54_BEGIN: fb = R54_BEGIN_DEFAULT
		R54_ENEMIES: fb = R54_ENEMIES_DEFAULT
	return get_b(id, fb)
# R54 end


# R55 begin: the lead (Run 55). Five WORLD rows, OFF until the lead's look; a default flips in R55_*_DEFAULT (and MIGRATIONS[18]).
# Every R55 hunk in a shared file asks R55Scope (attack_sets / enemy_anim / new_enemies / world_art), never a row: no R55 row acts in the
# finale; on the BEGIN route (the showcase, frozen) the sets and the clips wait for R55 BEGIN PARTS, new enemies and world art never act there.
const R55_ATTACK_SETS: StringName = &"r55_attack_sets"  ## lane D: each enemy's learnable attack set (strings, gold by design, the edge-stop knock, tells)
const R55_ENEMY_ANIM: StringName = &"r55_enemy_anim"  ## lane A: the redrawn attack clips (a tell, a strike and a recovery of their own)
const R55_NEW_ENEMIES: StringName = &"r55_new_enemies"  ## lane N: the new enemy types (the Enemy Hall's entries; a room only through placements.json)
const R55_WORLD_ART: StringName = &"r55_world_art"  ## lane D (second half): repainted bands and props (OFF: painted scenery waits for GG's word)
const R55_BEGIN: StringName = &"r55_begin"  ## the showcase scenes' parts of the sets and the clips (OFF: the showcase)
const R55_ATTACK_SETS_DEFAULT: bool = true  # Run 55 lead: ON at Build 1 (01:50): the drive, the double snap and the pair looked at per tick in game, the front probe inside the 2-hit bar (stands still 2.0 / 1.7 a string, steps back = OFF, F on gold parries every one), S1 and W2 c ON = OFF at real damage, the edge repro red OFF / green ON; never the finale; the showcase scenes wait for R55 BEGIN PARTS; MIGRATIONS[18]
const R55_ENEMY_ANIM_DEFAULT: bool = true  # Run 55 lead: ON at Build 1 (01:50): the per-tick look in game beside Run 54 (the Trooper's upright slide -> a real lunge), every drawing of the four Wasteland sheets looked at, r55_a_anim_test + the OFF proofs green on main; the Snow, the Wasteland, the Enemy Hall, the Trials; never the finale; the showcase scenes wait for R55 BEGIN PARTS; MIGRATIONS[18]
const R55_NEW_ENEMIES_DEFAULT: bool = true  # Run 55 lead: ON at Build 1 (01:50): the Rime Fencer, the Rime Cantor and the Wire Sapper looked at per tick (Enemy Hall B / N / M); the Fencer's one room placement on the Cairn Trail after its balance (own cost 0.40 a meeting, S2 ON 1.80 beside OFF 2.20); never the showcase route, never the finale; MIGRATIONS[18]
# R58 begin
const R55_WORLD_ART_DEFAULT: bool = true  # ON by default since Run 58 (docs/goal58/OFF_ROWS_READ.md, OFF_ROWS_READ2.md: the BEGIN walk passes with all seven ON), MIGRATIONS[21]
# R58 end
# R58 begin
const R55_BEGIN_DEFAULT: bool = true  # ON by default since Run 58 (docs/goal58/OFF_ROWS_READ.md, OFF_ROWS_READ2.md: the BEGIN walk passes with all seven ON), MIGRATIONS[21]
# R58 end


static func register_r55() -> void:
	add_toggle("WORLD", R55_ATTACK_SETS, "R55 ATTACK SETS", "ON (Run 55): each Snow and Wasteland enemy fights by a set you can learn: strings, a gold beat placed by design, a knock that stops at a ledge. OFF: Run 54 (every 2nd heavy attack gold)", R55_ATTACK_SETS_DEFAULT)
	add_toggle("WORLD", R55_ENEMY_ANIM, "R55 ENEMY ANIM", "ON (Run 55): the enemies' redrawn attack animations (a wind-up, a strike and a recovery of their own). OFF: Run 54's drawings", R55_ENEMY_ANIM_DEFAULT)
	add_toggle("WORLD", R55_NEW_ENEMIES, "R55 NEW ENEMIES", "ON (Run 55): the new enemy types (in the Enemy Hall; in a room only once placed). OFF: none of them exists in play", R55_NEW_ENEMIES_DEFAULT)
# R58 begin
	add_toggle("WORLD", R55_WORLD_ART, "R55 WORLD ART", "ON (Run 55, for you to judge; the default since Run 58): the Frozen Falls' repainted bands and the trail's block right of the hut. OFF: Run 54", R55_WORLD_ART_DEFAULT)
# R58 end
# R58 begin
	add_toggle("WORLD", R55_BEGIN, "R55 BEGIN PARTS", "ON (Run 55; the default since Run 58): the Forest enemies' new clips and attack sets. OFF: Run 54", R55_BEGIN_DEFAULT)
# R58 end


## A row's saved value with its R55 default as the fallback (where it acts is R55Scope's job).
static func r55_row(id: StringName) -> bool:
	var fb: bool = false
	match id:
		R55_ATTACK_SETS: fb = R55_ATTACK_SETS_DEFAULT
		R55_ENEMY_ANIM: fb = R55_ENEMY_ANIM_DEFAULT
		R55_NEW_ENEMIES: fb = R55_NEW_ENEMIES_DEFAULT
		R55_WORLD_ART: fb = R55_WORLD_ART_DEFAULT
		R55_BEGIN: fb = R55_BEGIN_DEFAULT
	return get_b(id, fb)
# R55 end


# R56 begin: the lead (Run 56). Six WORLD rows, OFF until the meters and the lead's look (docs/goal56/ANSWERS.md 12); a default flips in
# R56_*_DEFAULT (and MIGRATIONS[19]). Every R56 hunk in a shared file asks R56Scope (tutorial / ghost / recap / backgrounds / anim / assets),
# never a row: no R56 row acts in the finale; the lesson format acts only in the starting tutorial's places (home, the town, the yard, the Forest).
const R56_TUTORIAL: StringName = &"r56_tutorial"  ## lane T: the starting tutorial as lesson screens (one input a screen, a cap for every step, the twice-gate, the safe return, the first meetings)
const R56_GHOST: StringName = &"r56_ghost"  ## lane T: the silhouette that shows a move (two lessons only; lives inside the lesson format)
const R56_RECAP: StringName = &"r56_recap"  ## lane T: the recap stretch before the Sapheart's approach
const R56_BACKGROUNDS: StringName = &"r56_backgrounds"  ## lane B: the new painted bands and landmarks of the first minutes' places (a place is switched by its data file)
const R56_ANIM: StringName = &"r56_anim"  ## lane A: the first minutes' animation (the yard's reactions, the first enemies' own clips, idles, living places)
const R56_ASSETS: StringName = &"r56_assets"  ## lane P (GG live, 29 Nov 15:47): assets, foreground and background elements and tiles improved, moved or changed in the other areas
const R56_TUTORIAL_DEFAULT: bool = false
const R56_GHOST_DEFAULT: bool = false
const R56_RECAP_DEFAULT: bool = false
const R56_BACKGROUNDS_DEFAULT: bool = true  # Run 56 lead: ON at Build 1 (19:07): the lead's ON beside OFF look at 1x: every asset fix better and none worse (the Wasteland's W5 ground and mast, the road's threads, props and gorge, the Cairnspire card); the town's sky = the dead god's face past the roofs, better at three camera spots; the evening's night sky better; the six OFF proofs green; the BEGIN walk with the rows ON PASS 876.6 s, 0 fails, no new ASSIST; never the finale
const R56_ANIM_DEFAULT: bool = true  # Run 56 lead: ON at the final (19:52): the lead's per-tick look in game beside today's (Corvin seated: two drawings held 26-40 ticks -> six on rigid parts, legs and stool unchanged, none over 12 ticks; the town's people 20 -> 12; the Mawroot's and the Bloom's idles 14 / 15 -> 12 with their own drawings); the walk with the row ON PASS 300 s, 0 ASSISTs; r56_a_idle / enemy_idle tests seen red; never the finale
const R56_ASSETS_DEFAULT: bool = true  # Run 56 lead: ON at Build 1 (19:07): the lead's ON beside OFF look at 1x: every asset fix better and none worse (the Wasteland's W5 ground and mast, the road's threads, props and gorge, the Cairnspire card); the town's sky = the dead god's face past the roofs, better at three camera spots; the evening's night sky better; the six OFF proofs green; the BEGIN walk with the rows ON PASS 876.6 s, 0 fails, no new ASSIST; never the finale


static func register_r56() -> void:
	add_toggle("WORLD", R56_TUTORIAL, "R56 TUTORIAL", "ON (Run 56): the starting tutorial as lesson screens: one new move per screen, a key cap for every step, the way on opens when you have done the move twice, a fall puts you back at once. OFF: Run 55's opening exactly", R56_TUTORIAL_DEFAULT)
	# R56 GHOST and R56 RECAP are NOT registered: neither was built (the ghost dropped at 16:52 by RESEARCH2 3.4, the Forest's recap at 19:18 by the clock). Their ids stay so a saved value or a test pin is harmless; R56Scope.ghost() / recap() answer false.
	add_toggle("WORLD", R56_BACKGROUNDS, "R56 BACKGROUNDS", "ON (Run 56): the dead god's face stands past the roofs in the town (dusk) and in the evening scene (night). OFF: Run 55's flat skies", R56_BACKGROUNDS_DEFAULT)
	add_toggle("WORLD", R56_ANIM, "R56 FIRST-MINUTES ANIM", "ON (Run 56): the yard's post, sack and dummy answer a hit, the first enemies have clips of their own, people who stand still breathe, small things move in each place. OFF: Run 55", R56_ANIM_DEFAULT)
	add_toggle("WORLD", R56_ASSETS, "R56 ASSET POLISH", "ON (Run 56, your note of 29 Nov): the Wasteland's W5 ground and its mast's lookout, the road's regrouped props and gorge, the Cairnspire card's painted night. OFF: Run 55", R56_ASSETS_DEFAULT)


## A row's saved value with its R56 default as the fallback (where it acts is R56Scope's job).
static func r56_row(id: StringName) -> bool:
	var fb: bool = false
	match id:
		R56_TUTORIAL: fb = R56_TUTORIAL_DEFAULT
		R56_GHOST: fb = R56_GHOST_DEFAULT
		R56_RECAP: fb = R56_RECAP_DEFAULT
		R56_BACKGROUNDS: fb = R56_BACKGROUNDS_DEFAULT
		R56_ANIM: fb = R56_ANIM_DEFAULT
		R56_ASSETS: fb = R56_ASSETS_DEFAULT
	return get_b(id, fb)
# R56 end
# R57 begin


# The lead (Run 57). Three rows, OFF until the claims, the walks and the lead's look (docs/goal57/ANSWERS.md 9); a default flips in
# R57_*_DEFAULT (and MIGRATIONS[20]) through tools/r57/flip.py. The rows are registered at setup by R57Scope (game/world/r57/r57_scope.gd);
# every R57 hunk in a shared file asks R57Scope (boss_on / wasteland_boss / no_fall / moonshot), never a row: no R57 row acts in the finale.
const R57_BOSS_DEFAULT: bool = true  # Run 57 lead: ON at Build 1 (03:38, 30 Nov) by the rule written before the run (ANSWERS 9): the OFF proofs green; BEGIN (910.7 s, the baseline's seven Snow ASSISTs only), the boss, the Hall's gate, the den and the Trials walks PASS with both rows ON; the three claims met on 24 fights at real damage (15 of 24, 123-125 s, every phase >= 29 %, 0 deaths without the killing move's tell); the lead's per-tick look beside the Eye's film: better at every shared moment, worse at none; the no-fall chain read from the spar to the Forest with no broken beat
const R57_NO_FALL_DEFAULT: bool = true  # Run 57 lead: ON at Build 1 (03:38, 30 Nov) by the rule written before the run (ANSWERS 9): the OFF proofs green; BEGIN (910.7 s, the baseline's seven Snow ASSISTs only), the boss, the Hall's gate, the den and the Trials walks PASS with both rows ON; the three claims met on 24 fights at real damage (15 of 24, 123-125 s, every phase >= 29 %, 0 deaths without the killing move's tell); the lead's per-tick look beside the Eye's film: better at every shared moment, worse at none; the no-fall chain read from the spar to the Forest with no broken beat
const R57_MOONSHOT_DEFAULT: bool = false  # Run 57 lead: OFF since 04:58 (30 Nov): it was ON from 04:14 to 04:58 by the brief's rule and a first reading (16 of 24); a later reading on D head 6 + W head 7 showed the leap at 24 of 97 hits and 10 of 13 deaths with it ON against 11 hits and 1 of 12 deaths with it OFF on the same code (the pieces lie in the middle and the fight drifts to the end pockets, where the leap covers the whole floor): in the bands by the letter, not by the claim's intent; OFF is the measured state (12 of 24, 117-132 s, deaths spread over five moves)
const R57_LINES_DEFAULT: bool = false
# R57 end
# R58 begin


# The lead (Run 58). Three rows, OFF at step 0; ON by default is the default (the brief's ANSWERS 2): a row goes ON at a build when its OFF
# proof is green, the walks pass with it ON and the lead's look finds it not worse; a default flips in R58_*_DEFAULT (and MIGRATIONS[21])
# through tools/r58/flip.py. The rows are registered at setup by R58Scope (game/world/r58/r58_scope.gd); every R58 hunk in a shared file
# asks R58Scope (tutorial / boss_std / flow / area), never a row: no R58 row acts in the finale.
const R58_TUTORIAL_DEFAULT: bool = true  # Run 58 lead: GG 30 Nov 08:14; the four checks: (a) 60 of 60 lazy-bot cases stopped, (b) the novice bot finished without losing a lesson, 0 script errors, the whole BEGIN walk PASS 972.1 s with it ON (0 new ASSISTs); (c) length and (d) readers are fixed while ON
const R58_BOSS_STD_DEFAULT: bool = true  # Run 58 lead: the Rot Serpent to the standard and Rimefang's lit entrance and body that stays: the per-tick look passed, the Forest-boss walk PASS with it ON (worst frame 151 ms vs 225 OFF), no tick, path or hurtbox change; the three older boss-death tests pin both sides
const R58_FLOW_DEFAULT: bool = true  # Run 58 lead: the retry, skip and card changes: death to control 1.1-1.5 s at every boss (was 2.0-3.3), prompts passed the lead's look, the first10 walk PASS with it ON
const R58_RIDGE_DEFAULT: bool = true  # Run 58 lead: the Snow Ridge's new bands: two blind judges chose it in 12 of 12 pairs (hidden order), the hero easier to see; the Snow walk with it ON: 0 new ASSISTs, worst frame 177 ms vs 211 OFF; the aurora's lit_at identical; no layout change
# R58 end
# R59 begin


# The lead (Run 59). Six rows, OFF at step 0; a row goes ON at a build when its OFF proof is green, the walks pass with it ON and the lead's
# look finds it not worse; a default flips in R59_*_DEFAULT (and MIGRATIONS[22]) through tools/r59/flip.py. The rows are registered at setup by
# R59Scope (game/world/r59/r59_scope.gd); every R59 hunk in a shared file asks R59Scope (tutorial / fades / talk_key / title / path /
# final_boss), never a row.
const R59_TUTORIAL_DEFAULT: bool = true  # Run 59 lead: lead 22:54: the lead's look passed all 11 rooms; title + PATH panel final heads; suites on the new default
const R59_FADES_DEFAULT: bool = true  # Run 59 lead: flip helper side branch: Space never advances dialogue (N13) + short fades (N12); suites on the new default
const R59_TALK_KEY_DEFAULT: bool = true  # Run 59 lead: flip helper side branch: Space never advances dialogue (N13) + short fades (N12); suites on the new default
const R59_TITLE_DEFAULT: bool = true  # Run 59 lead: lead 22:54: the lead's look passed all 11 rooms; title + PATH panel final heads; suites on the new default
const R59_PATH_DEFAULT: bool = true  # Run 59 lead: lead 22:54: the lead's look passed all 11 rooms; title + PATH panel final heads; suites on the new default
const R59_FINAL_BOSS_DEFAULT: bool = true  # Run 60 lead: Run 60 defaults (GG, 30 Nov + 1 Dec: the first five minutes, the final boss, the frame, sound effects, the music)
# R59 end
# R60 begin
# The lead (Run 60). Six rows, OFF at step 0; a default flips in R60_*_DEFAULT (and MIGRATIONS[23]) through tools/r60/flip.py. The rows are
# registered at setup by R60Scope (game/world/r60/r60_scope.gd); every R60 hunk in a shared file asks R60Scope (opening / frame / checkpoints /
# upgrades / sfx / music), never a row.
const R60_OPENING_DEFAULT: bool = true  # Run 60 lead: Run 60 defaults (GG, 30 Nov + 1 Dec: the first five minutes, the final boss, the frame, sound effects, the music)
const R60_FRAME_DEFAULT: bool = true  # Run 60 lead: Run 60 defaults (GG, 30 Nov + 1 Dec: the first five minutes, the final boss, the frame, sound effects, the music)
const R60_CHECKPOINTS_DEFAULT: bool = true  # Run 60 lead: Run 60 defaults (GG, 30 Nov + 1 Dec: the first five minutes, the final boss, the frame, sound effects, the music)
const R60_UPGRADES_DEFAULT: bool = true  # Run 60 lead: Run 60 defaults (GG, 30 Nov + 1 Dec: the first five minutes, the final boss, the frame, sound effects, the music)
const R60_SFX_DEFAULT: bool = true  # Run 60 lead: Run 60 defaults (GG, 30 Nov + 1 Dec: the first five minutes, the final boss, the frame, sound effects, the music)
const R60_MUSIC_DEFAULT: bool = true  # Run 60 lead: Run 60 defaults (GG, 30 Nov + 1 Dec: the first five minutes, the final boss, the frame, sound effects, the music)
# R60 end
# R61 begin
# The lead (Run 61). Eight rows, OFF at step 0; a default flips in R61_*_DEFAULT (and MIGRATIONS[24]) through tools/r61/flip.py. The rows are
# registered at setup by R61Scope (game/world/r61/r61_scope.gd); every R61 hunk in a shared file asks R61Scope (yard / menu / death / feel /
# no_choice / route / snow / sfx), never a row.
const R61_YARD_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_MENU_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_DEATH_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_FEEL_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_NO_CHOICE_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_ROUTE_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_SNOW_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_SFX_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
const R61_SONGS_DEFAULT: bool = true  # Run 61 lead: Run 61 flip proof
# R61 end
# R62 begin
# The lead (Run 62). Seven rows, OFF at step 0; a default flips in R62_*_DEFAULT (and MIGRATIONS[25]) through tools/r62/flip.py. The rows are
# registered at setup by R62Scope (game/world/r62/r62_scope.gd); every R62 hunk in a shared file asks R62Scope (no_dialogue / titles / map /
# concise / boss_ends / dash_key / sling), never a row.
const R62_NO_DIALOGUE_DEFAULT: bool = true  # Run 62 lead: Run 62 flip proof (r62flip): all seven R62 rows ON by default
const R62_TITLES_DEFAULT: bool = true  # Run 62 lead: Run 62 flip proof (r62flip): all seven R62 rows ON by default
const R62_MAP_DEFAULT: bool = true  # Run 62 lead: Run 62 flip proof (r62flip): all seven R62 rows ON by default
const R62_CONCISE_DEFAULT: bool = true  # Run 62 lead: Run 62 flip proof (r62flip): all seven R62 rows ON by default
const R62_BOSS_ENDS_DEFAULT: bool = true  # Run 62 lead: Run 62 flip proof (r62flip): all seven R62 rows ON by default
const R62_DASH_KEY_DEFAULT: bool = true  # Run 62 lead: Run 62 flip proof (r62flip): all seven R62 rows ON by default
const R62_SLING_DEFAULT: bool = true  # Run 62 lead: Run 62 flip proof (r62flip): all seven R62 rows ON by default
# R62 end
# R63 begin
# The lead (Run 63). Twelve rows, OFF at step 0; a default flips in R63_*_DEFAULT (and MIGRATIONS[26]) through tools/r63/flip.py. The rows are
# registered at setup by R63Scope (game/world/r63/r63_scope.gd); every R63 hunk in a shared file asks R63Scope (combat / three_weapons / yard /
# snow / wasteland / beacons / light / boss_fs / boss_wh / last_fight / grades / profile), never a row.
const R63_COMBAT_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_THREE_WEAPONS_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_YARD_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_SNOW_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_WASTELAND_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_BEACONS_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_LIGHT_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_BOSS_FS_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_BOSS_WH_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_LAST_FIGHT_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_GRADES_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_PROFILE_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
# R63S begin: lane S (sound and music add-on): R63 SMOOTH / SONGS (MUSIC), R63 SFX / STEPS ALL / AMBIENCE (SOUND), OFF until the flip
const R63_SMOOTH_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_SONGS_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_SFX_DEFAULT: bool = true  # Run 63 lead: flip proof on r63flip (helper, 2 Dec)
const R63_STEPS_ALL_DEFAULT: bool = false
const R63_AMBIENCE_DEFAULT: bool = false
# R63S end
# R63 end
# R64 begin
# Run 64 (lane R at setup). Two rows, OFF at step 0; the lead flips a default in R64_*_DEFAULT (and MIGRATIONS[27], SAVE_VERSION 27) at 3:05. The
# rows are registered at setup by R64Scope (game/world/r64/r64_scope.gd); every R64 hunk in a shared file asks R64Scope (polish / contact), never a row.
const R64_POLISH_DEFAULT: bool = true  # Run 64 lead: Run 64 flip: GG's 07:56 words; every head merged green; contact at the fallback
const R64_CONTACT_DEFAULT: bool = true  # Run 64 lead: Run 64 flip: GG's 07:56 words; every head merged green; contact at the fallback
# R64 end
