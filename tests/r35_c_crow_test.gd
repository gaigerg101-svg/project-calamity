extends GdUnitTestSuite
## Run 35 lane C (F2 FEEL > R35 FAIR FIGHTS; GG live 19 Nov 10:10: "crow enemy just floats and its attack looks awful, make it like the Terraria vulture").
## The Rot Crow: perched until he comes near, a takeoff with a flap, flight with momentum (arcs over him, never still), a swoop with a wind-up the shape shows,
## a locked line, a pass-through, a climb away and a gap. OFF = the Run 28 crow (tests/r28_f_rot_crow_test.gd).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/forest/rot_crow.tscn"

var _hero: Hero
var _c: RotCrow


func before_test() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45 M: the redone attacks are ON by default now; this suite pins Run 44's kind (the new ones have tests/r45_m_*)
	HeroHud.enabled = false
	R35Combat.hurt_log.clear()


func after_test() -> void:
	if is_instance_valid(_c):
		_c.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_c = null
	R35Combat.hurt_log.clear()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The hero on the floor at x 0 and a crow on a perch 96 px up at x = perch_x.
func _setup(perch_x: float) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_c = (load(SCENE) as PackedScene).instantiate() as RotCrow
	_c.position = Vector2(perch_x, FLOOR_Y - 96.0)
	_hero.get_parent().add_child(_c)
	_c.cooldown_f = 70  # the hero's arrival grace (his spawn i-frames) runs out first
	await _wait(2)


func test_it_sits_on_its_perch_until_he_comes_near_then_takes_off_with_a_flap() -> void:
	await _setup(700.0)  # 700 px away: far outside the wake radius
	var home: Vector2 = _c.global_position
	await _wait(90)
	assert_float(_c.global_position.distance_to(home)).override_failure_message("a perched crow moved while he was far away").is_less(1.0)
	assert_int(_c.r35_ph).is_equal(0)
	_hero.global_position.x = 600.0  # 100 px from the perch: inside the wake radius (240)
	var flaps0: int = _c.r35_flaps
	var climbed: float = 0.0
	for i: int in 30:
		await _wait(1)
		climbed = maxf(climbed, home.y - _c.global_position.y)
	assert_int(_c.r35_ph).override_failure_message("it never took off (phase %d)" % _c.r35_ph).is_greater_equal(1)
	assert_float(climbed).override_failure_message("it did not climb on takeoff (%.1f px)" % climbed).is_greater(6.0)
	assert_int(_c.r35_flaps - flaps0).override_failure_message("no wingbeats on takeoff").is_greater_equal(2)


func test_in_flight_it_never_hangs_still_and_crosses_over_him_in_arcs() -> void:
	await _setup(60.0)
	_c.cooldown_f = 99999  # no swoop in this one: the patrol alone
	var slow: int = 0
	var crossings: int = 0
	var prev_side: int = 0
	var max_dv: float = 0.0
	var v_prev: Vector2 = Vector2.ZERO
	var ticks: int = 0
	for i: int in 520:
		await _wait(1)
		if _c.r35_ph != 2:
			continue
		ticks += 1
		var v: Vector2 = _c.r35_vel
		if v.length() < 0.8:
			slow += 1
			if slow <= 3 or slow % 20 == 0:
				print("R35C DEBUG slow at flight tick %d v %s pos %s hero %s state %s" % [ticks, str(v), str(_c.global_position), str(_hero.global_position), String(_c.state)])
		if ticks > 1:
			max_dv = maxf(max_dv, (v - v_prev).length())
		v_prev = v
		var side: int = 1 if _c.global_position.x > _hero.global_position.x else -1
		if prev_side != 0 and side != prev_side:
			crossings += 1
		prev_side = side
	print("R35C CROW patrol: %d flight ticks, %d slow, %d crossings over him, max speed change %.3f px/tick" % [ticks, slow, crossings, max_dv])
	assert_int(ticks).is_greater(300)
	assert_float(float(slow) / float(ticks)).override_failure_message("it hung nearly still for %d of %d ticks" % [slow, ticks]).is_less(0.04)
	assert_int(crossings).override_failure_message("it never crossed over him (%d)" % crossings).is_greater_equal(2)
	assert_float(max_dv).override_failure_message("a snap in its velocity (%.3f px/tick in one tick): momentum, not teleports" % max_dv).is_less(0.35)


## The swoop's readable parts, measured from a fresh patrol: the wind-up, the lock, the pass, the gap.
func _swoop() -> Dictionary:
	await _setup(60.0)
	var out: Dictionary = {"tell": 0, "lock_gap": 0, "swoops": 0, "hp0": _hero.hp, "hp1": _hero.hp, "gap": 0, "crashed": _c.crashes, "stuck": 0}
	var tell_start: int = -1
	var attack_start: int = -1
	var last_end: int = -1
	var second_tell: int = -1
	var prev_state: StringName = &""
	for i: int in 900:
		await _wait(1)
		_hero.hp = maxi(_hero.hp, 1)
		if _c.state == &"tell" and prev_state != &"tell":
			if tell_start < 0:
				tell_start = i
			elif last_end >= 0 and second_tell < 0:
				second_tell = i
		if _c.state == &"attack" and prev_state != &"attack" and attack_start < 0:
			attack_start = i
		if _c.state == &"recover" and prev_state == &"attack" and last_end < 0:
			last_end = i
		if _c.state == &"recover":
			out["stuck"] = int(out["stuck"]) + 1
		prev_state = _c.state
		if second_tell >= 0:
			break
	out["tell"] = attack_start - tell_start if attack_start >= 0 else -1
	out["swoops"] = _c.r35_swoops
	out["gap"] = second_tell - last_end if second_tell >= 0 and last_end >= 0 else -1
	out["hp1"] = _hero.hp
	return out


func test_the_swoop_shows_its_wind_up_and_leaves_a_gap_and_does_not_crash_into_the_floor() -> void:
	var r: Dictionary = await _swoop()
	print("R35C CROW swoop: tell %d ticks, gap to the next tell %d ticks, swoops %d, crashes %d, recovery ticks %d" % [int(r["tell"]), int(r["gap"]), int(r["swoops"]), _c.crashes, int(r["stuck"])])
	assert_int(int(r["tell"])).override_failure_message("the wind-up lasted %d ticks (want >= 36: 0.6 s)" % int(r["tell"])).is_greater_equal(36)
	assert_int(int(r["gap"])).override_failure_message("only %d ticks between a swoop's end and the next wind-up (want >= 90)" % int(r["gap"])).is_greater_equal(90)
	assert_int(_c.crashes).override_failure_message("it crashed into the floor (the Run 28 behaviour)").is_equal(0)
	assert_int(int(r["stuck"])).override_failure_message("a recovery of %d ticks: it climbs away, it is not stuck" % int(r["stuck"])).is_less_equal(40 * 2)


func test_standing_under_the_swoop_costs_a_hit_and_stepping_off_the_locked_line_does_not() -> void:
	await _setup(60.0)
	var hp0: int = _hero.hp
	var locked: bool = false
	for i: int in 700:
		await _wait(1)
		if _c.state == &"tell" and _c.state_f >= int(_c.data.get("lock_f", 26)) + 1:
			locked = true
			break
	assert_bool(locked).override_failure_message("no swoop began in 700 ticks").is_true()
	_hero.global_position.x -= 80.0 if _c.global_position.x > _hero.global_position.x else -80.0  # a few steps off the locked line, away from it
	for i: int in 90:
		await _wait(1)
	assert_int(_hero.hp).override_failure_message("stepping 80 px off the locked line still got him hit (hp %d -> %d)" % [hp0, _hero.hp]).is_equal(hp0)


func test_standing_still_under_a_swoop_gets_him_hit() -> void:
	await _setup(60.0)
	var hp0: int = _hero.hp
	for i: int in 900:
		await _wait(1)
		if _hero.hp < hp0:
			break
	print("R35C CROW standing still: hero hp %d -> %d, swoops %d" % [hp0, _hero.hp, _c.r35_swoops])
	assert_int(_hero.hp).override_failure_message("a hero standing still under it was never hit in 900 ticks").is_less(hp0)


func test_off_side_is_the_run_28_crow_perch_dive_crash() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	await _setup(60.0)
	for i: int in 260:
		await _wait(1)
	assert_int(_c.crashes).override_failure_message("OFF = Run 28: it dives and crashes into the floor").is_greater_equal(1)
	assert_int(_c.r35_ph).is_equal(0)
