extends GdUnitTestSuite
## The movement presets (night doc 6.1; Day 01 adds Classic; Day 02 puts Crisp back as the default): files, default, cycling, and that D2 Port IS
## the ported values.

const PRESET_DIR: String = "res://data/tuning/presets/"

var _hero: Hero


func before_test() -> void:
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE is ON by default: F1 / F2 / F3 answer only with TEST MODE; this suite presses them as keys


func after_test() -> void:
	Loadout.test_mode = false  # Run 59 flip: restored (pinned in before_test)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Hero.default_preset = Hero.DEFAULT_PRESET


func _load(id: String) -> TuningData:
	return load(PRESET_DIR + id + ".tres") as TuningData


func test_all_three_presets_load_and_have_names() -> void:
	assert_str(_load("d2_port").preset_name).is_equal("D2 Port")
	assert_str(_load("crisp").preset_name).is_equal("Crisp")
	assert_str(_load("momentum").preset_name).is_equal("Momentum")
	assert_str(_load("classic").preset_name).is_equal("Classic")
	# Day 01: the F3 order is Classic -> Crisp -> Momentum -> D2 Port (was D2 Port -> Crisp -> Momentum; Classic is new and first)
	assert_array(Hero.PRESETS).is_equal(["classic", "crisp", "momentum", "d2_port"])
	assert_str(Hero.DEFAULT_PRESET).is_equal("crisp")


## d2_port.tres must hold exactly the values of data/tuning/hero.tres (the protected D2 port).
func test_d2_port_equals_the_ported_hero_tres() -> void:
	var port: TuningData = load(Hero.TUNING_PATH) as TuningData
	var preset: TuningData = _load("d2_port")
	var checked: int = 0
	for p: Dictionary in port.get_property_list():
		if (int(p["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var key: String = String(p["name"])
		if key in ["script", "sources", "preset_name", "resource_name", "resource_path", "resource_local_to_scene"]:
			continue
		# the dash (new base move) and the brake are not in hero.tres, so the port has their script defaults
		if key.begins_with("dash_") and key not in ["dash_speed_mult", "dash_start_frac", "dash_f"]:
			continue
		if key == "brake_mult":
			assert_float(preset.brake_mult).is_equal(1.0)
			continue
		# Day 01 fields (not in hero.tres): the D2 Port keeps the curved jump and the plain air turn
		if key in ["jump_sustain_f", "jump_sustain_px_f", "air_brake_mult"] or key.begins_with("grapple_"):
			continue
		assert_that(preset.get(key)).override_failure_message("d2_port.%s differs from hero.tres" % key).is_equal(port.get(key))
		checked += 1
	assert_int(checked).is_greater(45)


func test_crisp_and_momentum_numbers() -> void:
	var c: TuningData = _load("crisp")
	c.derive()
	assert_int(c.jumpsquat_f).is_equal(0)
	assert_int(c.landing_lag_f).is_equal(0)
	assert_float(c.run_speed_px_s).is_equal(240.0)  # 4 px/f
	assert_float(c.brake_mult).is_equal(2.0)
	assert_float(c.dash_speed_mult).is_equal(1.0)  # run-start burst off
	assert_int(c.dash_f).is_equal(0)
	assert_int(c.skid_f).is_equal(0)
	assert_int(c.fh_airtime_f).is_equal(42)  # Demo 2 jump kept
	var m: TuningData = _load("momentum")
	m.derive()
	assert_float(m.run_speed_px_s).is_equal(300.0)  # 5 px/f, whole
	assert_float(fmod(m.run_speed_px_s, 60.0)).is_equal(0.0)
	assert_float(fmod(c.run_speed_px_s, 60.0)).is_equal(0.0)
	assert_float(m.ground_friction_px_s2).is_less(c.ground_friction_px_s2)  # a touch of slide
	# GG 18 Nov (after Run 31: "the dash sends you way too far"): Crisp, Classic and Momentum dash ~2 bodies in 8 f; D2 Port keeps Demo 2's record
	for id: String in Hero.PRESETS:
		var t: TuningData = _load(id)
		var d: float = t.dash_distance_px(t.run_speed_px_s * TuningData.DT)
		assert_float(d / t.body_px).override_failure_message("%s dash is %.1f bodies" % [id, d / t.body_px]).is_between(1.6, 3.5)
		assert_int(t.dash_len_f).is_between(8, 14)
		assert_int(t.dash_invuln_f).is_equal(4)
		assert_int(t.dash_cd_f).is_between(14, 20)
		assert_int(t.dash_tap_f).is_between(12, 15)


## Day 02: the default is Crisp (GG: "crisp movement feels good"); F3 cycles Classic -> Crisp -> Momentum -> D2 Port -> Classic.
func test_hero_defaults_to_crisp_and_cycles_through_all_four() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	await get_tree().physics_frame
	assert_str(_hero.preset_id).is_equal("crisp")
	assert_str(_hero.tuning.preset_name).is_equal("Crisp")
	assert_float(_hero.tuning.run_speed_px_s).is_equal(240.0)
	assert_str(_hero.cycle_preset()).is_equal("momentum")
	assert_float(_hero.tuning.run_speed_px_s).is_equal(300.0)
	assert_str(_hero.cycle_preset()).is_equal("d2_port")
	assert_float(_hero.tuning.run_speed_px_s).is_equal(208.0)
	assert_str(_hero.cycle_preset()).is_equal("classic")
	assert_float(_hero.tuning.run_speed_px_s).is_equal(180.0)
	assert_str(_hero.cycle_preset()).is_equal("crisp")
	assert_float(_hero.tuning.run_speed_px_s).is_equal(240.0)
	# the suites put the static default back to the real default
	MoveKit.drop(_hero)
	_hero = null
	assert_str(Hero.default_preset).is_equal("crisp")


## Day 01: a tape FILE without a "preset" key was made when Crisp was the default, so it replays on Crisp; a tape that
## names a preset keeps it; an inline test tape without one follows Hero.default_preset as before.
func test_old_tape_files_without_a_preset_replay_on_crisp() -> void:
	var path: String = "user://test_tape_no_preset.json"
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "old", "length": 3, "holds": {}}))
	f.close()
	var old: Dictionary = Bridge.load_tape(path)  # pushes a warning: it names no preset
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_str(String(old["preset"])).is_equal("crisp")
	assert_str(String(Bridge.load_tape("res://tests/tapes/lab/07_dash.json")["preset"])).is_equal("crisp")
	var named: Dictionary = Bridge.load_tape("res://tests/tapes/lab/01_run_skid.json")
	assert_str(String(named["preset"])).is_equal("d2_port")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "classic")
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(3, {}))
	assert_str(String(rows[2]["preset"])).is_equal("classic")


## Review fix (Day 01 wave close): a tape file with no "preset" silently played on Crisp, and new Day 01 tapes did too.
## Every tape file must name its preset. LEGACY lists builder 3's combat tapes that still have none (sent to builder 3 and
## main at 11:20 with the request to pick a preset and recapture); a tape leaves the list once it names one, and no new
## tape may join it.
const LEGACY_NO_PRESET: Array[String] = [
	"combat/arcanum_burst.json", "combat/arcanum_casts.json", "combat/brooch_parry.json", "combat/dash_through_red.json",
	"combat/dps_arcanum_ideal.json", "combat/dps_arcanum_outside.json", "combat/dps_ferrum_ideal.json",
	"combat/dps_ferrum_outside.json", "combat/dps_sagitta_charge.json", "combat/dps_sagitta_ideal.json",
	"combat/dps_sagitta_outside.json", "combat/dps_umbra_ideal.json", "combat/dps_umbra_outside.json",
	"combat/ferrum_air.json", "combat/ferrum_combo.json", "combat/ferrum_dash.json", "combat/ferrum_pogo.json",
	"combat/ferrum_up.json", "combat/hold_arcanum.json", "combat/hold_ferrum.json", "combat/hold_sagitta.json",
	"combat/parry_gold.json", "combat/parry_gold_late.json", "combat/parry_probe_gold.json", "combat/parry_red.json",
	"combat/sagitta_shots.json", "combat/umbra_dash.json", "combat/umbra_dive.json", "combat/umbra_flurry.json",
	"combat/umbra_up.json", "combat/vial_pour.json",
]


func _tape_files(dir: String, rel: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(rel + f)
	for d: String in DirAccess.get_directories_at(dir):
		_tape_files(dir + d + "/", rel + d + "/", out)


func test_every_tape_file_names_its_preset() -> void:
	var files: Array[String] = []
	_tape_files("res://tests/tapes/", "", files)
	assert_int(files.size()).is_greater(40)
	var missing: Array[String] = []
	for rel: String in files:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/tapes/" + rel))
		if parsed is Dictionary and not (parsed as Dictionary).has("preset") and not (rel in LEGACY_NO_PRESET):
			missing.append(rel)
		if parsed is Dictionary and (parsed as Dictionary).has("preset"):
			assert_bool(String((parsed as Dictionary)["preset"]) in Hero.PRESETS) \
				.override_failure_message("%s names an unknown preset" % rel).is_true()
	assert_array(missing).override_failure_message("tapes with no preset (they would play on Crisp): %s" % [missing]).is_empty()


## Review fix (wave close): the over-speed bleed (Classic) must not change D2 Port, whose run-start burst (1.15 x 208) decays
## back to the run speed at its ported accel 1226.7 px/s^2 (20.4 px/s a tick: 239.2 -> 218.8 -> 208), not at its friction.
func test_d2_port_run_start_burst_decays_at_its_ported_accel() -> void:
	assert_bool(_load("d2_port").overspeed_bleed).is_false()
	assert_bool(_load("crisp").overspeed_bleed).is_false()
	assert_bool(_load("classic").overspeed_bleed).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "d2_port")
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(40, {"move_right": [[2, 40]]}, {"preset": "d2_port"}))
	var acc: float = _hero.tuning.ground_accel_px_s2 / 60.0
	var bled: int = 0
	for i: int in range(1, rows.size()):
		var v0: float = float(rows[i - 1]["vx"])
		var v1: float = float(rows[i]["vx"])
		if String(rows[i]["state"]) == "run" and v0 > 208.01:
			assert_float(v0 - v1).override_failure_message("row %d bled %.2f px/s" % [i, v0 - v1]).is_less_equal(acc + 0.01)
			bled += 1
	assert_int(bled).is_greater_equal(2)  # the friction rate (32 px/s a tick) would take it back in one tick


func test_a_tape_can_name_its_preset() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(5, {}, {"preset": "momentum"}))
	assert_int(rows.size()).is_equal(5)
	MoveKit.drop(_hero)
	# a hero created while a tape with a preset plays picks that preset
	Bridge.play(MoveKit.tape(5, {}, {"preset": "d2_port"}))
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	assert_str(_hero.preset_id).is_equal("d2_port")
	Bridge.stop()


func _panel() -> TuningPanel:
	var panel: TuningPanel = TuningPanel.new()
	panel.hero = _hero
	_hero.get_parent().add_child(panel)
	return panel


func _key(code: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	e.echo = echo
	return e


## Review round 1, item 6: the real key event goes through the panel's key handler (not just the constant).
func test_the_f3_key_event_cycles_the_preset_and_the_panel_names_it() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	var panel: TuningPanel = _panel()
	await get_tree().physics_frame
	assert_str(_hero.preset_id).is_equal("crisp")
	panel._unhandled_key_input(_key(KEY_F3))
	assert_str(_hero.preset_id).is_equal("momentum")
	assert_that(panel.get_child(panel.get_child_count() - 1) is Label).is_true()
	panel._unhandled_key_input(_key(KEY_F3))
	assert_str(_hero.preset_id).is_equal("d2_port")
	# a release and an OS key repeat do nothing
	panel._unhandled_key_input(_key(KEY_F3, false))
	panel._unhandled_key_input(_key(KEY_F3, true, true))
	assert_str(_hero.preset_id).is_equal("d2_port")
	# the same keycode is what the panel advertises
	assert_int(TuningPanel.PRESET_KEY).is_equal(KEY_F3)
	# a different key does not cycle
	panel._unhandled_key_input(_key(KEY_F5))
	assert_str(_hero.preset_id).is_equal("d2_port")


func test_the_f4_key_event_toggles_physics_interpolation_and_it_is_off_by_default() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	var panel: TuningPanel = _panel()
	await get_tree().physics_frame
	assert_bool(get_tree().physics_interpolation).is_false()
	panel._unhandled_key_input(_key(KEY_F4))
	assert_bool(get_tree().physics_interpolation).is_true()
	panel._unhandled_key_input(_key(KEY_F4, true, true))  # key repeat: ignored
	assert_bool(get_tree().physics_interpolation).is_true()
	panel._unhandled_key_input(_key(KEY_F4))
	assert_bool(get_tree().physics_interpolation).is_false()
	assert_int(TuningPanel.INTERP_KEY).is_equal(KEY_F4)


## Review round 1, item 1: tapes and logs carry the movement preset, so replay and live play match.
func test_a_recorded_tape_stores_the_preset_it_was_made_under() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "momentum")
	await get_tree().physics_frame
	assert_str(_hero.preset_id).is_equal("momentum")
	Bridge.start_recording()
	for i: int in 4:
		await get_tree().physics_frame
	var path: String = Bridge.stop_recording()
	var saved: Dictionary = Bridge.load_tape(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_str(String(saved.get("preset", ""))).is_equal("momentum")
	assert_bool(saved.has("preset_switches")).is_false()
	# the same tape played back picks the same preset, even when the hero was on another one
	_hero.load_preset("crisp")
	Bridge.play(saved)
	assert_str(_hero.preset_id).is_equal("momentum")
	Bridge.stop()


func test_f3_during_a_recording_is_noted_in_the_tape() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "d2_port")
	await get_tree().physics_frame
	Bridge.start_recording()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_hero.cycle_preset()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var path: String = Bridge.stop_recording()
	var saved: Dictionary = Bridge.load_tape(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_str(String(saved.get("preset", ""))).is_equal("d2_port")
	var sw: Array = saved.get("preset_switches", [])
	assert_int(sw.size()).is_equal(1)
	assert_str(String((sw[0] as Array)[1])).is_equal("classic")  # Day 01: after D2 Port comes Classic (was Crisp)


## Every log row and the log header name the preset in force (a feel number can always be traced to its preset).
func test_log_rows_and_header_name_the_active_preset() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "momentum")
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(6, {}))
	assert_int(rows.size()).is_equal(6)
	for r: Dictionary in rows:
		assert_str(String(r["preset"])).is_equal("momentum")
	assert_str(String(Bridge.header()["preset"])).is_equal("momentum")
	MoveKit.drop(_hero)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "d2_port")
	rows = await MoveKit.play(get_tree(), MoveKit.tape(3, {}))
	assert_str(String(rows[2]["preset"])).is_equal("d2_port")


# ------------------------------------------------------------------ Day 01: Classic (docs/day01/research_terraria.md 4, R1, R2)
func test_classic_numbers_derive_to_the_research_targets() -> void:
	var c: TuningData = _load("classic")
	c.derive()
	assert_float(c.run_speed_px_s).is_equal(180.0)  # 3 px/f, whole
	assert_float(fmod(c.run_speed_px_s, 60.0)).is_equal(0.0)
	assert_float(c.ground_accel_px_s2).is_equal(288.0)  # 0.08 px/f^2
	assert_float(c.ground_friction_px_s2).is_equal(720.0)  # 0.2 px/f^2
	assert_float(c.brake_mult).is_equal(3.5)
	assert_float(c.air_brake_mult).is_equal(3.5)
	assert_int(c.jump_sustain_f).is_equal(14)
	assert_int(c.jump_sustain_px_f).is_equal(5)
	assert_float(c.rise_speed).is_equal(300.0)
	assert_float(c.gravity).is_between(1420.0, 1460.0)  # about 0.4 px/f^2
	assert_float(c.fall_gravity).is_equal_approx(c.gravity, 0.001)  # the same up and down
	assert_float(c.max_fall).is_between(590.0, 610.0)  # about 10 px/f
	assert_float(c.apex_px).is_between(96.0, 99.5)
	assert_float(c.short_hop_px).is_between(29.0, 34.0)
	assert_float(c.full_airtime_f).is_between(46.0, 50.0)
	assert_float(c.apex_hang_speed_px_s).is_equal(0.0)
	assert_float(c.fast_fall_mult).is_equal(1.0)
	assert_float(c.fast_fall_gravity_mult).is_equal(1.0)
	assert_int(c.jumpsquat_f).is_equal(0)
	assert_int(c.landing_lag_f).is_equal(0)
	# the air jump keeps the same rise speed for fewer frames: its apex is 80 percent of the full one
	assert_int(c.dj_sustain_f).is_between(9, 11)
	# the old presets keep their curved jump and their air turn
	for id: String in ["crisp", "momentum", "d2_port"]:
		var t: TuningData = _load(id)
		t.derive()
		assert_int(t.jump_sustain_f).override_failure_message(id).is_equal(0)
		assert_float(t.rise_speed).override_failure_message(id).is_equal(0.0)
		assert_float(t.air_brake_mult).override_failure_message(id).is_equal(1.0)
