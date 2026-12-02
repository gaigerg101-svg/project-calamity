extends GdUnitTestSuite
## Movement-lab feature tests: each plays a tests/tapes/lab tape in the real
## movement lab (rooms/test/movement_lab.tscn) and checks the hero's log.
## The same tapes make the proof clips (tools/capture_lab.py).

const LAB: String = "res://rooms/test/movement_lab.tscn"
const GAP_FAR_EDGE: float = 2592.0  ## the dash strip's gap ends at column 162 (162 * 16); Run 33 P: one tile narrower for the 8-frame dash

var _lab: Node


func before_test() -> void:
	# Run 36 P0: this suite pins the Run 34 numbers = the OFF side of FORGIVE_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Move.FORGIVE_ROW, false)
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Bridge.stop()


func _run(tape_name: String) -> Array[Dictionary]:
	var tape: Dictionary = Bridge.load_tape("res://tests/tapes/lab/%s.json" % tape_name)  # tapes name their preset (d2_port for the Demo 2 numbers)
	return await _run_tape(tape)


func _run_tape(tape: Dictionary) -> Array[Dictionary]:
	Bridge.play(tape)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	while Bridge.playing:
		await get_tree().physics_frame
	var rows: Array[Dictionary] = []
	for r: Dictionary in Bridge.log_rows:
		rows.append(r["Hero"] as Dictionary)
	return rows


func _hero() -> Hero:
	return _lab.get_node("Hero") as Hero


func _airtimes(rows: Array[Dictionary]) -> Array[int]:
	var out: Array[int] = []
	var start: int = -1
	for i: int in range(1, rows.size()):
		if not rows[i]["floor"] and rows[i - 1]["floor"]:
			start = i
		elif rows[i]["floor"] and not rows[i - 1]["floor"] and start >= 0:
			out.append(i - start)
			start = -1
	return out


func test_variable_jump_cut() -> void:
	var rows: Array[Dictionary] = await _run("02_hops")
	var air: Array[int] = _airtimes(rows)
	assert_int(air.size()).is_equal(3)
	assert_int(air[0]).is_between(29, 31)  # tap = short hop
	assert_int(air[1]).is_between(41, 43)  # held = full hop
	assert_int(air[2]).is_less(air[1] - 8)  # released early = cut


func test_head_bump_corner_correction() -> void:
	var rows: Array[Dictionary] = await _run("06_headbump")
	var takeoff: int = rows.find_custom(func(r: Dictionary) -> bool: return r["state"] == "air")
	var nudge: float = absf(float(rows[takeoff]["x"]) - 1373.0)
	assert_float(nudge).is_between(1.0, 4.0)
	var on_slab: bool = rows.any(func(r: Dictionary) -> bool: return r["floor"] and absf(float(r["y"]) - 384.0) < 1.0)
	assert_bool(on_slab).override_failure_message("hero never stood on the slab top (y 384)").is_true()


## Night 01: the roll is gone, the dash steps over 3 px lips (07_dash runs on the default Crisp preset).
func test_dash_steps_over_lips() -> void:
	var rows: Array[Dictionary] = await _run("07_dash")
	var first: int = rows.find_custom(func(r: Dictionary) -> bool: return r["state"] == "dash")
	assert_int(first).is_equal(15)
	var stepped: bool = rows.any(func(r: Dictionary) -> bool: return r["state"] == "dash" and absf(float(r["y"]) - 445.0) < 0.5)
	assert_bool(stepped).override_failure_message("the dash never stepped up onto a 3 px lip").is_true()
	var end: int = rows.find_custom(func(r: Dictionary) -> bool: return r["state"] == "idle" and int(r["sf"]) == 0 and float(r["x"]) > 1450.0)
	assert_float(float(rows[end]["x"]) - 1440.0).is_between(72.0, 112.0)  # about 2 bodies; Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	var i_frames: int = rows.filter(func(r: Dictionary) -> bool: return r["inv"]).size()
	assert_int(i_frames).is_equal(_hero().tuning.dash_invuln_f)  # only the first 4 frames


func test_mantle_onto_tall_pillar() -> void:
	var rows: Array[Dictionary] = await _run("03_climb")
	var m: int = rows.find_custom(func(r: Dictionary) -> bool: return r["state"] == "mantle")
	assert_int(m).is_greater(0)
	var on_top: bool = rows.slice(m).any(func(r: Dictionary) -> bool: return r["floor"] and absf(float(r["y"]) - 352.0) < 1.0)
	assert_bool(on_top).override_failure_message("mantle did not end on the 6-tile pillar (y 352)").is_true()


func test_oneway_climb_and_drop_through() -> void:
	var rows: Array[Dictionary] = await _run("05_oneway")
	var top: int = rows.find_custom(func(r: Dictionary) -> bool: return r["floor"] and absf(float(r["y"]) - 192.0) < 1.0)
	assert_int(top).is_greater(0)
	var back_down: bool = rows.slice(top).any(func(r: Dictionary) -> bool: return r["floor"] and absf(float(r["y"]) - 448.0) < 1.0)
	assert_bool(back_down).override_failure_message("drop-through never reached the ground").is_true()


func test_pogo_two_lanterns_no_damage() -> void:
	var rows: Array[Dictionary] = await _run("08_pogo")
	var speed: float = _hero().tuning.pogo_speed
	var bounces: int = 0
	for i: int in range(1, rows.size()):
		# the legacy pogo state, or combat's down-attack (state "attack") when HeroCombat is real
		# (combat's bounce is followed by one gravity step in the same tick, so allow ~1 step of slack)
		if absf(float(rows[i]["vy"]) + speed) < 20.0 and rows[i - 1]["state"] in ["pogo", "attack"] and rows[i]["state"] == "air":
			bounces += 1
	assert_int(bounces).is_equal(2)
	assert_int(int(rows[-1]["hp"])).is_equal(5)
	assert_bool(rows[-1]["floor"]).is_true()


func test_hazard_respawn_on_safe_ground() -> void:
	var rows: Array[Dictionary] = await _run("09_hazard")
	var hurt: int = rows.find_custom(func(r: Dictionary) -> bool: return r["state"] == "hurt")
	assert_int(hurt).is_greater(0)
	var hurts: int = 0
	for i: int in range(1, rows.size()):
		if rows[i]["state"] == "hurt" and rows[i - 1]["state"] != "hurt":
			hurts += 1
	assert_int(hurts).override_failure_message("respawned onto unsafe ground (respawn loop)").is_equal(1)
	assert_int(int(rows[-1]["hp"])).is_equal(4)
	assert_bool(rows[-1]["floor"]).is_true()


## Night 01: the tap pairs of this tape were respaced (7-12 f apart became 17-18 f apart) because the old gaps are
## double-taps now and double-taps dash. Same walk, same end: the lift carries the rider to the tower top (y 160) and the
## hero steps onto it (x past 2144). The original end-position assertion is back.
func test_platform_and_lift_reach_the_tower() -> void:
	var rows: Array[Dictionary] = await _run("10_platforms")
	var last: Dictionary = rows[-1]
	assert_float(float(last["y"])).is_equal_approx(160.0, 1.0)
	assert_float(float(last["x"])).is_greater(2144.0)
	assert_int(int(last["hp"])).is_equal(5)
	assert_int(MoveKit.count_state(rows, "dash")).override_failure_message("the platform walk should not dash").is_equal(0)


func test_fast_fall_speeds_up() -> void:
	var rows: Array[Dictionary] = await _run("11_longfall")
	assert_bool(rows.any(func(r: Dictionary) -> bool: return r["ff"])).is_true()
	var top_speed: float = 0.0
	for r: Dictionary in rows:
		top_speed = maxf(top_speed, float(r["vy"]))
	assert_float(top_speed).is_greater(_hero().tuning.max_fall + 1.0)


## The dash strip (night 01): a 17-tile gap over spikes (cols 145-161, x 2320-2592; 18 tiles until Run 33's 8-frame dash). Crisp's plain jump
## covers 168 px and falls short; a jump + air dash, or a dash-jump, clears it.
func test_dash_strip_gap_is_crossed_only_with_a_dash() -> void:
	var plain: Array[Dictionary] = await _run("14_gap_no_dash")
	assert_bool(plain.any(func(r: Dictionary) -> bool: return r["state"] == "hurt")).override_failure_message("a plain jump should fall into the spikes").is_true()
	after_test()
	var airdash: Array[Dictionary] = await _run("12_dash_gap")
	assert_int(int(airdash[-1]["hp"])).is_equal(5)
	assert_float(float(airdash[-1]["x"])).is_greater(GAP_FAR_EDGE + 16.0)
	assert_bool(airdash.any(func(r: Dictionary) -> bool: return r["state"] == "dash" and not r["floor"])).is_true()
	after_test()
	var dashjump: Array[Dictionary] = await _run("13_dash_jump")
	assert_int(int(dashjump[-1]["hp"])).is_equal(5)
	assert_float(float(dashjump[-1]["x"])).is_greater(GAP_FAR_EDGE + 16.0)
	assert_bool(dashjump.any(func(r: Dictionary) -> bool: return r["carry"])).is_true()


## Review round 1, item 3: the control. A plain run-jump (no dash) must fail in EVERY preset, whenever the jump
## is pressed. Momentum has the longest reach (5 px/f in the air + coyote), so it gets the finest sweep.
func test_no_preset_crosses_the_dash_gap_with_a_plain_jump() -> void:
	var sweeps: Dictionary = {"momentum": range(16, 31), "crisp": [20, 24, 27], "d2_port": [20, 24, 27]}
	var best: Dictionary = {}
	for id: String in sweeps:
		for press: int in sweeps[id]:
			var tape: Dictionary = Bridge.load_tape("res://tests/tapes/lab/14_gap_no_dash.json")
			tape["preset"] = id
			tape["holds"] = {"move_right": [[5, 90]], "jump": [[press, press + 38]]}
			tape["length"] = 90
			var rows: Array[Dictionary] = await _run_tape(tape)
			var reach: float = 0.0
			var crossed: bool = false
			for r: Dictionary in rows:
				if r["state"] == "hurt":
					break
				reach = maxf(reach, float(r["x"]))
				if r["floor"] and float(r["x"]) > GAP_FAR_EDGE:
					crossed = true
			best[id] = maxf(float(best.get(id, 0.0)), reach)
			assert_bool(crossed).override_failure_message("%s: a plain jump pressed on tape frame %d reached x %.0f and stood on the far side" % [id, press, reach]).is_false()
			assert_bool(rows.any(func(r: Dictionary) -> bool: return r["state"] == "hurt")).override_failure_message("%s: the plain jump on frame %d never fell into the spikes" % [id, press]).is_true()
			after_test()
	print("dash gap control: best plain-jump reach (x) per preset = ", best, ", far edge ", GAP_FAR_EDGE)


## Integration with the real HeroCombat (builder 3): attack pressed during a dash starts the dash attack on the
## dash tick and it keeps the dash speed (combat owns how long); afterwards the speed is handed to run.
func test_attack_during_a_dash_with_the_real_combat_keeps_the_dash_speed() -> void:
	var tape: Dictionary = Bridge.load_tape("res://tests/tapes/move/dash_attack.json")
	Bridge.play(tape)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	while Bridge.playing:
		await get_tree().physics_frame
	var rows: Array[Dictionary] = []
	for r: Dictionary in Bridge.log_rows:
		rows.append(r["Hero"] as Dictionary)
	assert_str(String(rows[23]["state"])).is_equal("dash")
	assert_str(String(rows[24]["state"])).is_equal("attack")  # the press on frame 24 is answered on frame 24
	assert_float(float(rows[24]["vx"])).is_equal(float(_hero().tuning.dash_speed_px_f) * 60.0)
	assert_bool(rows[24]["inv"]).is_false()
	var after: int = MoveKit.first(rows, 25, func(r: Dictionary) -> bool: return r["state"] == "run")
	assert_int(after).is_greater(24)
	# handed to run with no dead stop. Combat now lets the lunge speed decay (my block B request (a)), so the first run row
	# is below full run speed; it must still be well above a stop and then reach run speed again (the key is held)
	assert_float(float(rows[after]["vx"])).is_greater(_hero().tuning.run_speed_px_s * 0.4)
	assert_float(float(rows[mini(after + 20, rows.size() - 1)]["vx"])).is_greater_equal(_hero().tuning.run_speed_px_s - 1.0)  # Run 12 A4: or the sprint's lift above it


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Move.FORGIVE_ROW, true)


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
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
