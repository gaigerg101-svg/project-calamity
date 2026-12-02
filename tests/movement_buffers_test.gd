extends GdUnitTestSuite
## Buffers and assists (night doc 6.5): jump, dash, attack and parry buffer 6 f, coyote 5 f, double-tap is
## derived from sampled presses (never OS key repeat), and speed is handed from move to move.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _air_dash_prev: Variant = null


func before_test() -> void:
	R35Move.register_f2()
	_air_dash_prev = F2Tunables.value(R36Kit.AIR_DASH_ROW)
	F2Tunables.set_value(R36Kit.AIR_DASH_ROW, false)  # Run 37 P0: this suite pins Run 35's one-air-dash-per-jump (the buffer waits for the landing); R36 AIR DASH RECHARGE ON fires the dash in the air at once
	F2Tunables.set_value(R35Move.FORGIVE_ROW, false)  # Run 35: this suite pins Run 34's coyote of 5 ticks (R35 FORGIVING OFF); tests/r35_m_forgiving_test.gd pins the 6


func after_test() -> void:
	F2Tunables.set_value(R35Move.FORGIVE_ROW, true)
	F2Tunables.set_value(R36Kit.AIR_DASH_ROW, _air_dash_prev)  # restore whatever an earlier suite left (no leak either way)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)


## Presses/releases actions on a bare sampler, one sample() per tick.
func _tick(s: InputSampler, press: Array[StringName] = [], release: Array[StringName] = []) -> void:
	for a: StringName in press:
		Input.action_press(a)
	for a: StringName in release:
		Input.action_release(a)
	s.sample()


func test_attack_a_attack_b_and_parry_buffer_6_frames_and_consume() -> void:
	for a: StringName in [&"attack_a", &"attack_b", &"parry", &"jump", &"dash"]:
		var s: InputSampler = InputSampler.new()
		_tick(s, [a])
		_tick(s, [], [a])
		for i: int in 5:
			_tick(s)
		assert_bool(s.buffered(a, 6)).override_failure_message("%s should still be buffered 6 ticks after the press" % a).is_true()
		_tick(s)
		assert_bool(s.buffered(a, 6)).override_failure_message("%s should be gone 7 ticks after the press" % a).is_false()
		_tick(s, [a])
		_tick(s, [], [a])
		assert_bool(s.buffered(a, 6)).is_true()
		s.consume(a)
		assert_bool(s.buffered(a, 6)).is_false()


func test_double_tap_comes_from_sampled_presses() -> void:
	var s: InputSampler = InputSampler.new()
	s.dtap_window_f = 13
	_tick(s, [&"move_right"])  # tick 1: tap
	_tick(s, [], [&"move_right"])
	for i: int in 5:
		_tick(s)
	assert_int(s.dtap_dir(6)).is_equal(0)  # one tap is not a dash
	_tick(s, [&"move_right"])  # tick 8: second tap, 7 ticks after the first
	assert_int(s.dtap_dir(6)).is_equal(1)
	assert_int(s.dash_request(6, -1)).is_equal(1)  # the tap's direction wins over the facing fallback
	s.consume_dash()
	assert_int(s.dash_request(6, -1)).is_equal(0)


func test_double_tap_window_and_direction_rules() -> void:
	var s: InputSampler = InputSampler.new()
	s.dtap_window_f = 13
	_tick(s, [&"move_left"])
	_tick(s, [], [&"move_left"])
	for i: int in 13:
		_tick(s)  # the next press is 15 ticks after the first: outside the window
	_tick(s, [&"move_left"])
	assert_int(s.dtap_dir(6)).is_equal(0)
	_tick(s, [], [&"move_left"])
	# left, right, left quickly is not a double tap
	var m: InputSampler = InputSampler.new()
	m.dtap_window_f = 13
	_tick(m, [&"move_left"])
	_tick(m, [&"move_right"], [&"move_left"])
	_tick(m, [&"move_left"], [&"move_right"])
	assert_int(m.dtap_dir(6)).is_equal(0)
	# the window is configurable
	var w: InputSampler = InputSampler.new()
	w.dtap_window_f = 5
	_tick(w, [&"move_right"])
	_tick(w, [], [&"move_right"])
	for i: int in 4:
		_tick(w)
	_tick(w, [&"move_right"])  # 6 ticks apart > 5
	assert_int(w.dtap_dir(6)).is_equal(0)


func test_dash_buffer_fires_on_the_landing_tick_6_yes_7_no() -> void:
	# the hero falls onto the floor with its air dash spent, so only the buffer can start a dash on landing
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 100))
	_hero.air_dashes_left = 0
	var base: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(60, {}))
	var land: int = MoveKit.first(base, 1, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(land).is_greater(8)
	for early: int in [6, 7]:
		MoveKit.drop(_hero)
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 100))
		_hero.air_dashes_left = 0
		var press: int = land - early
		var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(land + 20, {"dash": [[press, press + 2]]}))
		var fired: bool = rows[land]["state"] == "dash"
		assert_bool(fired).override_failure_message("dash pressed %d f before landing: fired=%s" % [early, fired]).is_equal(early <= 6)


func test_a_dash_hands_its_speed_to_the_next_move() -> void:
	# dash into run: the speed after the dash is run speed (no stop); dash into jump: carried through the air
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(80, {"dash": [[10, 12]], "move_right": [[10, 80]]}))
	var after: int = MoveKit.first(rows, 11, func(r: Dictionary) -> bool: return r["state"] == "run")
	assert_float(float(rows[after]["vx"])).is_equal_approx(240.0, 0.5)
	MoveKit.drop(_hero)
	# pogo into air: the bounce keeps the horizontal speed
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 80))
	await get_tree().physics_frame
	_hero.velocity = Vector2(240.0, 100.0)
	_hero.bounce(300.0)
	assert_float(_hero.velocity.x).is_equal(240.0)
	assert_float(_hero.velocity.y).is_equal(-300.0)


func test_corner_correction_and_mantle_still_work() -> void:
	# a 3 px lip is stepped on a run (the lab test checks the dash over it); a 2-tile pillar is mantled
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	MoveKit.box(_hero.get_parent(), Rect2(40, FLOOR_Y - 3, 16, 3))
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(60, {"move_right": [[5, 60]]}))
	var stepped: bool = rows.any(func(r: Dictionary) -> bool: return absf(float(r["y"]) - (FLOOR_Y - 3.0)) < 0.5)
	assert_bool(stepped).is_true()


## Review round 1, item 2: a ground dash that leaves the ledge starts coyote like a run-off does. A jump on
## airborne frame 1..5 works (frames 1-4 here are still inside the dash, frame 5 is after it), frame 6 does not.
const LEDGE_RUN_X: float = 130.0  ## Run 33 P: the 8-frame dash (GG 18 Nov) covers ~84 px; from x 100 it ended 16 px short of the ledge (x 200)

func test_dash_off_a_ledge_keeps_coyote_5_frames() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(LEDGE_RUN_X, FLOOR_Y), "crisp", true)
	var base: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(80, {"dash": [[8, 10]]}))
	var leave: int = MoveKit.first(base, 9, func(r: Dictionary) -> bool: return not r["floor"])
	assert_int(leave).is_greater(8)
	assert_str(String(base[leave]["state"])).override_failure_message("the hero should still be dashing when it leaves the ledge").is_equal("dash")
	var dash_end: int = MoveKit.first(base, leave, func(r: Dictionary) -> bool: return r["state"] != "dash")
	assert_int(dash_end - leave).override_failure_message("ledge exit should be mid-dash, dash ends %d f later" % (dash_end - leave)).is_between(2, 7)
	for k: int in [1, 2, 4, 5, 6]:
		MoveKit.drop(_hero)
		_hero = MoveKit.arena(get_tree(), Vector2(LEDGE_RUN_X, FLOOR_Y), "crisp", true)
		var press: int = leave + k - 1
		var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(80, {"dash": [[8, 10]], "jump": [[press, press + 30]]}))
		var rose: int = MoveKit.first(rows, press, func(r: Dictionary) -> bool: return float(r["vy"]) < -100.0)
		var jumped: bool = rose >= 0 and rose <= press + 1
		assert_bool(jumped).override_failure_message("jump on airborne frame %d after a dash off the ledge: jumped=%s" % [k, jumped]).is_equal(k <= 5)
