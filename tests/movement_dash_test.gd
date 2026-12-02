extends GdUnitTestSuite
## The dash (night doc 6.3), measured from Bridge tape logs on the real hero (Crisp unless a test says otherwise).
## Row i of a log is the hero after tick i; a press on tape frame i is seen by tick i, so a dash pressed on
## frame 20 shows state "dash" on row 20 (no frame of latency).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


## Stand-in combat: records the hero's state on every try_start() and starts an "attack" on attack_a
## while the hero dashes (what HeroCombat does for the dash attack).
class SpyCombat:
	extends HeroCombat
	var states: Array[StringName] = []

	func try_start() -> bool:
		states.append(hero.state)
		if hero.state == &"dash" and hero.input.pressed(&"attack_a"):
			hero.set_state(&"attack")
			return true
		return false

	func tick() -> void:
		hero.end_attack()


func before_test() -> void:
	F2Tunables.set_value(Kit.NO_DTAP_ROW, true)  # Run 33: every case starts at the default (ON)
	R35Move.register_f2()
	F2Tunables.set_value(R35Move.DASH_ROW, false)  # Run 35: this suite pins the sampler's own double-tap (R35 DASH OFF = Run 34)
	R36Kit.register_f2()
	F2Tunables.set_value(R36Kit.AIR_DASH_ROW, false)  # Run 36 K: this suite pins one air dash per airtime (R36 AIR DASH RECHARGE OFF = Run 35); tests/r36_k_kit_test.gd pins the new rule


func after() -> void:
	F2Tunables.set_value(R35Move.DASH_ROW, true)  # Run 35: restored to the default once the suite is done (a case calls after_test() itself mid-way)


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null


func _arena(pos: Vector2 = Vector2(0, FLOOR_Y), preset: String = "crisp") -> Hero:
	_hero = MoveKit.arena(get_tree(), pos, preset)
	return _hero


func _play(length: int, holds: Dictionary) -> Array[Dictionary]:
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds))


func _dash_rows(rows: Array[Dictionary]) -> Array[int]:
	var out: Array[int] = []
	for i: int in rows.size():
		if rows[i]["state"] == "dash":
			out.append(i)
	return out


func test_ground_dash_distance_frames_and_whole_pixel_speed() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(90, {"dash": [[20, 22]], "move_right": [[20, 90]]})
	var d: Array[int] = _dash_rows(rows)
	assert_int(d.size()).is_between(6, 10)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	assert_int(d[0]).is_equal(20)  # latency 0: the press tick is the first dash tick
	var dist: float = float(rows[d[-1]]["x"]) - float(rows[d[0] - 1]["x"])
	assert_float(dist).is_between(72.0, 112.0)  # about 2 bodies; Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	# the constant part is a whole number of px per frame, every tick
	var consts: int = 0
	for k: int in range(1, d.size()):
		var step: float = float(rows[d[k]]["x"]) - float(rows[d[k] - 1]["x"])
		if absf(step - float(_hero.tuning.dash_speed_px_f)) < 0.01:
			consts += 1
	assert_int(consts).is_greater_equal(4)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	assert_float(float(rows[d[3]]["vx"])).is_equal(float(_hero.tuning.dash_speed_px_f) * 60.0)


func test_dash_blends_into_run_speed_with_no_dead_stop() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(90, {"dash": [[20, 22]], "move_right": [[20, 90]]})
	var d: Array[int] = _dash_rows(rows)
	var last: int = d[-1]
	assert_float(float(rows[last]["vx"])).is_equal_approx(_hero.tuning.run_speed_px_s, 0.5)  # ends AT run speed
	assert_str(String(rows[last + 1]["state"])).is_equal("run")
	var slowest: float = INF
	for i: int in range(d[0], last + 12):
		slowest = minf(slowest, float(rows[i]["vx"]))
	assert_float(slowest).is_greater_equal(_hero.tuning.run_speed_px_s - 0.5)  # never below run speed: no dead stop


func test_dash_without_a_held_direction_brakes_to_a_stop() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(70, {"dash": [[20, 22]]})
	var d: Array[int] = _dash_rows(rows)
	assert_float(float(rows[d[-1]]["vx"])).is_equal_approx(0.0, 0.5)
	assert_str(String(rows[d[-1] + 1]["state"])).is_equal("idle")


func test_invulnerable_for_the_first_4_frames_only() -> void:
	_arena()
	var rows: Array[Dictionary] = await _play(70, {"dash": [[20, 22]], "move_right": [[20, 70]]})
	var inv: Array[int] = []
	for i: int in rows.size():
		if rows[i]["inv"]:
			inv.append(i)
	assert_int(inv.size()).is_equal(4)
	assert_int(inv[0]).is_equal(20)
	assert_int(inv[-1]).is_equal(23)


func test_dash_passes_through_enemies_and_collides_again_afterwards() -> void:
	var hero: Hero = _arena()
	MoveKit.box(hero.get_parent(), Rect2(70, FLOOR_Y - 40, 12, 40), Actor.L_ENEMY)
	var rows: Array[Dictionary] = await _play(80, {"dash": [[20, 22]], "move_right": [[20, 80]]})
	assert_float(float(rows[40]["x"])).is_greater(90.0)  # went straight through the body at x 70-82
	assert_bool(hero.collision_mask & Actor.L_ENEMY != 0).is_true()  # solid against enemies again
	# without the dash the same body blocks the run
	after_test()
	var h2: Hero = _arena()
	MoveKit.box(h2.get_parent(), Rect2(70, FLOOR_Y - 40, 12, 40), Actor.L_ENEMY)
	var run: Array[Dictionary] = await _play(80, {"move_right": [[20, 80]]})
	assert_float(float(run[79]["x"])).is_less(66.0)


func test_cooldown_blocks_a_second_dash() -> void:
	var hero: Hero = _arena()
	# dash 1 on frame 20 (ticks 20-31, ends tick 32), cooldown 16 -> ready on tick 48
	var rows: Array[Dictionary] = await _play(90, {"dash": [[20, 22], [41, 43], [44, 46]]})
	var starts: Array[int] = []
	for i: int in range(1, rows.size()):
		if rows[i]["state"] == "dash" and rows[i - 1]["state"] != "dash":
			starts.append(i)
	assert_int(hero.tuning.dash_cd_f).is_between(15, 20)
	assert_int(starts.size()).is_equal(2)
	assert_int(starts[0]).is_equal(20)
	# the press at 41 is too early (buffer 6 ends at 47), the press at 44 is buffered into tick 48
	assert_int(starts[1]).is_equal(44)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov): the first dash ends sooner, so the cooldown is over by the 44 press


func test_air_dash_once_per_airtime_and_landing_refreshes() -> void:
	var hero: Hero = _arena(Vector2(0, FLOOR_Y - 400))
	hero.tuning.dash_cd_f = 0
	var rows: Array[Dictionary] = await _play(140, {"dash": [[5, 7], [30, 32]]})
	assert_str(String(rows[5]["state"])).is_equal("dash")
	assert_bool(rows[5]["floor"]).is_false()  # an air dash
	assert_int(int(rows[5]["adl"])).is_equal(0)
	# the second press in the same airtime does nothing
	var landed: int = MoveKit.first(rows, 6, func(r: Dictionary) -> bool: return r["floor"])
	assert_int(landed).is_greater(35)
	for i: int in range(18, landed):
		assert_str(String(rows[i]["state"])).is_not_equal("dash")
	assert_int(int(rows[landed + 3]["adl"])).is_equal(1)  # landing gives it back
	# no gravity during the air dash: vy stays 0 for the constant part
	assert_float(float(rows[8]["vy"])).is_equal_approx(0.0, 0.01)


func test_pogo_bounce_and_a_hit_refresh_the_air_dash() -> void:
	var hero: Hero = _arena(Vector2(0, FLOOR_Y - 200))
	hero.air_dashes_left = 0
	hero.bounce(300.0)
	assert_int(hero.air_dashes_left).is_equal(1)
	hero.air_dashes_left = 0
	hero.refresh_air_dash()
	assert_int(hero.air_dashes_left).is_equal(1)


func test_double_tap_dashes_like_the_button() -> void:
	F2Tunables.set_value(Kit.NO_DTAP_ROW, false)  # Run 33 P: double-tap is off everywhere when the row is ON; this pins the OFF side
	_arena()
	var rows: Array[Dictionary] = await _play(80, {"move_right": [[20, 22], [27, 29]]})
	var d: Array[int] = _dash_rows(rows)
	assert_int(d.size()).is_between(6, 10)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	assert_int(d[0]).is_equal(27)  # the second tap, no later
	assert_int(int(rows[27]["facing"])).is_equal(1)
	assert_float(float(rows[d[-1]]["x"]) - float(rows[19]["x"])).is_greater(70.0)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	after_test()
	# left works too
	_arena(Vector2(0, FLOOR_Y))
	var lr: Array[Dictionary] = await _play(80, {"move_left": [[20, 22], [27, 29]]})
	var ld: Array[int] = _dash_rows(lr)
	assert_int(ld[0]).is_equal(27)
	assert_float(float(lr[ld[-1]]["x"])).is_less(-70.0)  # Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)
	after_test()
	# a tap pair outside the window (15 f apart) is just two steps
	_arena()
	var slow: Array[Dictionary] = await _play(80, {"move_right": [[20, 22], [35, 37]]})
	assert_int(MoveKit.count_state(slow, "dash")).is_equal(0)
	after_test()
	# and so is right-left-right
	_arena()
	var mixed: Array[Dictionary] = await _play(80, {"move_right": [[20, 22], [30, 32]], "move_left": [[24, 26]]})
	assert_int(MoveKit.count_state(mixed, "dash")).is_equal(0)


func test_dash_jump_keeps_dash_speed_in_the_air_until_land_or_reverse() -> void:
	var hero: Hero = _arena()
	var cap: float = float(hero.tuning.dash_jump_px_f) * 60.0
	var rows: Array[Dictionary] = await _play(120, {"dash": [[20, 22]], "move_right": [[20, 50]], "jump": [[25, 80]], "move_left": [[50, 120]]})
	var takeoff: int = MoveKit.first(rows, 24, func(r: Dictionary) -> bool: return not r["floor"])
	assert_int(takeoff).is_between(25, 27)
	assert_bool(rows[takeoff + 3]["carry"]).is_true()
	for i: int in range(takeoff + 1, 49):
		assert_float(float(rows[i]["vx"])).is_equal_approx(cap, 0.5)  # constant, faster than run speed
	assert_float(cap).is_greater(hero.tuning.run_speed_px_s)
	# reversing (left from frame 50) ends it
	assert_bool(rows[52]["carry"]).is_false()
	assert_float(float(rows[52]["vx"])).is_less(cap - 100.0)


func test_attack_during_a_dash_calls_combat_in_the_dash_tick() -> void:
	var hero: Hero = _arena()
	var spy: SpyCombat = SpyCombat.new()
	hero.add_child(spy)
	spy.setup(hero)
	hero.combat = spy
	var rows: Array[Dictionary] = await _play(70, {"dash": [[20, 22]], "attack_a": [[22, 23]]})
	assert_bool(spy.states.has(&"dash")).is_true()  # combat was asked while hero.state == dash
	assert_str(String(rows[22]["state"])).is_equal("attack")
	assert_bool(rows[22]["inv"]).is_false()  # the dash's i-frames end with the dash
	assert_float(float(rows[22]["vx"])).is_equal(float(hero.tuning.dash_speed_px_f) * 60.0)  # combat gets the dash speed


func test_hit_during_the_dash_after_the_i_frames_cancels_it_cleanly() -> void:
	var hero: Hero = _arena()
	var rows: Array[Dictionary] = await _play(30, {"dash": [[10, 12]]})
	assert_str(String(rows[15]["state"])).is_equal("dash")
	assert_bool(hero.take_hit(1, hero.global_position + Vector2(20, 0))).is_true()
	assert_bool(hero.dash_iframes or hero.ram_iframes).is_false()  # Run 20 A: the dash's own i-frames end (the hurt grace is HURT I-FRAMES')
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_str(String(hero.state)).is_not_equal("dash")
	assert_bool(hero.collision_mask & Actor.L_ENEMY != 0).is_true()


func test_dash_is_the_only_evade_the_roll_state_is_gone() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	assert_bool(InputMap.has_action(&"dash")).is_true()
	assert_bool(InputMap.has_action(&"roll")).is_false()
	assert_bool(hero.input.ACTIONS.has(&"dash")).is_true()
	assert_bool(Hero.GROUND_STATES.has(&"run_start")).is_true()
	assert_bool(Hero.GROUND_STATES.has(&"dash")).is_false()
