extends GdUnitTestSuite
## Leviathan Line (night doc 9.1.3, relic id "line"), measured on the real hero from Bridge logs and events.
## Row i of a log is the hero after tick i. Geometry: the arena floor is y 448, the hero's chest (hook origin) is 30 px above his feet.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CHEST: Vector2 = Vector2(0.0, FLOOR_Y - 30.0)
## Day 01 re-tune (docs/day01/research_terraria.md 4 and R10): pull 12 -> 11 px/f, boost 2 -> 0, hook 14 -> 12 px/f, range 176 -> 240,
## cooldown 6 -> 0. The numbers below follow the new defaults; each changed assertion says so.
const PULL: float = 11.0  ## px/f (TuningData.grapple_pull_px_f default)
const BOOST: float = 0.0

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"a3_grapple_v2", false)  # Run 03 A3: this suite is about the Night 02 grapple (the new feel has its own tests: r3_a3_test)
	F2Tunables.set_value(&"a3_attack_hooked", false)


func after_test() -> void:
	F2Tunables.end_test()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	for a: StringName in [&"jump", &"attack_a", &"dash", &"grapple", &"move_right", &"move_left", &"move_up", &"move_down"]:
		Input.action_release(a)


## A flat arena with the relic on, optional solid boxes and rings.
func _arena(solids: Array[Rect2] = [], rings: Array[Vector2] = [], relics: Array = ["line"], preset: String = "crisp") -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), preset)
	_hero.relics.set_from(relics)
	for r: Rect2 in solids:
		MoveKit.box(_hero.get_parent(), r)
	for p: Vector2 in rings:
		var ring: GrappleRing = GrappleRing.new()
		ring.global_position = p
		_hero.get_parent().add_child(ring)
	if not rings.is_empty():
		_hero.grapple.aim_point = rings[0]  # a free aim straight at the first ring
	return _hero


func _play(length: int, holds: Dictionary, relics: Array = ["line"], extra: Dictionary = {}) -> Array[Dictionary]:
	var ex: Dictionary = {"relics": relics}
	ex.merge(extra)
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds, ex))


func _events(what: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var bridge: Node = get_tree().root.get_node("Bridge")
	for e: Dictionary in (bridge.get("events") as Array[Dictionary]):
		if e.get("kind", "") == "grapple" and e.get("what", "") == what:
			out.append(e)
	return out


func _first_phase(rows: Array[Dictionary], phase: String, from: int = 0) -> int:
	return MoveKit.first(rows, from, func(r: Dictionary) -> bool: return r["gp"] == phase)


# ------------------------------------------------------------------ latch
func test_the_hook_latches_on_a_solid_tile_up_and_forward_by_default() -> void:
	var solids: Array[Rect2] = [Rect2(-200, 240, 600, 92)]  # a ceiling, underside at y 332
	var hero: Hero = _arena(solids)
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(60, {"grapple": [[10, 12]]})
	var lat: Array[Dictionary] = _events("latch")
	assert_int(lat.size()).is_equal(1)
	assert_str(String(lat[0]["anchor"])).is_equal("tile")
	# default aim = up and forward at 45 degrees: the hook meets the ceiling (y 332) about 86 px right of the chest
	assert_float(float(lat[0]["y"])).is_between(330.0, 337.0)
	assert_float(float(lat[0]["x"])).is_between(80.0, 92.0)
	var pull: int = _first_phase(rows, "pull")
	assert_int(pull).is_greater(0)
	assert_str(String(rows[pull]["state"])).is_equal("grapple")
	assert_int(hero.grapple.latches).is_equal(1)


func test_the_hook_latches_on_a_ring_and_the_pull_ends_exactly_on_its_centre() -> void:
	var ring_at: Vector2 = Vector2(100.0, CHEST.y - 100.0)
	var hero: Hero = _arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(70, {"grapple": [[10, 12]]})
	var lat: Array[Dictionary] = _events("latch")
	assert_int(lat.size()).is_equal(1)
	assert_str(String(lat[0]["anchor"])).is_equal("ring")
	var hold: int = _first_phase(rows, "hold")
	assert_int(hold).override_failure_message("never reached the ring").is_greater(0)
	# the chest sits on the ring centre (feet 30 px below it)
	assert_float(float(rows[hold]["x"])).is_equal_approx(ring_at.x, 0.6)
	assert_float(float(rows[hold]["y"])).is_equal_approx(ring_at.y + 30.0, 0.6)
	assert_bool(hero.grapple.anchor_kind == &"ring").is_true()


func test_a_miss_flies_the_range_then_retracts_and_never_latches() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(80, {"grapple": [[10, 12]]})
	assert_int(hero.grapple.throws).is_equal(1)
	assert_int(hero.grapple.latches).is_equal(0)
	assert_int(hero.grapple.misses).is_equal(1)
	var thr: int = _first_phase(rows, "throw")
	var ret: int = _first_phase(rows, "retract", thr)
	assert_int(ret).is_greater(thr)
	# flight: 12 px/f for 240 px = 20 ticks; the miss is called on the tick the range runs out (Day 01: was 14 px/f for 176 px)
	assert_int(ret - thr).is_between(18, 21)
	var far: Vector2 = Vector2(float(rows[ret]["hx"]), float(rows[ret]["hy"]))
	assert_float(far.distance_to(CHEST)).is_between(236.0, 244.0)  # 15 tiles
	var none: int = _first_phase(rows, "none", ret)
	assert_int(none).override_failure_message("the hook never came home").is_greater(ret)
	for r: Dictionary in rows:
		assert_str(String(r["state"])).is_not_equal("grapple")


# ------------------------------------------------------------------ pull
func test_the_pull_is_a_constant_whole_pixel_speed_with_no_gravity() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 80.0)
	var hero: Hero = _arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(70, {"grapple": [[10, 12]]})
	var pull: int = _first_phase(rows, "pull")
	var hold: int = _first_phase(rows, "hold")
	assert_int(hold).is_greater(pull)
	# every full pull step is a WHOLE-pixel step (no 8-9-8-9 judder) whose length is the pull speed within 6 percent, and the
	# straight line to the ring is never bent by gravity
	var from: Vector2 = Vector2(float(rows[pull - 1]["x"]), float(rows[pull - 1]["y"]))
	var dir: Vector2 = (ring_at - (from + Vector2(0.0, -30.0))).normalized()
	var full: int = 0
	var prev_step: Vector2 = Vector2.ZERO
	var changes: int = 0
	for i: int in range(pull + 1, hold - 1):
		var a: Vector2 = Vector2(float(rows[i - 1]["x"]), float(rows[i - 1]["y"]))
		var b: Vector2 = Vector2(float(rows[i]["x"]), float(rows[i]["y"]))
		var st: Vector2 = b - a
		assert_float(absf(st.x - roundf(st.x)) + absf(st.y - roundf(st.y))).override_failure_message("row %d step %s is not whole pixels" % [i, st]).is_less(0.02)
		# a whole-pixel step is off the exact speed by at most 0.75 px (Grapple.STEP_LEN_TOL)
		assert_float(st.length()).override_failure_message("row %d step %.3f" % [i, st.length()]).is_between(PULL - 0.75, PULL + 0.75)
		# review fix (wave close): ONE step held, re-aimed at most once on a straight latch (was: any 1 px change allowed, so
		# -9,-9,-8,-9,-8 passed although it is the 8-9-8-9 judder)
		if prev_step != Vector2.ZERO and st.distance_to(prev_step) > 0.02:  # float noise is not a change
			changes += 1
		prev_step = st
		var off: float = absf((b - from).cross(dir))  # distance from the straight line
		assert_float(off).override_failure_message("row %d is %.3f px off the line (gravity?)" % [i, off]).is_less(2.5)
		full += 1
	assert_int(full).is_greater(5)
	assert_int(changes).override_failure_message("the pull step changed %d times (judder)" % changes).is_less_equal(1)
	# the speed column is the same number on every pulled row
	var v: float = Vector2(float(rows[pull + 2]["vx"]), float(rows[pull + 2]["vy"])).length()
	assert_float(v).is_between((PULL - 0.75) * 60.0, (PULL + 0.75) * 60.0)
	assert_bool(hero.grapple.attached()).is_true()


func test_at_the_anchor_the_hero_is_held_until_he_jumps() -> void:
	var ring_at: Vector2 = Vector2(100.0, CHEST.y - 100.0)
	_arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(130, {"grapple": [[10, 12]], "jump": [[100, 104]]})
	var hold: int = _first_phase(rows, "hold")
	assert_int(hold).is_greater(0)
	var jump: int = MoveKit.first(rows, hold, func(r: Dictionary) -> bool: return r["gp"] != "hold")
	assert_int(jump).override_failure_message("nothing ended the hold").is_greater(hold + 40)  # held for dozens of ticks
	for i: int in range(hold, jump):
		assert_str(String(rows[i]["state"])).is_equal("grapple")
		assert_float(float(rows[i]["x"])).is_equal_approx(float(rows[hold]["x"]), 0.01)
		assert_float(float(rows[i]["y"])).is_equal_approx(float(rows[hold]["y"]), 0.01)  # no gravity while holding
		assert_float(float(rows[i]["vy"])).is_equal(0.0)
	# the jump from the anchor rises (a plain full jump; Day 01: no boost any more), the hero leaves the hold
	assert_str(String(rows[jump]["state"])).is_equal("air")
	assert_float(float(rows[jump]["vy"])).is_less(-300.0)


# ------------------------------------------------------------------ release (the slingshot)
## Day 01 (R10): jumping off a pull keeps the speed with NO boost (was + 2 px/f).
func test_jumping_off_a_pull_keeps_at_least_90_percent_of_the_pull_speed_and_adds_no_boost() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	var hero: Hero = _arena([], [ring_at])
	await get_tree().physics_frame
	# jump pressed in the middle of the pull (about 6 ticks after the latch)
	var rows: Array[Dictionary] = await _play(90, {"grapple": [[10, 12]], "jump": [[22, 24]]})
	var rel: Array[Dictionary] = _events("release")
	assert_int(rel.size()).is_equal(1)
	assert_str(String(rel[0]["how"])).is_equal("jump")
	assert_str(String(rel[0]["from"])).is_equal("pull")
	var speed: float = float(rel[0]["speed"])
	assert_float(speed).override_failure_message("release speed %.1f px/s" % speed).is_greater_equal((0.9 * PULL + BOOST) * 60.0)
	assert_float(float(rel[0]["boost"])).is_equal(0.0)
	assert_float(speed).is_less_equal((PULL + 0.75) * 60.0)  # nothing on top of the pull speed
	assert_int(hero.grapple.slingshots).is_equal(1)
	# the very next rows still fly at that speed (gravity takes about 0.5 px/f per tick), upward and forward
	var i: int = _first_phase(rows, "release")
	var after: Vector2 = Vector2(float(rows[i]["vx"]), float(rows[i]["vy"]))
	assert_float(after.length()).is_greater_equal(0.9 * PULL * 60.0)
	assert_float(after.x).is_greater(0.0)
	assert_float(after.y).is_less(0.0)
	assert_str(String(rows[i]["state"])).is_equal("air")


func test_a_slingshot_is_free_it_does_not_use_up_the_bottled_sigh_air_jump() -> void:
	var ring_at: Vector2 = Vector2(100.0, CHEST.y - 100.0)
	var hero: Hero = _arena([], [ring_at], ["line", "sigh"])
	await get_tree().physics_frame
	# throw, pull, slingshot (jump), then a second press in the air: the double jump is still there
	var rows: Array[Dictionary] = await _play(120, {"grapple": [[10, 12]], "jump": [[22, 24], [50, 54]]}, ["line", "sigh"])
	var rel: int = _first_phase(rows, "release")
	assert_int(rel).is_greater(0)
	assert_int(int(rows[rel]["adj"])).override_failure_message("the slingshot used the air jump").is_equal(1)
	assert_int(int(rows[rows.size() - 1]["dj"])).override_failure_message("the double jump after the slingshot did not happen").is_equal(1)
	assert_int(hero.double_jumps_total).is_equal(1)


func test_drop_releases_with_the_speed_kept_and_no_boost() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	_arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(90, {"grapple": [[10, 12]], "move_down": [[22, 26]]})
	var rel: Array[Dictionary] = _events("release")
	assert_int(rel.size()).is_equal(1)
	assert_str(String(rel[0]["how"])).is_equal("drop")
	assert_float(float(rel[0]["boost"])).is_equal(0.0)
	assert_float(float(rel[0]["speed"])).is_between((PULL - 0.75) * 60.0, (PULL + 0.75) * 60.0)  # the pull speed (whole-pixel step), no boost
	var i: int = _first_phase(rows, "release")
	assert_str(String(rows[i]["state"])).is_equal("air")


func test_the_released_speed_bleeds_slower_than_plain_air_friction() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	var hero: Hero = _arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(70, {"grapple": [[10, 12]], "jump": [[22, 24]]})
	var i: int = _first_phase(rows, "release")
	var vx0: float = float(rows[i]["vx"])
	var vx8: float = float(rows[i + 8]["vx"])
	var drop: float = vx0 - vx8
	var carry_f: float = hero.tuning.grapple_carry_friction
	assert_float(drop).override_failure_message("lost %.1f px/s in 8 ticks" % drop).is_less(carry_f * 8.0 / 60.0 + 4.0)
	assert_float(drop).is_less(hero.tuning.air_friction * 8.0 / 60.0 - 20.0)  # plain air friction would have taken more
	assert_bool(bool(rows[i]["gc"])).is_true()


## Day 01 (R10): latching gives back the air dash and the Bottled Sigh air jump and resets the fall (was: latching refreshes nothing).
func test_latching_refills_the_air_jump_and_the_air_dash_and_resets_the_fall() -> void:
	var ring_at: Vector2 = Vector2(220.0, CHEST.y - 170.0)
	var hero: Hero = _arena([], [ring_at], ["line", "sigh"])
	hero.grapple.aim_point = null  # the tape aims
	await get_tree().physics_frame
	# a full jump, the double jump at 18, the air dash at 22 (8 f since GG 18 Nov): both spent in the air; the hook thrown at 30 latches on the ring
	# (Run 33 P: thrown at 36 it latched on 49, after he had landed on 45: the 8-frame dash holds him up 4 ticks less)
	var rows: Array[Dictionary] = await _play(90, {"jump": [[10, 16], [18, 20]], "dash": [[22, 24]], "grapple": [[30, 32]]}, ["line", "sigh"],
		{"aim": [[26, 70, ring_at.x, ring_at.y]]})
	var pull: int = _first_phase(rows, "pull")
	assert_int(pull).override_failure_message("never latched").is_greater(0)
	assert_bool(bool(rows[pull - 2]["floor"])).override_failure_message("landed before the latch").is_false()
	assert_int(int(rows[pull - 2]["adj"])).override_failure_message("the double jump was not spent before the latch").is_equal(0)
	assert_int(int(rows[pull - 2]["adl"])).override_failure_message("the air dash was not spent before the latch").is_equal(0)
	assert_int(int(rows[pull]["adj"])).is_equal(1)
	assert_int(int(rows[pull]["adl"])).is_equal(hero.tuning.dash_air_n)
	assert_int(hero.double_jumps_total).is_equal(1)


## Day 01 (R10): a new throw replaces the old hook, even while the first one is still flying (no cooldown).
func test_a_new_throw_replaces_a_hook_still_in_flight() -> void:
	var ring_at: Vector2 = Vector2(-120.0, CHEST.y - 120.0)
	var hero: Hero = _arena([], [ring_at])
	hero.grapple.aim_point = null
	await get_tree().physics_frame
	# the first hook goes up and right into empty air; 4 ticks later a second one is thrown at the ring on the left
	var rows: Array[Dictionary] = await _play(70, {"grapple": [[10, 12], [14, 16]]}, ["line"], {"aim": [[10, 11, 300.0, CHEST.y - 300.0], [14, 15, ring_at.x, ring_at.y]]})
	assert_int(hero.grapple.throws).is_equal(2)
	assert_int(hero.grapple.misses).is_equal(0)  # the first hook never flew its range: it was replaced
	assert_int(hero.grapple.latches).is_equal(1)
	var lat: Array[Dictionary] = _events("latch")
	assert_float(float(lat[0]["x"])).is_equal_approx(ring_at.x, 0.6)
	assert_float(float(rows[14]["hx"])).is_less(float(rows[13]["hx"]))  # the hook head jumped back to the chest and goes left
	assert_int(hero.tuning.grapple_cd_f).is_equal(0)


# ------------------------------------------------------------------ cancels and re-hook
func test_a_second_press_in_the_air_re_hooks_a_second_ring() -> void:
	var first: Vector2 = Vector2(100.0, CHEST.y - 100.0)
	var second: Vector2 = Vector2(180.0, CHEST.y - 190.0)
	var hero: Hero = _arena([], [first, second])
	hero.grapple.aim_point = null  # the tape aims
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(140, {"grapple": [[10, 12], [60, 62]]}, ["line"], {"aim": [[10, 11, first.x, first.y], [60, 61, second.x, second.y]]})
	assert_int(hero.grapple.latches).is_equal(2)
	assert_int(hero.grapple.rehooks).is_equal(1)
	var at: Array[Dictionary] = _events("latch")
	assert_float(float(at[1]["x"])).is_equal_approx(second.x, 0.6)
	assert_float(float(at[1]["y"])).is_equal_approx(second.y, 0.6)
	assert_int(_first_phase(rows, "hold", _first_phase(rows, "pull", 62))).is_greater(0)


func test_dash_cancels_the_pull_and_keeps_going_at_dash_speed() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	_arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(90, {"grapple": [[10, 12]], "dash": [[32, 34]], "move_right": [[32, 50]]})
	var rel: Array[Dictionary] = _events("release")
	assert_int(rel.size()).is_equal(1)
	assert_str(String(rel[0]["how"])).is_equal("dash")
	var i: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return r["state"] == "dash")
	assert_int(i).is_greater(0)
	assert_float(absf(float(rows[i]["vx"]))).is_greater_equal(PULL * 60.0 * 0.9)  # at least the pull speed, no dead stop
	assert_int(int(rows[i]["adl"])).is_equal(0)  # it was the one air dash
	assert_str(String(rows[i - 1]["state"])).is_equal("grapple")  # the tick before it was still being pulled


func test_an_attack_cancels_the_pull_and_keeps_the_momentum() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	_arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(60, {"grapple": [[10, 12]], "attack_a": [[22, 24]]})
	var rel: Array[Dictionary] = _events("release")
	assert_int(rel.size()).is_equal(1)
	assert_str(String(rel[0]["how"])).is_equal("attack")
	var i: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return r["state"] == "attack")
	assert_int(i).is_greater(0)
	assert_float(Vector2(float(rows[i]["vx"]), float(rows[i]["vy"])).length()).is_greater(PULL * 60.0 * 0.5)


func test_a_hit_cuts_the_rope() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	var hero: Hero = _arena([], [ring_at])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(24, {"grapple": [[10, 12]]})
	assert_str(String(rows[rows.size() - 1]["gp"])).is_equal("pull")
	assert_bool(hero.take_hit(1, hero.global_position + Vector2(30, 0))).is_true()
	assert_str(String(hero.grapple_phase)).is_not_equal("pull")
	assert_str(String(hero.state)).is_equal("stagger")
	assert_bool(hero.grapple.attached()).is_false()


# ------------------------------------------------------------------ the relic gate
func test_without_the_relic_the_grapple_key_does_nothing() -> void:
	var ring_at: Vector2 = Vector2(100.0, CHEST.y - 100.0)
	var hero: Hero = _arena([], [ring_at], [])
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(60, {"grapple": [[10, 12], [20, 22]]}, [])
	assert_int(hero.grapple.throws).is_equal(0)
	assert_int(hero.grapple.latches).is_equal(0)
	for r: Dictionary in rows:
		assert_str(String(r["gp"])).is_equal("none")
		assert_str(String(r["state"])).is_not_equal("grapple")


func test_switching_the_relic_off_mid_pull_lets_go() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	var hero: Hero = _arena([], [ring_at])
	await get_tree().physics_frame
	await _play(22, {"grapple": [[10, 12]]})
	assert_bool(hero.grapple.attached()).is_true()
	hero.relics.set_on(&"line", false)
	assert_bool(hero.grapple.attached()).is_false()
	assert_str(String(hero.state)).is_equal("air")


# ------------------------------------------------------------------ aim
func test_eight_directions_from_the_held_keys_and_up_forward_by_default() -> void:
	var hero: Hero = _arena()
	await get_tree().physics_frame
	var g: Grapple = hero.grapple
	var cases: Array = [
		[[], 1, Vector2(1.0, -1.0).normalized()],
		[[], -1, Vector2(-1.0, -1.0).normalized()],
		[[&"move_right"], 1, Vector2(1.0, 0.0)],
		[[&"move_left"], 1, Vector2(-1.0, 0.0)],
		[[&"move_up"], 1, Vector2(0.0, -1.0)],
		[[&"move_down"], 1, Vector2(0.0, 1.0)],
		[[&"move_up", &"move_right"], 1, Vector2(1.0, -1.0).normalized()],
		[[&"move_up", &"move_left"], 1, Vector2(-1.0, -1.0).normalized()],
		[[&"move_down", &"move_right"], 1, Vector2(1.0, 1.0).normalized()],
		[[&"move_down", &"move_left"], 1, Vector2(-1.0, 1.0).normalized()],
	]
	for c: Array in cases:
		for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
			Input.action_release(a)
		for a: StringName in (c[0] as Array):
			Input.action_press(a)
		hero.facing = int(c[1])
		hero.input.sample()
		var got: Vector2 = g.aim_vector()
		var want: Vector2 = c[2] as Vector2
		assert_float(got.distance_to(want)).override_failure_message("keys %s facing %d: %s want %s" % [c[0], c[1], got, want]).is_less(0.001)
	# a free aim at a world point points at it
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)
	hero.input.sample()
	g.aim_point = g.pull_point() + Vector2(30.0, -40.0)
	assert_float(g.aim_vector().distance_to(Vector2(0.6, -0.8))).is_less(0.001)


func test_sixteen_hook_angles_start_right_and_run_clockwise() -> void:
	assert_int(Grapple.angle_index(Vector2.RIGHT)).is_equal(0)
	assert_int(Grapple.angle_index(Vector2(1.0, 1.0))).is_equal(2)  # down-right
	assert_int(Grapple.angle_index(Vector2.DOWN)).is_equal(4)
	assert_int(Grapple.angle_index(Vector2.LEFT)).is_equal(8)
	assert_int(Grapple.angle_index(Vector2.UP)).is_equal(12)
	assert_int(Grapple.angle_index(Vector2(1.0, -1.0))).is_equal(14)  # up-right
	assert_int(Grapple.angle_index(Vector2.from_angle(deg_to_rad(11.0)))).is_equal(0)  # 11 degrees rounds to 0, 12 to 1
	assert_int(Grapple.angle_index(Vector2.from_angle(deg_to_rad(12.0)))).is_equal(1)
	var sheet: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/fx/relic_hook/relic_hook.png"))
	assert_int(sheet.get_width()).is_equal(16 * GrappleRope.CELL)
	assert_int(sheet.get_height()).is_equal(GrappleRope.CELL)
	for y: int in sheet.get_height():
		for x: int in sheet.get_width():
			var a: float = sheet.get_pixel(x, y).a
			assert_bool(a == 0.0 or a == 1.0).override_failure_message("pixel %d,%d alpha %s" % [x, y, a]).is_true()


# ------------------------------------------------------------------ the rope
func test_the_rope_is_whole_pixels_one_pixel_wide_and_never_scaled_or_rotated() -> void:
	var ring_at: Vector2 = Vector2(130.0, CHEST.y - 90.0)
	var hero: Hero = _arena([], [ring_at])
	await get_tree().physics_frame
	for stop: int in [14, 18, 40]:  # in flight, mid-pull, held
		hero.grapple.aim_point = ring_at
		await _play(stop, {"grapple": [[10, 12]]})
		var rope: GrappleRope = hero.grapple.rope
		assert_object(rope).is_not_null()
		var px: PackedVector2Array = rope.pixels
		assert_int(px.size()).override_failure_message("stop %d: no rope pixels" % stop).is_greater(2)
		for i: int in px.size():
			assert_float(px[i].x).is_equal(roundf(px[i].x))
			assert_float(px[i].y).is_equal(roundf(px[i].y))
			if i > 0:
				var step: Vector2 = px[i] - px[i - 1]
				assert_bool(absf(step.x) <= 1.0 and absf(step.y) <= 1.0 and step != Vector2.ZERO).override_failure_message("step %s" % step).is_true()
		var span: Vector2 = px[px.size() - 1] - px[0]
		assert_int(px.size()).is_equal(maxi(int(absf(span.x)), int(absf(span.y))) + 1)  # exactly one pixel per step along the long axis
		assert_vector(rope.scale).is_equal(Vector2.ONE)
		assert_float(rope.rotation).is_equal(0.0)
		assert_bool(rope.top_level).is_true()
		assert_vector(Vector2(rope.hand_pixel())).is_equal(px[0])
		assert_vector(Vector2(rope.head_center)).is_equal(px[px.size() - 1])
		hero.grapple.cancel(&"test")
		hero.set_state(&"idle")
	assert_bool(rope_colors_are_master()).is_true()


func test_bresenham_lines_are_one_pixel_wide_in_every_direction() -> void:
	for d: Vector2i in [Vector2i(30, 0), Vector2i(0, -30), Vector2i(20, 20), Vector2i(-31, 7), Vector2i(5, -29), Vector2i(-17, -17), Vector2i(0, 0)]:
		var px: PackedVector2Array = GrappleRope.line_pixels(Vector2i(100, 200), Vector2i(100, 200) + d)
		assert_int(px.size()).is_equal(maxi(absi(d.x), absi(d.y)) + 1)
		assert_vector(px[0]).is_equal(Vector2(100, 200))
		assert_vector(px[px.size() - 1]).is_equal(Vector2(100 + d.x, 200 + d.y))
		for i: int in range(1, px.size()):
			var step: Vector2 = px[i] - px[i - 1]
			assert_bool(absf(step.x) <= 1.0 and absf(step.y) <= 1.0).is_true()


func rope_colors_are_master() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	var master: Array = (parsed as Dictionary)["master"] as Array
	var hexes: Array[String] = []
	for v: Variant in master:
		hexes.append(String((v as Dictionary)["hex"]).to_lower())
	for c: Color in [GrappleRope.COLOR_A, GrappleRope.COLOR_B, GrappleRing.STEEL_HI, GrappleRing.STEEL_MID, GrappleRing.STEEL_LO, GrappleRing.GOLD_A, GrappleRing.GOLD_B]:
		if not ("#" + c.to_html(false)) in hexes:
			return false
	return true


# ------------------------------------------------------------------ Day 01 wave-close review fixes (Classic, the default)
## Review 3: on any straight latch the pull keeps ONE whole-pixel step and re-aims at most once, never more than 2.5 px off the
## straight line, and the last step lands exactly on the ring. Rings at several angles and distances (gap-ring-like 100 px,
## ledge-like steep, combo-like shallow), on Classic.
func test_a_straight_latch_keeps_one_step_and_changes_it_at_most_once() -> void:
	for ring_off: Vector2 in [Vector2(70.0, -75.0), Vector2(100.0, -100.0), Vector2(40.0, -130.0), Vector2(130.0, -40.0),
			Vector2(-90.0, -110.0), Vector2(150.0, -60.0)]:
		var ring_at: Vector2 = CHEST + ring_off
		var hero: Hero = _arena([], [ring_at], ["line"], "classic")
		await get_tree().physics_frame
		var rows: Array[Dictionary] = await _play(70, {"grapple": [[10, 12]]})
		var pull: int = _first_phase(rows, "pull")
		var hold: int = _first_phase(rows, "hold")
		assert_int(hold).override_failure_message("%s: never reached the ring" % ring_off).is_greater(pull)
		var from: Vector2 = Vector2(float(rows[pull - 1]["x"]), float(rows[pull - 1]["y"]))
		var dir: Vector2 = (ring_at - (from + Vector2(0.0, -30.0))).normalized()
		var prev: Vector2 = Vector2.ZERO
		var changes: int = 0
		var steps: Array[Vector2] = []
		for i: int in range(pull + 1, hold - 1):
			var b: Vector2 = Vector2(float(rows[i]["x"]), float(rows[i]["y"]))
			var st: Vector2 = b - Vector2(float(rows[i - 1]["x"]), float(rows[i - 1]["y"]))
			steps.append(st)
			if prev != Vector2.ZERO and st.distance_to(prev) > 0.02:
				changes += 1
			prev = st
			assert_float(absf((b - from).cross(dir))).override_failure_message("%s row %d off the line" % [ring_off, i]).is_less(2.5)
		assert_int(changes).override_failure_message("%s: %d step changes %s" % [ring_off, changes, steps]).is_less_equal(1)
		assert_int(hero.grapple.step_changes).is_less_equal(1)
		assert_float(float(rows[hold]["x"])).is_equal_approx(ring_at.x, 0.01)  # the last step lands exactly on the ring
		assert_float(float(rows[hold]["y"])).is_equal_approx(ring_at.y + 30.0, 0.01)
		MoveKit.drop(_hero)
		_hero = null
		await get_tree().physics_frame


## Review 5: Classic hang -> jump is the Classic full jump: -300 px/s (5 px/f) held flat for the 14-frame sustained rise.
func test_classic_jump_from_the_hang_is_the_sustained_rise() -> void:
	var ring_at: Vector2 = Vector2(100.0, CHEST.y - 100.0)
	_arena([], [ring_at], ["line"], "classic")
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(140, {"grapple": [[10, 12]], "jump": [[100, 130]]})
	var hold: int = _first_phase(rows, "hold")
	assert_int(hold).is_greater(0)
	var jump: int = MoveKit.first(rows, hold, func(r: Dictionary) -> bool: return r["gp"] != "hold")
	assert_int(jump).is_greater(hold + 40)
	assert_str(String(rows[jump]["state"])).is_equal("air")
	var flat: int = 0
	for i: int in range(jump, jump + 20):
		if is_equal_approx(float(rows[i]["vy"]), -300.0):
			flat += 1
	assert_int(flat).override_failure_message("vy -300 on %d rows" % flat).is_equal(14)
	assert_float(float(rows[jump]["vy"])).is_equal(-300.0)


## Review 5: the latch refill (air jump + air dash) on Classic.
func test_classic_latching_refills_the_air_jump_and_the_air_dash() -> void:
	var ring_at: Vector2 = Vector2(200.0, CHEST.y - 170.0)
	var hero: Hero = _arena([], [ring_at], ["line", "sigh"], "classic")
	hero.grapple.aim_point = null
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(100, {"jump": [[10, 24], [26, 28]], "dash": [[30, 32]], "grapple": [[44, 46]]},
		["line", "sigh"], {"aim": [[38, 80, ring_at.x, ring_at.y]]})
	var pull: int = _first_phase(rows, "pull")
	assert_int(pull).override_failure_message("never latched").is_greater(0)
	assert_bool(bool(rows[pull - 2]["floor"])).override_failure_message("landed before the latch").is_false()
	assert_int(int(rows[pull - 2]["adj"])).override_failure_message("the double jump was not spent").is_equal(0)
	assert_int(int(rows[pull - 2]["adl"])).override_failure_message("the air dash was not spent").is_equal(0)
	assert_int(int(rows[pull]["adj"])).is_equal(1)
	assert_int(int(rows[pull]["adl"])).is_equal(hero.tuning.dash_air_n)


## Review 5: a new throw replaces a hook still in flight, on Classic.
func test_classic_a_new_throw_replaces_a_hook_still_in_flight() -> void:
	var ring_at: Vector2 = Vector2(-120.0, CHEST.y - 120.0)
	var hero: Hero = _arena([], [ring_at], ["line"], "classic")
	hero.grapple.aim_point = null
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _play(70, {"grapple": [[10, 12], [14, 16]]}, ["line"],
		{"aim": [[10, 11, 300.0, CHEST.y - 300.0], [14, 15, ring_at.x, ring_at.y]]})
	assert_int(hero.grapple.throws).is_equal(2)
	assert_int(hero.grapple.misses).is_equal(0)
	assert_int(hero.grapple.latches).is_equal(1)
	assert_float(float(_events("latch")[0]["x"])).is_equal_approx(ring_at.x, 0.6)
	assert_float(float(rows[14]["hx"])).is_less(float(rows[13]["hx"]))
