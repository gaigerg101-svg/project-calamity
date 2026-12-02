extends GdUnitTestSuite
## Run 12 lane A: acceleration (A1), bunny hop (A2). Measured from Bridge tape logs on the real hero (Crisp).
## Row i of a log is the hero after tick i; a press on tape frame i is seen by tick i.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	F2Tunables.end_test()


func _arena(pos: Vector2 = Vector2(0, FLOOR_Y), preset: String = "crisp") -> Hero:
	_hero = MoveKit.arena(get_tree(), pos, preset)
	return _hero


func _play(length: int, holds: Dictionary) -> Array[Dictionary]:
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds))


func test_rest_to_full_run_takes_8_ticks_and_moves_on_the_press_tick() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(60, {"move_right": [[10, 60]]})
	var full: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return float(r["vx"]) >= 239.99)
	assert_int(full - 10 + 1).is_equal(8)
	assert_float(float(rows[10]["vx"])).is_equal_approx(60.0, 0.5)  # the kick: 1 px on the press tick
	assert_float(float(rows[10]["x"]) - float(rows[9]["x"])).is_greater_equal(1.0)
	for i: int in range(11, full + 1):
		assert_float(float(rows[i]["vx"])).is_greater(float(rows[i - 1]["vx"]))  # a steady climb, no plateau


func test_stop_stays_snappy() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(70, {"move_right": [[10, 40]]})
	assert_float(float(rows[39]["vx"])).is_equal(240.0)
	var stop: int = MoveKit.first(rows, 40, func(r: Dictionary) -> bool: return absf(float(r["vx"])) < 0.01)
	assert_int(stop - 40 + 1).is_between(3, 4)


func test_accel_off_row_gives_the_run11_rate() -> void:
	Hero.accel_build_on()
	F2Tunables.set_value(&"r12a_accel", false)
	_arena()
	var rows: Array[Dictionary] = await _play(60, {"move_right": [[10, 60]]})
	var full: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return float(r["vx"]) >= 239.99)
	assert_int(full - 10 + 1).is_between(3, 4)


## The air dash from a hop, then the landing tick; returns [landing tick, rows].
func _dash_landing(extra: Dictionary = {}) -> Array:
	var holds: Dictionary = {"move_right": [[0, 140]], "jump": [[2, 14]], "dash": [[16, 18]]}
	holds.merge(extra, true)
	var rows: Array[Dictionary] = await _play(140, holds)
	var land: int = MoveKit.first(rows, 20, func(r: Dictionary) -> bool: return r["floor"])
	return [land, rows]


func test_bunny_hop_keeps_80_percent_of_the_dash_jump_speed() -> void:
	_arena()
	var base: Array = await _dash_landing()
	var land: int = int(base[0])
	assert_int(land).is_greater(20)
	after_test()
	before_test()
	_arena()
	var hop: Array = await _dash_landing({"jump": [[2, 14], [land + 3, land + 20]]})
	var rows: Array[Dictionary] = hop[1]
	var up: int = MoveKit.first(rows, land + 3, func(r: Dictionary) -> bool: return not r["floor"])
	assert_int(up).is_between(land + 3, land + 5)
	var vx: float = float(rows[up + 2]["vx"])
	var dash_jump: float = float(_hero.tuning.dash_jump_px_f) * 60.0
	assert_float(vx / dash_jump).is_equal_approx(0.8, 0.01)
	assert_int(_hero.bhops_total).is_equal(1)


func test_bunny_hop_window_closes_after_6_ticks() -> void:
	_arena()
	var base: Array = await _dash_landing()
	var land: int = int(base[0])
	after_test()
	before_test()
	_arena()
	var late: Array = await _dash_landing({"jump": [[2, 14], [land + 9, land + 20]]})
	var rows: Array[Dictionary] = late[1]
	var up: int = MoveKit.first(rows, land + 9, func(r: Dictionary) -> bool: return not r["floor"])
	assert_float(float(rows[up + 2]["vx"])).is_equal_approx(240.0, 0.5)
	assert_int(_hero.bhops_total).is_equal(0)


func test_bunny_hops_decay_and_never_stack() -> void:
	_arena()
	# hold jump from the air dash on: every landing jumps at once (the buffered press on the landing tick)
	var holds: Dictionary = {"move_right": [[0, 300]], "jump": [[2, 14]], "dash": [[16, 18]]}
	var rows: Array[Dictionary] = await _play(300, holds)
	var land: int = MoveKit.first(rows, 20, func(r: Dictionary) -> bool: return r["floor"])
	after_test()
	before_test()
	_arena()
	var spans: Array = [[2, 14]]
	var t: int = land
	var speeds: Array[float] = []
	# three hops in a row, each pressed on the landing tick
	for k: int in 3:
		spans.append([t, t + 2])
		var r2: Array[Dictionary] = await _play(t + 80, {"move_right": [[0, 400]], "jump": spans.duplicate(true), "dash": [[16, 18]]})
		speeds.append(absf(float(r2[t + 3]["vx"])))
		var nl: int = MoveKit.first(r2, t + 4, func(r: Dictionary) -> bool: return r["floor"])
		after_test()
		before_test()
		_arena()
		t = nl
	assert_float(speeds[0]).is_equal_approx(384.0, 1.0)
	assert_float(speeds[1]).is_equal_approx(307.2, 1.0)
	assert_float(speeds[2]).is_equal_approx(240.0, 1.0)  # below the run speed: a plain jump


func test_bunny_hop_emits_the_move_state() -> void:
	_arena()
	var seen: Array[StringName] = []
	var cb: Callable = func(s: StringName) -> void: seen.append(s)
	Events.hero_move_state.connect(cb)
	var base: Array = await _dash_landing({"jump": [[2, 14], [60, 62]]})
	var land: int = int(base[0])
	Events.hero_move_state.disconnect(cb)
	after_test()
	before_test()
	_arena()
	Events.hero_move_state.connect(cb)
	seen.clear()
	await _dash_landing({"jump": [[2, 14], [land, land + 2]]})
	Events.hero_move_state.disconnect(cb)
	assert_bool(seen.has(&"bhop")).is_true()


# ------------------------------------------------------------------ A3 walls
## A tall wall whose left face is at x = 40, from the floor up 400 px. The hero starts high in the air to its left.
func _wall_arena(start: Vector2 = Vector2(20, FLOOR_Y - 220)) -> Hero:
	_arena(start)
	MoveKit.box(_hero.get_parent(), Rect2(40, FLOOR_Y - 400, 64, 400))
	return _hero


func test_wall_slide_caps_the_fall_and_faces_away() -> void:
	_wall_arena()
	var rows: Array[Dictionary] = await _play(60, {"move_right": [[0, 60]]})
	var slide: int = MoveKit.first(rows, 1, func(r: Dictionary) -> bool: return float(r["vy"]) > 0.0 and float(r["x"]) >= 33.0)
	assert_int(slide).is_greater(0)
	var top: float = 0.0
	for i: int in range(slide + 10, 58):
		if not rows[i]["floor"]:
			top = maxf(top, float(rows[i]["vy"]))
	assert_float(top).is_less_equal(_hero.tuning.wall_slide_px_s + 0.5)
	assert_int(int(rows[40]["facing"])).is_equal(-1)  # his back to the wall
	assert_bool(_hero.move_state == &"wall_slide" or _hero.move_state == &"").is_true()


func test_wall_jump_kicks_away_and_up_with_a_short_lock() -> void:
	_wall_arena()
	var rows: Array[Dictionary] = await _play(90, {"move_right": [[0, 90]], "jump": [[30, 50]]})
	assert_int(_hero.wall_jumps_total).is_equal(1)
	assert_float(float(rows[30]["vx"])).is_less(-200.0)  # away from the wall on the press tick
	assert_float(float(rows[30]["vy"])).is_less(-200.0)
	# the stick still holds into the wall: for the lock it does not pull him back
	assert_float(float(rows[30 + _hero.tuning.wall_jump_lock_f - 1]["vx"])).is_less(-200.0)
	var apex: int = MoveKit.first(rows, 31, func(r: Dictionary) -> bool: return float(r["vy"]) >= 0.0)
	var up: float = float(rows[29]["y"]) - float(rows[apex]["y"])
	var out: float = float(rows[29]["x"]) - float(rows[30 + _hero.tuning.wall_jump_lock_f]["x"])
	print("R12A wall jump: %.0f px up, %.0f px out over the %d-tick lock, apex after %d ticks" % [up, out, _hero.tuning.wall_jump_lock_f, apex - 30])
	assert_float(up).is_greater(40.0)
	assert_float(out).is_greater(20.0)


func test_wall_jump_buffer_and_coyote() -> void:
	_wall_arena(Vector2(-40, FLOOR_Y - 220))
	# jump pressed 3 ticks before the slide starts: fires on contact (buffer); there are no air jumps, so nothing else eats it
	var base: Array[Dictionary] = await _play(60, {"move_right": [[0, 60]]})
	var touch: int = MoveKit.first(base, 1, func(r: Dictionary) -> bool: return float(r["x"]) >= 33.0 and float(r["vy"]) > 0.0)
	after_test()
	before_test()
	_wall_arena(Vector2(-40, FLOOR_Y - 220))
	assert_int(touch).is_greater(12)
	await _play(60, {"move_right": [[0, 60]], "jump": [[touch - 3, touch - 1]]})
	assert_int(_hero.wall_jumps_total).is_equal(1)
	after_test()
	before_test()
	# coyote: slide, let go (press away) and jump 3 ticks later: still a wall jump
	_wall_arena()
	await _play(70, {"move_right": [[0, 40]], "move_left": [[40, 70]], "jump": [[43, 50]]})
	assert_int(_hero.wall_jumps_total).is_equal(1)


func test_walls_off_row_is_run11() -> void:
	Hero.walls_on()
	F2Tunables.set_value(&"r12a_walls", false)
	_wall_arena()
	var rows: Array[Dictionary] = await _play(60, {"move_right": [[0, 60]], "jump": [[30, 40]]})
	assert_int(_hero.wall_jumps_total).is_equal(0)
	assert_float(float(rows[29]["vy"])).is_greater(_hero.tuning.wall_slide_px_s + 20.0)


# ------------------------------------------------------------------ A4 sprint, A5 float
func test_sprint_after_0_8_s_lifts_the_speed_and_a_jump_keeps_it() -> void:
	_arena()
	var states: Array[StringName] = []
	var cb: Callable = func(s: StringName) -> void: states.append(s)
	Events.hero_move_state.connect(cb)
	var rows: Array[Dictionary] = await _play(140, {"move_right": [[0, 140]], "jump": [[110, 125]]})
	Events.hero_move_state.disconnect(cb)
	var top: float = _hero.tuning.run_speed_px_s * _hero.tuning.sprint_mult
	var at: int = MoveKit.first(rows, 1, func(r: Dictionary) -> bool: return float(r["vx"]) >= top - 0.5)
	print("R12A sprint: %.0f px/s from tick %d (0.8 s of running + %d ticks of lift)" % [top, at, _hero.tuning.sprint_ease_f])
	assert_int(at).is_between(50, 80)
	assert_bool(states.has(&"sprint")).is_true()
	assert_float(float(rows[118]["vx"])).is_greater_equal(top - 0.5)  # the jump carries the sprint speed
	assert_bool(rows[118]["floor"]).is_false()
	for i: int in range(at + 2, 108):  # whole pixels at the sprint speed: no judder
		assert_float(float(rows[i]["x"]) - float(rows[i - 1]["x"])).is_equal_approx(5.0, 0.002)


func test_float_is_a_slow_held_descent_after_a_fresh_press() -> void:
	_arena()
	# a plain held jump never floats (the jump arc stays the Demo 2 one)
	var plain: Array[Dictionary] = await _play(90, {"jump": [[10, 80]]})
	var plain_top: float = 0.0
	for r: Dictionary in plain:
		plain_top = maxf(plain_top, float(r["vy"]))
	assert_float(plain_top).is_greater(150.0)
	after_test()
	before_test()
	_arena(Vector2(0, FLOOR_Y - 300))
	var rows: Array[Dictionary] = await _play(110, {"jump": [[10, 110]]})
	assert_int(_hero.floats_total).is_equal(1)
	var top: float = 0.0
	for i: int in range(30, 100):
		if not rows[i]["floor"]:
			top = maxf(top, float(rows[i]["vy"]))
	assert_float(top).is_less_equal(_hero.tuning.float_fall_px_s + 0.5)


# ------------------------------------------------------------------ A3 the grapple hangs (GG shots 6-7)
func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _grapple_to(aim: Vector2, wall: Rect2) -> void:
	HeroHud.enabled = false
	_arena()
	_hero.relics.set_from(["line"])
	MoveKit.box(_hero.get_parent(), wall)
	_hero.grapple.aim_point = aim
	_hero.input.mouse_override = aim
	await _wait(2)
	Input.action_press(&"grapple")
	await _wait(1)
	Input.action_release(&"grapple")
	await _wait(70)


func test_grapple_to_a_wall_hugs_it_and_jump_kicks_away() -> void:
	await _grapple_to(Vector2(120, FLOOR_Y - 90), Rect2(120, FLOOR_Y - 300, 60, 290))
	HeroHud.enabled = true
	assert_str(String(_hero.state)).is_equal("grapple")
	assert_str(String(_hero.grapple.hang_kind)).is_equal("wall")
	assert_str(String(_hero.move_state)).is_equal("grapple_hang_wall")
	assert_int(_hero.facing).is_equal(1)  # faces the wall
	assert_float(_hero.velocity.length()).is_less(0.5)  # settled, still
	var held: Vector2 = _hero.global_position
	await _wait(10)
	assert_vector(_hero.global_position).is_equal(held)  # truly still
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_float(_hero.velocity.x).is_less(-150.0)  # kicked away from the wall
	assert_float(_hero.velocity.y).is_less(0.0)
	assert_str(String(_hero.move_state)).is_equal("wall_jump")


func test_grapple_under_a_ledge_hangs_below_it() -> void:
	await _grapple_to(Vector2(0, FLOOR_Y - 140), Rect2(-60, FLOOR_Y - 156, 120, 16))
	HeroHud.enabled = true
	assert_str(String(_hero.grapple.hang_kind)).is_equal("ledge")
	assert_str(String(_hero.move_state)).is_equal("grapple_hang_ledge")
	var held: Vector2 = _hero.global_position
	await _wait(10)
	assert_vector(_hero.global_position).is_equal(held)  # truly still; the drawing lowers itself so the head is under the plank (lane B's _hang_drop; proofs/r12/a/p4)
	# Run 12 pass 2 (found on the stills): jumping off under a solid slab must not read the slab as a wall (no slide, he goes the held way)
	Input.action_press(&"jump")
	Input.action_press(&"move_right")
	await _wait(8)
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	assert_str(String(_hero.move_state)).is_not_equal("wall_slide")
	assert_float(_hero.velocity.x).is_greater(200.0)
	assert_int(_hero.facing).is_equal(1)


# ------------------------------------------------------------------ the Ember Greaves on top of the new run-up and the sprint
func test_greaves_build_up_is_still_a_boost_on_top() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"ember_greaves")
	Inventory.equip(&"ember_greaves")
	_arena()
	var rows: Array[Dictionary] = await _play(110, {"move_right": [[5, 110]]})
	var run: int = MoveKit.first(rows, 5, func(r: Dictionary) -> bool: return float(r["vx"]) >= 239.9)
	var top: int = MoveKit.first(rows, 5, func(r: Dictionary) -> bool: return float(r["vx"]) >= 359.9)
	var peak: float = 0.0
	for r: Dictionary in rows:
		peak = maxf(peak, float(r["vx"]))
	print("R12A greaves: full run at tick %d, the boots' top 360 at tick %d, peak %.0f px/s with the sprint on top (sprint alone 300)" % [run - 5 + 1, top - 5 + 1, peak])
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	Loadout.test_mode = false
	assert_int(run - 5 + 1).is_equal(8)
	assert_int(top - 5 + 1).is_between(45, 60)
	assert_float(peak).is_equal_approx(420.0, 1.0)  # the sprint is a small lift on top of the boots: 7 whole px a tick


# ------------------------------------------------------------------ wall-cling gear
func test_grip_gauntlets_hold_then_slip() -> void:
	if Inventory.item(Hero.WALL_CLING_ITEM).is_empty():
		return  # the row is lane D's (data/gear.json); on a branch without it there is nothing to wear
	Loadout.test_mode = true
	Inventory.buy(Hero.WALL_CLING_ITEM)
	Inventory.equip(Hero.WALL_CLING_ITEM)
	_wall_arena()
	var rows: Array[Dictionary] = await _play(170, {"move_right": [[0, 170]]})
	var held: bool = String(rows[100]["ms"]) == "wall_cling"  # (read from the log: when the tape ends the keys are let go)
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	Loadout.test_mode = false
	assert_bool(held).is_true()
	assert_float(float(rows[40]["vy"])).is_equal_approx(0.0, 0.01)  # holds still
	assert_float(float(rows[165]["vy"])).is_equal_approx(_hero.tuning.wall_cling_slip_px_s, 0.01)  # then slips



func test_a_swing_on_a_wall_keeps_the_slide() -> void:
	_wall_arena()
	var rows: Array[Dictionary] = await _play(70, {"move_right": [[0, 70]], "attack_a": [[34, 36]]})
	var swing: int = MoveKit.first(rows, 30, func(r: Dictionary) -> bool: return String(r["state"]) == "attack")
	assert_int(swing).is_between(34, 36)
	for i: int in range(swing, mini(swing + 12, 69)):
		if String(rows[i]["state"]) == "attack":
			assert_float(float(rows[i]["vy"])).is_less_equal(_hero.tuning.wall_slide_px_s + 0.5)
