extends GdUnitTestSuite
## Feel fingerprints (kickoff 9.2): the hero must move like Demo 2's tuned
## Sword profile. Targets come from tests/feel_targets.json, which
## tools/port_tuning.py simulates with Demo 2's own integrators.
## Every test drives the real hero with a Bridge tape at fixed 60 Hz ticks.
## Night 01: the default preset is now Crisp, so every arena here asks for the D2 Port preset
## (data/tuning/presets/d2_port.tres = data/tuning/hero.tres) by name. The Crisp numbers have their own
## suite (tests/movement_crisp_test.gd).

const HERO_SCENE: String = "res://game/actors/hero.tscn"
const FLOOR_Y: float = 448.0

var targets: Dictionary = {}
var _world: Node2D


func before() -> void:
	var f: FileAccess = FileAccess.open("res://tests/feel_targets.json", FileAccess.READ)
	targets = JSON.parse_string(f.get_as_text()) as Dictionary


func before_test() -> void:
	# Run 36 P0: this suite pins the Run 34 numbers = the OFF side of FORGIVE_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Move.FORGIVE_ROW, false)
	Hero.default_preset = "d2_port"
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_world):
		_world.queue_free()
	_world = null
	Hero.default_preset = Hero.DEFAULT_PRESET
	Bridge.stop()
	F2Tunables.end_test()


# ------------------------------------------------------------------ helpers
func _box(parent: Node, rect: Rect2) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = rect.size
	cs.shape = rs
	cs.position = rect.get_center()
	body.add_child(cs)
	parent.add_child(body)


## A flat floor, or (ledge) a floor ending at x = 200 above a lower floor.
func _arena(hero_pos: Vector2, ledge: bool = false) -> Hero:
	_world = Node2D.new()
	_world.name = "World"
	get_tree().root.add_child(_world)
	if ledge:
		_box(_world, Rect2(-2000, FLOOR_Y, 2200, 64))
		_box(_world, Rect2(-2000, FLOOR_Y + 160, 6000, 64))
	else:
		_box(_world, Rect2(-2000, FLOOR_Y, 6000, 64))
	Hero.default_preset = "d2_port"  # after_test() resets it, and some tests call that mid-test
	F2Tunables.set_value(R35Move.FORGIVE_ROW, false)  # Run 36 P0: after_test() ends the F2 test state (end_test wipes the pin set in before_test) and the coyote test calls it mid-test: pin again for every arena (coyote 5 = the OFF side of R35 FORGIVING)
	var hero: Hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	hero.position = hero_pos
	_world.add_child(hero)
	return hero


func _play(tape: Dictionary) -> Array[Dictionary]:
	Bridge.play(tape)
	while Bridge.playing:
		await get_tree().physics_frame
	var rows: Array[Dictionary] = []
	for r: Dictionary in Bridge.log_rows:
		rows.append(r["Hero"] as Dictionary)
	return rows


func _tape(length: int, holds: Dictionary) -> Dictionary:
	return {"name": "fingerprint", "length": length, "holds": holds}


func _first(rows: Array[Dictionary], from: int, cond: Callable) -> int:
	for i: int in range(from, rows.size()):
		if cond.call(rows[i]):
			return i
	return -1


# ------------------------------------------------------------------ tests
func test_tuning_solves_the_demo2_arc() -> void:
	var t: TuningData = (load("res://data/tuning/hero.tres") as TuningData).duplicate() as TuningData
	t.derive()
	assert_float(t.apex_px / t.body_px).is_equal_approx(float(targets["full_hop_apex_bodies"]), 0.02)
	var air: Vector2 = TuningData.sim_hop(t.jump_speed, t.gravity, t.fall_gravity, t.max_fall, t.apex_hang_speed_px_s, t.apex_hang_gravity_mult)
	assert_int(int(floor(air.x))).is_equal(int(targets["full_hop_airtime_f"]))
	var sh: Vector2 = TuningData.sim_hop(t.short_hop_speed, t.gravity, t.fall_gravity, t.max_fall, 0.0, 1.0)
	assert_int(int(floor(sh.x))).is_equal(int(targets["short_hop_airtime_f"]))
	assert_str(t.sources.get(&"run_speed_px_s", "")).contains("Demo 2")


func test_full_hop_apex_and_airtime() -> void:
	var hero: Hero = _arena(Vector2(0, FLOOR_Y))
	var rows: Array[Dictionary] = await _play(_tape(120, {"jump": [[10, 90]]}))
	var takeoff: int = _first(rows, 10, func(r: Dictionary) -> bool: return not r["floor"])
	var landing: int = _first(rows, takeoff, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(takeoff).is_greater(0)
	var airtime: int = landing - takeoff
	var tol: int = int(targets["airtime_tol_f"])
	var want: int = int(targets["full_hop_airtime_f"])
	assert_int(airtime).is_between(want - tol, want + tol)
	var min_y: float = INF
	for r: Dictionary in rows:
		min_y = minf(min_y, float(r["y"]))
	var apex_bodies: float = (float(rows[takeoff - 1]["y"]) - min_y) / hero.tuning.body_px
	var want_apex: float = float(targets["full_hop_apex_bodies"])
	assert_float(apex_bodies).is_equal_approx(want_apex, want_apex * float(targets["full_hop_apex_tol_frac"]))


func test_short_hop_airtime() -> void:
	_arena(Vector2(0, FLOOR_Y))
	var rows: Array[Dictionary] = await _play(_tape(100, {"jump": [[10, 11]]}))
	var takeoff: int = _first(rows, 10, func(r: Dictionary) -> bool: return not r["floor"])
	var landing: int = _first(rows, takeoff, func(r: Dictionary) -> bool: return r["floor"])
	var want: int = int(targets["short_hop_airtime_f"])
	var tol: int = int(targets["airtime_tol_f"])
	assert_int(landing - takeoff).is_between(want - tol, want + tol)


func test_rest_to_full_run_and_dash_distance() -> void:
	var hero: Hero = _arena(Vector2(0, FLOOR_Y))
	var rows: Array[Dictionary] = await _play(_tape(60, {"move_right": [[10, 60]]}))
	var run: float = hero.tuning.run_speed_px_s
	var full: int = _first(rows, 10, func(r: Dictionary) -> bool: return float(r["vx"]) >= run - 0.001)
	var want: int = int(targets["frames_to_full_run"])
	assert_int(full - 10).is_between(want - 1, want + 1)
	var run_row: int = _first(rows, 10, func(r: Dictionary) -> bool: return r["state"] == "run")
	var dist_bodies: float = (float(rows[run_row]["x"]) - float(rows[9]["x"])) / hero.tuning.body_px
	var want_d: float = float(targets["dash_distance_bodies"])
	assert_float(dist_bodies).is_equal_approx(want_d, want_d * float(targets["dash_distance_tol_frac"]))


func test_skid_frames() -> void:
	_arena(Vector2(0, FLOOR_Y))
	var rows: Array[Dictionary] = await _play(_tape(90, {"move_right": [[10, 50]], "move_left": [[50, 90]]}))
	var skid: int = 0
	for r: Dictionary in rows:
		if r["state"] == "skid":
			skid += 1
	assert_int(skid).is_equal(int(targets["skid_f"]))


## Walk off the ledge: a jump on airborne frame 5 works, on frame 6 it doesn't.
func test_coyote_frame_5_ok_frame_6_fails() -> void:
	_arena(Vector2(100, FLOOR_Y), true)
	var base: Array[Dictionary] = await _play(_tape(80, {"move_right": [[10, 80]]}))
	var leave: int = _first(base, 10, func(r: Dictionary) -> bool: return not r["floor"])
	assert_int(leave).is_greater(10)
	after_test()
	var coyote: int = int(targets["coyote_f"])
	for k: int in [coyote, coyote + 1]:
		_arena(Vector2(100, FLOOR_Y), true)
		var press: int = leave + k - 1
		var rows: Array[Dictionary] = await _play(_tape(80, {"move_right": [[10, 80]], "jump": [[press, press + 30]]}))
		var rose: int = _first(rows, press, func(r: Dictionary) -> bool: return float(r["vy"]) < -100.0)
		var jumped: bool = rose >= 0 and rose <= press + 1
		assert_bool(jumped).override_failure_message("coyote press on airborne frame %d: jumped=%s" % [k, jumped]).is_equal(k <= coyote)
		after_test()


## A jump pressed 6 frames before landing fires on landing; 7 frames does not.
func test_jump_buffer_6_fires_7_does_not() -> void:
	_arena(Vector2(0, FLOOR_Y - 100))
	var base: Array[Dictionary] = await _play(_tape(60, {}))
	var land: int = _first(base, 1, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(land).is_greater(5)
	after_test()
	var buf: int = int(targets["jump_buffer_f"])
	for early: int in [buf, buf + 1]:
		_arena(Vector2(0, FLOOR_Y - 100))
		var press: int = land - early
		var rows: Array[Dictionary] = await _play(_tape(land + 30, {"jump": [[press, land + 25]]}))
		var fired: bool = rows[land]["state"] == "jumpsquat"
		assert_bool(fired).override_failure_message("jump pressed %d f before landing: fired=%s" % [early, fired]).is_equal(early <= buf)
		after_test()


# ------------------------------------------------------------------ Day 01: Classic (the new default), measured from Bridge logs
## Targets: tests/feel_targets.json "classic" (docs/day01/research_terraria.md 4, R1, R2). Every case plays a tape that names
## the preset, so the log header and every row say "classic".
func _classic(length: int, holds: Dictionary, extra: Dictionary = {}, ledge: bool = false) -> Array[Dictionary]:
	_world = null
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y) if not ledge else Vector2(120, FLOOR_Y), "classic", ledge)
	_world = hero.get_parent() as Node2D  # after_test() frees it
	var t: Dictionary = MoveKit.tape(length, holds, {"preset": "classic"})
	t.merge(extra)
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), t)
	assert_str(hero.preset_id).is_equal("classic")
	assert_str(String(rows[rows.size() - 1]["preset"])).is_equal("classic")
	return rows


func _span(v: Variant) -> Array:
	return v as Array


func test_classic_run_ramps_in_about_37_frames_at_3_whole_px_per_frame() -> void:
	F2Tunables.clear_for_test()
	_r61_pin_rows()  # Run 61 flip proof: the clear wiped before_test's pin (the value only)
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: the sprint lifts the run after 0.8 s (tests/r12_a_movement_test.gd)
	var c: Dictionary = targets["classic"]
	var rows: Array[Dictionary] = await _classic(140, {"move_right": [[10, 100]]})
	var full: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return float(r["vx"]) >= 179.99)
	var r: Array = _span(c["rest_to_full_run_f"])
	assert_int(full - 10 + 1).is_between(int(r[0]), int(r[1]))
	assert_int(MoveKit.count_state(rows, "run_start")).is_equal(0)
	for i: int in range(full + 1, 100):
		var d: float = float(rows[i]["x"]) - float(rows[i - 1]["x"])
		assert_float(d).override_failure_message("row %d moved %.4f px" % [i, d]).is_equal_approx(float(c["run_px_per_f"]), 0.002)
	var stop: int = MoveKit.first(rows, 100, func(row: Dictionary) -> bool: return absf(float(row["vx"])) < 0.01)
	var s: Array = _span(c["stop_f"])
	assert_int(stop - 100 + 1).is_between(int(s[0]), int(s[1]))


func test_classic_jump_rises_at_a_constant_5_px_per_frame_then_coasts() -> void:
	var c: Dictionary = targets["classic"]
	var rows: Array[Dictionary] = await _classic(110, {"jump": [[10, 90]]})
	var takeoff: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return not r["floor"])
	assert_int(takeoff - 10).is_equal(int(c["jump_response_f"]))  # off the floor on the press tick
	# the constant rise: exactly 5 px every frame for 14 frames (no up-down judder), then it slows
	# (the takeoff row also leaves the floor's 0.075 px physics margin, so it is checked to 0.1 px)
	assert_float(float(rows[10]["y"]) - float(rows[9]["y"])).is_equal_approx(-float(c["rise_px_per_f"]), 0.1)
	for i: int in range(11, 10 + int(c["rise_f"])):
		var dy: float = float(rows[i]["y"]) - float(rows[i - 1]["y"])
		assert_float(dy).override_failure_message("rise row %d moved %.4f" % [i, dy]).is_equal_approx(-float(c["rise_px_per_f"]), 0.001)
	var coast: float = float(rows[10 + int(c["rise_f"])]["y"]) - float(rows[9 + int(c["rise_f"])]["y"])
	assert_float(coast).is_greater(-5.0)
	var min_y: float = INF
	for r: Dictionary in rows:
		min_y = minf(min_y, float(r["y"]))
	var apex: float = float(rows[takeoff - 1]["y"]) - min_y
	var a: Array = _span(c["full_jump_apex_px"])
	assert_float(apex).is_between(float(a[0]), float(a[1]))
	var landing: int = MoveKit.first(rows, takeoff, func(r: Dictionary) -> bool: return r["floor"])
	var air: Array = _span(c["full_jump_airtime_f"])
	assert_int(landing - takeoff).is_between(int(air[0]), int(air[1]))
	assert_int(MoveKit.count_state(rows, "land")).is_equal(int(c["landing_lag_f"]))


func test_classic_tap_is_a_small_hop_and_releasing_never_cuts_the_speed() -> void:
	var c: Dictionary = targets["classic"]
	var rows: Array[Dictionary] = await _classic(70, {"jump": [[10, 11]]})
	var min_y: float = INF
	for r: Dictionary in rows:
		min_y = minf(min_y, float(r["y"]))
	var t: Array = _span(c["tap_hop_apex_px"])
	assert_float(float(rows[9]["y"]) - min_y).is_between(float(t[0]), float(t[1]))
	# released on frame 18 (8 frames held): the rise stops but the speed is not cut: the next row still climbs about 4.6 px
	var held8: Array[Dictionary] = await _classic(70, {"jump": [[10, 18]]})
	var dy: float = float(held8[18]["y"]) - float(held8[17]["y"])
	assert_float(dy).is_between(-4.7, -4.5)


func test_classic_fall_is_capped_at_about_600_px_per_second() -> void:
	var c: Dictionary = targets["classic"]
	var rows: Array[Dictionary] = await _classic(160, {"move_right": [[5, 160]]}, {}, true)
	var top: float = 0.0
	for r: Dictionary in rows:
		top = maxf(top, float(r["vy"]))
	var m: Array = _span(c["max_fall_px_s"])
	assert_float(top).is_between(float(m[0]), float(m[1]))
	var capped: int = 0
	for r: Dictionary in rows:
		if absf(float(r["vy"]) - top) < 0.01:
			capped += 1
	assert_int(capped).is_greater(1)  # it sits on the cap, it does not keep growing


func test_classic_air_turn_brakes_like_the_ground() -> void:
	var c: Dictionary = targets["classic"]
	var rows: Array[Dictionary] = await _classic(120, {"move_right": [[5, 60]], "jump": [[55, 100]], "move_left": [[60, 120]]})
	assert_float(float(rows[59]["vx"])).is_equal_approx(180.0, 0.01)
	assert_bool(rows[59]["floor"]).is_false()
	var zero: int = MoveKit.first(rows, 60, func(r: Dictionary) -> bool: return float(r["vx"]) <= 0.0)
	var z: Array = _span(c["air_turn_to_zero_f"])
	assert_int(zero - 60 + 1).is_between(int(z[0]), int(z[1]))  # with no air brake it would take 38 frames
	assert_bool(rows[zero]["floor"]).is_false()


func test_classic_bottled_sigh_air_jump_is_80_percent_of_the_full_jump() -> void:
	var c: Dictionary = targets["classic"]
	var rows: Array[Dictionary] = await _classic(120, {"jump": [[10, 30], [45, 100]]}, {"relics": ["sigh"]})
	var dj: int = MoveKit.first(rows, 40, func(r: Dictionary) -> bool: return int(r["dj"]) > 0)
	assert_int(dj).is_greater(0)
	var from_y: float = float(rows[dj - 1]["y"])
	var min_y: float = INF
	for i: int in range(dj, rows.size()):
		min_y = minf(min_y, float(rows[i]["y"]))
	var full: float = (load("res://data/tuning/presets/classic.tres") as TuningData).fh_height_bodies * 48.0
	var f: Array = _span(c["double_jump_apex_frac"])
	assert_float((from_y - min_y) / full).is_between(float(f[0]), float(f[1]))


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
	return false
