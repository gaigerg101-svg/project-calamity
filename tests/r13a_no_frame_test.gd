extends GdUnitTestSuite
## Run 13 lane A (contract 5): with no FallFrame the hero is byte for byte the old hero. Six tapes (run and turn, jumps, air dash, wall kick, the
## grapple, sword and parry in the air) are played on the real hero and every logged value of every tick is compared with a golden log recorded on
## hero.gd BEFORE the fall hooks went in (commit 0bc09343). A second test reads hero.gd: every line that touches fall_frame is behind a null guard.
##
## To re-record after a change to movement that was MEANT to change it: `--r13a-record` on the command line (or RECORD = true), then read the diff.

const GOLDEN: String = "res://tests/golden/r13a_no_frame.json"
const FLOOR_Y: float = MoveKit.FLOOR_Y
const RECORD: bool = false

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	_r61_pin_rows()  # Run 61 flip proof
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _tapes() -> Dictionary:
	return {
		"run_turn": MoveKit.tape(120, {"move_right": [[0, 50]], "move_left": [[50, 100]]}, {"preset": "crisp"}),
		"jumps": MoveKit.tape(140, {"jump": [[5, 28], [40, 44], [90, 94]], "move_right": [[0, 140]], "move_down": [[60, 75]]}, {"preset": "crisp", "relics": ["sigh"]}),
		"air_dash": MoveKit.tape(110, {"jump": [[5, 25]], "dash": [[25, 28], [70, 73]], "move_right": [[0, 60]]}, {"preset": "crisp", "relics": ["sigh"]}),
		"wall_kick": MoveKit.tape(160, {"move_right": [[0, 70]], "jump": [[24, 40], [62, 80]], "move_left": [[70, 130]]}, {"preset": "crisp", "wall": true}),
		"grapple": MoveKit.tape(120, {"grapple": [[10, 13]], "jump": [[60, 80]], "move_right": [[80, 120]]}, {"preset": "crisp", "relics": ["line"], "mouse": [[0, 120, 110.0, -60.0]], "wall": true}),
		"attack_air": MoveKit.tape(130, {"jump": [[5, 30]], "attack_a": [[15, 18], [50, 53]], "parry": [[80, 83]], "move_right": [[0, 130]]}, {"preset": "crisp", "mouse": [[0, 130, 60.0, -20.0]]}),
	}


func _play(tape: Dictionary) -> Array[Dictionary]:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	if bool(tape.get("wall", false)):
		MoveKit.box(_hero.get_parent(), Rect2(150, 100, 60, 400))
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), tape)
	MoveKit.drop(_hero)
	_hero = null
	await get_tree().physics_frame
	return rows


func test_no_frame_matches_the_old_hero_exactly() -> void:
	var record: bool = RECORD or OS.get_cmdline_user_args().has("--r13a-record") or OS.has_environment("R13A_RECORD")
	var tapes: Dictionary = _tapes()
	var got: Dictionary = {}
	for k: String in tapes:
		var rows: Array[Dictionary] = await _play(tapes[k] as Dictionary)
		got[k] = rows
	var text: String = JSON.stringify(got)
	if record:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/golden"))
		var f: FileAccess = FileAccess.open(GOLDEN, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		print("R13A NO FRAME: recorded %d bytes" % text.length())
		return
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN)) as Dictionary
	var now: Dictionary = JSON.parse_string(text) as Dictionary
	var ticks: int = 0
	for k: String in want:
		var a: Array = want[k] as Array
		var b: Array = now[k] as Array
		assert_int(b.size()).override_failure_message("tape %s: %d rows, golden has %d" % [k, b.size(), a.size()]).is_equal(a.size())
		for i: int in mini(a.size(), b.size()):
			ticks += 1
			if a[i] != b[i]:
				assert_str(JSON.stringify(b[i])).override_failure_message("tape %s tick %d\n now   %s\n gold  %s" % [k, i, JSON.stringify(b[i]), JSON.stringify(a[i])]).is_equal(JSON.stringify(a[i]))
				return
	print("R13A NO FRAME: %d ticks on %d tapes equal the golden log" % [ticks, want.size()])


## Every line of hero.gd that names fall_frame is either the declaration or is guarded by a null check on that line or the line above.
func test_every_hook_is_behind_a_null_guard() -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string("res://game/actors/hero.gd").split("\n")
	var hooks: int = 0
	for i: int in lines.size():
		var l: String = lines[i]
		if not l.contains("fall_frame") or l.strip_edges().begins_with("##") or l.begins_with("var fall_frame"):
			continue
		hooks += 1
		var guarded: bool = l.contains("fall_frame != null") or l.contains("fall_frame == null") or (i > 0 and lines[i - 1].contains("fall_frame != null"))
		assert_bool(guarded).override_failure_message("hero.gd line %d has an unguarded hook: %s" % [i + 1, l]).is_true()
	print("R13A NO FRAME: %d guarded hook lines" % hooks)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_feel"]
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


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_combat"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false
