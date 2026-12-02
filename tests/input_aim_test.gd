extends GdUnitTestSuite
## Day 02 aim: InputSampler.aim / aim_facing() / aim_index(), the Bridge "mouse" spans (replay + F9 recording), and the grapple
## throwing at the mouse. No visuals: nothing but the grapple reads the aim yet.

const CHEST: Vector2 = InputSampler.CHEST
const TAPE_DIR: String = "user://tapes/"

var _hero: Hero
var _made_tapes: Array[String] = []


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	for p: String in _made_tapes:
		DirAccess.remove_absolute(p)
	_made_tapes.clear()


## A unit aim vector for an elevation in degrees above the horizontal (negative = below), pointing right or left.
static func _dir(elevation_deg: float, right: bool = true) -> Vector2:
	var e: float = deg_to_rad(elevation_deg)
	return Vector2(cos(e) * (1.0 if right else -1.0), -sin(e))


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0.0, MoveKit.FLOOR_Y))
	return _hero


## One physics step with the mouse standing at `offset` px from the hero's chest; returns after that step's tick.
func _step(offset: Vector2) -> void:
	_hero.input.mouse_override = _hero.global_position + CHEST + offset
	await get_tree().physics_frame


# ------------------------------------------------------------------ aim_index: the 16 drawings
func test_aim_index_is_the_nearest_of_16_elevations_from_straight_down_to_straight_up() -> void:
	for i: int in 16:
		var e: float = -90.0 + 12.0 * float(i)
		assert_int(InputSampler.index_for(_dir(e), false)).override_failure_message("elevation %.0f" % e).is_equal(i)
		assert_int(InputSampler.index_for(_dir(e, false), false)).override_failure_message("left, elevation %.0f" % e).is_equal(i)
		assert_int(InputSampler.index_for(_dir(e + 5.5), false)).override_failure_message("%.1f" % (e + 5.5)).is_equal(mini(i, 15))
		if i < 15:
			assert_int(InputSampler.index_for(_dir(e + 6.5), false)).override_failure_message("%.1f" % (e + 6.5)).is_equal(i + 1)
	assert_int(InputSampler.index_for(Vector2.DOWN, false)).is_equal(0)
	assert_int(InputSampler.index_for(Vector2.UP, false)).is_equal(15)
	assert_int(InputSampler.index_for(Vector2(0.001, -1.0).normalized(), false)).is_equal(15)
	# 7 and 8 straddle the horizontal (-6 and +6 degrees); exactly level is a tie and rounds up to 8, left or right
	assert_int(InputSampler.index_for(Vector2.RIGHT, false)).is_equal(8)
	assert_int(InputSampler.index_for(Vector2.LEFT, false)).is_equal(8)
	assert_int(InputSampler.index_for(_dir(-6.0), false)).is_equal(7)
	assert_int(InputSampler.index_for(_dir(6.0), false)).is_equal(8)


func test_on_the_ground_the_aim_never_goes_below_minus_54_degrees() -> void:
	assert_int(InputSampler.index_for(Vector2.DOWN, true)).is_equal(3)
	assert_int(InputSampler.index_for(_dir(-70.0), true)).is_equal(3)
	assert_int(InputSampler.index_for(_dir(-54.0), true)).is_equal(3)  # index 3 itself is -54
	assert_int(InputSampler.index_for(_dir(-42.0), true)).is_equal(4)
	assert_int(InputSampler.index_for(_dir(-90.0), false)).is_equal(0)  # in the air all 16
	assert_int(InputSampler.index_for(_dir(-60.0, false), false)).is_equal(3)
	for i: int in range(3, 16):  # from index 3 up, grounded = airborne
		var a: Vector2 = _dir(-90.0 + 12.0 * float(i))
		assert_int(InputSampler.index_for(a, true)).is_equal(InputSampler.index_for(a, false))


func test_aim_index_and_facing_read_the_sampled_aim() -> void:
	var s: InputSampler = InputSampler.new()
	s.resolve_aim(Vector2(-40.0, -40.0), true, 1)  # up and to the LEFT while facing right
	assert_int(s.aim_facing()).is_equal(-1)
	assert_int(s.aim_index(false)).is_equal(InputSampler.index_for(Vector2(-1.0, -1.0).normalized(), false))
	assert_int(s.aim_index(false)).is_equal(11)  # 45 degrees up: (45 + 90) / 12 = 11.25 -> 11
	s.resolve_aim(Vector2(30.0, 0.0), true, -1)
	assert_int(s.aim_facing()).is_equal(1)
	assert_int(s.aim_index(true)).is_equal(8)


## Straight up or down (|aim.x| about 0) has no side: the current facing stays, whichever it is.
func test_aim_facing_keeps_the_facing_when_the_aim_is_straight_up_or_down() -> void:
	var s: InputSampler = InputSampler.new()
	s.resolve_aim(Vector2(0.0, -50.0), true, -1)
	assert_int(s.aim_facing()).is_equal(-1)
	s.resolve_aim(Vector2(0.0, -50.0), true, 1)
	assert_int(s.aim_facing()).is_equal(1)
	s.resolve_aim(Vector2(0.5, 50.0), true, -1)  # 0.6 degrees off straight down
	assert_int(s.aim_facing()).is_equal(-1)
	s.resolve_aim(Vector2(-5.0, -50.0), true, 1)  # 5.7 degrees off vertical is a side
	assert_int(s.aim_facing()).is_equal(-1)


# ------------------------------------------------------------------ the fallbacks: keys, then facing
func test_no_pointer_aims_by_the_held_keys_else_the_facing() -> void:
	var s: InputSampler = InputSampler.new()
	s.resolve_aim(Vector2.ZERO, false, -1)
	assert_vector(s.aim).is_equal(Vector2.LEFT)
	assert_str(String(s.aim_source)).is_equal("facing")
	assert_bool(s.aim_analog).is_false()
	Input.action_press(&"move_right")
	Input.action_press(&"move_up")
	s.sample()
	assert_str(String(s.aim_source)).is_equal("keys")
	assert_vector(s.aim).is_equal_approx(Vector2(1.0, -1.0).normalized(), Vector2(0.001, 0.001))
	Input.action_release(&"move_right")
	s.sample()
	assert_vector(s.aim).is_equal(Vector2.UP)
	Input.action_release(&"move_up")
	Input.action_press(&"move_down")
	s.sample()
	assert_vector(s.aim).is_equal(Vector2.DOWN)
	Input.action_release(&"move_down")
	s.sample()
	assert_vector(s.aim).is_equal(Vector2.LEFT)  # nothing held: the facing (left, as set at the start)
	# a pointer on top of the chest points nowhere
	s.resolve_aim(Vector2(0.5, 0.5), true, 1)
	assert_bool(s.aim_analog).is_false()


func test_a_mouse_that_has_moved_owns_the_aim_and_the_keys_do_not_steal_it() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	await _step(Vector2(60.0, -60.0))  # first sighting: not "moved" yet
	assert_str(String(hero.input.aim_source)).override_failure_message("a parked cursor aims before it ever moved").is_equal("facing")
	await _step(Vector2(60.0, -60.0))
	assert_vector(hero.input.aim).is_equal(Vector2.RIGHT)
	await _step(Vector2(-50.0, -20.0))  # it moves
	assert_str(String(hero.input.aim_source)).is_equal("mouse")
	assert_bool(hero.input.aim_analog).is_true()
	assert_vector(hero.input.aim).is_equal_approx(Vector2(-50.0, -20.0).normalized(), Vector2(0.001, 0.001))
	assert_vector(hero.input.aim_offset).is_equal(Vector2(-50.0, -20.0))
	assert_int(hero.input.aim_facing()).is_equal(-1)
	# a mouse + WASD player: W, S, A, D do not take the aim away from the cursor
	Input.action_press(&"move_up")
	Input.action_press(&"move_right")
	await _step(Vector2(-50.0, -20.0))
	await _step(Vector2(-50.0, -20.0))
	assert_str(String(hero.input.aim_source)).is_equal("mouse")
	assert_vector(hero.input.aim).is_equal_approx(Vector2(-50.0, -20.0).normalized(), Vector2(0.001, 0.001))
	# the hero's input is off (a menu is open): no cursor aim
	hero.input.set_lock(&"test", true)
	await _step(Vector2(-50.0, -20.0))
	assert_str(String(hero.input.aim_source)).is_equal("facing")
	hero.input.set_lock(&"test", false)


## A pad whose right stick rests off-centre (or a device with a stuck axis) must never take the aim from the mouse; a real push
## after the stick was seen at rest does, and it gives the aim back when the mouse moves.
func test_a_stick_that_never_rested_does_not_steal_the_aim_and_a_real_push_does() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	hero.input.stick_override = Vector2(0.0, -0.9)  # stuck up from the first tick
	await _step(Vector2(60.0, -60.0))
	await _step(Vector2(-50.0, -20.0))  # the mouse moves
	await _step(Vector2(-50.0, -20.0))
	assert_str(String(hero.input.aim_source)).override_failure_message("a stuck stick took the aim").is_equal("mouse")
	hero.input.stick_override = Vector2.ZERO  # now it rests ...
	await _step(Vector2(-50.0, -20.0))
	hero.input.stick_override = Vector2(0.9, 0.0)  # ... and is pushed right
	await _step(Vector2(-50.0, -20.0))
	assert_str(String(hero.input.aim_source)).is_equal("stick")
	assert_vector(hero.input.aim).is_equal_approx(Vector2.RIGHT, Vector2(0.001, 0.001))
	hero.input.stick_override = Vector2(0.4, 0.0)  # between 0.3 and 0.5: still held (no flicker)
	await _step(Vector2(-50.0, -20.0))
	assert_str(String(hero.input.aim_source)).is_equal("stick")
	await _step(Vector2(-90.0, -20.0))  # the mouse moves again: it is the mouse's aim
	assert_str(String(hero.input.aim_source)).is_equal("mouse")


# ------------------------------------------------------------------ Bridge tapes
func _run_and_collect(length: int, tape_extra: Dictionary) -> Array[Vector2]:
	var aims: Array[Vector2] = []
	var t: Dictionary = MoveKit.tape(length, {}, tape_extra)
	Bridge.play(t)
	while Bridge.playing:
		await get_tree().physics_frame
		if Bridge.playing:
			aims.append(_hero.input.aim)
	return aims


func test_a_tape_aims_from_its_mouse_spans_and_ignores_the_real_mouse() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	hero.input.mouse_override = hero.global_position + CHEST + Vector2(-80.0, 80.0)  # a mouse the tape must not hear
	var aims: Array[Vector2] = await _run_and_collect(100, {"mouse": [[50, 70, -40.0, 10.0], [10, 40, 30.0, -30.0]]})  # out of order on purpose
	assert_int(aims.size()).is_greater_equal(90)
	# aims[k] is the aim of tape frame k
	for k: int in 100:
		if k >= aims.size():
			break
		var want: Vector2 = Vector2.RIGHT
		if k >= 10 and k < 40:
			want = Vector2(30.0, -30.0).normalized()
		elif k >= 50 and k < 70:
			want = Vector2(-40.0, 10.0).normalized()
		assert_vector(aims[k]).override_failure_message("frame %d: %s" % [k, aims[k]]).is_equal_approx(want, Vector2(0.001, 0.001))


## Every tape made before Day 02 has no "mouse": aim = the facing, tick after tick, mouse or no mouse.
func test_an_old_tape_without_mouse_spans_aims_by_facing() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	hero.input.mouse_override = hero.global_position + CHEST + Vector2(-80.0, -80.0)
	await get_tree().physics_frame
	hero.input.mouse_override = hero.global_position + CHEST + Vector2(-90.0, -80.0)  # it moved: a live player would aim at it
	var aims: Array[Vector2] = await _run_and_collect(60, {})
	assert_int(aims.size()).is_greater_equal(55)
	for a: Vector2 in aims:
		assert_vector(a).is_equal(Vector2.RIGHT)
	# and a tape that runs left aims left
	hero.facing = -1
	Input.action_press(&"move_left")
	var left: Array[Vector2] = await _run_and_collect(20, {})
	Input.action_release(&"move_left")
	assert_vector(left[left.size() - 1]).is_equal(Vector2.LEFT)


## The whole point of sampling the aim in InputSampler: what a person did live and what the tape of it replays are the same
## aim on every tick.
func test_a_recorded_live_aim_replays_to_the_same_aim_on_every_tick() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	# the mouse wakes up before the recording starts
	for k: int in 3:
		await _step(Vector2(10.0 + 10.0 * k, -30.0))
	Bridge.start_recording()
	var live: Array[Vector2] = []
	var live_idx: Array[int] = []
	var n: int = 120
	for k: int in n:
		var ang: float = float(k) * 0.07
		var off: Vector2 = Vector2(cos(ang) * 73.37, sin(ang) * 51.21)
		if k >= 40 and k < 50:
			off = Vector2(1.0, 0.5)  # closer than MIN_AIM_PX: no aim, falls back to facing; the tape must hold a gap
		elif k >= 60 and k < 80:
			off = Vector2(-42.5, -17.25)  # a parked cursor: one span
		await _step(off)
		live.append(hero.input.aim)
		live_idx.append(hero.input.aim_index(true))
	var path: String = Bridge.stop_recording()
	_made_tapes.append(path)
	var tape: Dictionary = Bridge.load_tape(path)
	assert_bool(tape.has("mouse")).override_failure_message("the recording stored no aim").is_true()
	var spans: Array = tape["mouse"] as Array
	assert_int(spans.size()).is_less(n)  # equal neighbours were merged
	assert_bool(spans.any(func(s: Array) -> bool: return int(s[1]) - int(s[0]) >= 20)).override_failure_message("the parked cursor is one span").is_true()
	# replay on the same hero with a mouse that has gone elsewhere
	_hero.input.mouse_override = _hero.global_position + CHEST + Vector2(300.0, 300.0)
	var back: Array[Vector2] = await _run_and_collect(int(tape["length"]), {"mouse": tape["mouse"]})
	assert_int(back.size()).is_greater_equal(n - 2)
	for k: int in mini(back.size(), n):
		assert_vector(back[k]).override_failure_message("tick %d: live %s, replay %s" % [k, live[k], back[k]]).is_equal(live[k])
		var idx: int = InputSampler.index_for(back[k], true)
		assert_int(idx).override_failure_message("tick %d aim_index" % k).is_equal(live_idx[k])


## A recording with no moving mouse (a keyboard player, or the headless tests) stores no aim at all.
func test_a_recording_without_a_mouse_stores_no_mouse_key() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	Bridge.start_recording()
	for k: int in 20:
		await get_tree().physics_frame
	var path: String = Bridge.stop_recording()
	_made_tapes.append(path)
	assert_bool(Bridge.load_tape(path).has("mouse")).is_false()
	assert_bool(hero.input.aim_analog).is_false()


# ------------------------------------------------------------------ the grapple throws at the mouse
func test_e_throws_the_grapple_at_the_mouse_and_keys_are_the_fallback() -> void:
	var hero: Hero = _arena()
	hero.relics.set_on(&"line", true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	# before the mouse has moved: the old keys rule (nothing held = up and forward)
	Input.action_press(&"grapple")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"grapple")
	assert_int(hero.grapple.throws).is_equal(1)
	assert_vector(hero.grapple.hook_dir).is_equal_approx(Vector2(1.0, -1.0).normalized(), Vector2(0.001, 0.001))
	hero.grapple.cancel(&"test")
	for k: int in 12:
		await get_tree().physics_frame  # the throw cooldown
	# the mouse wakes up: E throws at it
	await _step(Vector2(20.0, -20.0))
	await _step(Vector2(-90.0, 30.0))
	var at: Vector2 = hero.global_position + CHEST + Vector2(-90.0, 30.0)
	Input.action_press(&"grapple")
	await _step(Vector2(-90.0, 30.0))
	# Run 03 A3: the hook flies 30 px a tick, so it can latch and start pulling by the next tick: aim from where the hand was at the throw
	var hand: Vector2 = hero.grapple.pull_point()
	await _step(Vector2(-90.0, 30.0))
	Input.action_release(&"grapple")
	assert_int(hero.grapple.throws).is_equal(2)
	var want: Vector2 = (at - hand).normalized()
	assert_vector(hero.grapple.hook_dir).override_failure_message("hook %s, wanted %s" % [hero.grapple.hook_dir, want]).is_equal_approx(want, Vector2(0.01, 0.01))
