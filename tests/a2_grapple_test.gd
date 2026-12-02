extends GdUnitTestSuite
## Night 02 A2 (GG note 7): the grapple hooks any solid tile, a one-way platform (its face or its edge) and a ring, and a moving platform
## carries the anchor. Measured on the real hero with injected input; the older rules (pull speed, miss range, slingshot) are in
## tests/relic_grapple_test.gd.

const FLOOR_Y: float = MoveKit.FLOOR_Y  ## 448
const CHEST_Y: float = FLOOR_Y - 30.0

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"a3_grapple_v2", false)  # Run 03 A3: this suite is about the Night 02 grapple (the new feel has its own tests: r3_a3_test)
	F2Tunables.set_value(&"a3_attack_hooked", false)
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in [&"grapple", &"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _arena(aim: Vector2) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	_hero.grapple.aim_point = aim
	return _hero


## A one-way plank: layer 2, one_way_collision on, like the labs build them.
func _plank(rect: Rect2) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = rect.size
	cs.shape = rs
	cs.one_way_collision = true
	cs.position = rect.get_center()
	body.add_child(cs)
	_hero.get_parent().add_child(body)
	return body


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _throw() -> void:
	Input.action_press(&"grapple")
	await _wait(2)
	Input.action_release(&"grapple")


## Throws the hook and waits for it to latch (the hook flies 12 px per tick). False = it never latched.
func _latch(max_ticks: int = 40) -> bool:
	await _throw()
	for i: int in max_ticks:
		if _hero.grapple.latches > 0:
			await _wait(1)
			return true
		await _wait(1)
	return false


func _until_hold(max_ticks: int) -> int:
	for i: int in max_ticks:
		await _wait(1)
		if _hero.grapple.phase == Grapple.PHASE_HOLD:
			return i
	return -1


func test_the_hook_latches_on_a_solid_tile_pulls_and_holds() -> void:
	_arena(Vector2(160.0, CHEST_Y - 10.0))
	MoveKit.box(_hero.get_parent(), Rect2(120, 300, 60, 200))  # a wall 120 px to the right
	await _wait(2)
	assert_bool(await _latch()).is_true()
	assert_int(_hero.grapple.latches).is_equal(1)
	assert_str(String(_hero.grapple.anchor_kind)).is_equal("tile")
	assert_str(String(_hero.state)).is_equal("grapple")
	var t: int = await _until_hold(60)
	assert_int(t).override_failure_message("the pull never arrived").is_greater_equal(0)
	assert_float(_hero.global_position.x).is_between(90.0, 125.0)  # hanging against the wall face at x 120


func test_the_hook_latches_on_the_underside_of_a_one_way_platform_and_a_jump_lets_go() -> void:
	_arena(Vector2(30.0, 300.0))
	_plank(Rect2(-40, 296, 160, 8))
	await _wait(2)
	assert_bool(await _latch()).is_true()
	assert_int(_hero.grapple.latches).is_equal(1)
	assert_str(String(_hero.grapple.anchor_kind)).override_failure_message("a one-way platform is an anchor now").is_equal("platform")
	assert_float(_hero.grapple.anchor.y).is_between(300.0, 306.0)  # the underside of the plank
	assert_str(String(_hero.state)).is_equal("grapple")
	var t: int = await _until_hold(60)
	assert_int(t).is_greater_equal(0)
	# a hook above you is a swing: the hero hangs one rope length (48 px) under the plank, hand on the rope's end
	assert_bool(_hero.grapple.swinging).is_true()
	assert_float(_hero.grapple.pull_point().distance_to(_hero.grapple.anchor)).override_failure_message("the hand is not at the rope's end").is_between(_hero.grapple.swing_len_now - 4.0, _hero.grapple.swing_len_now + 4.0)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	assert_str(String(_hero.state)).is_not_equal("grapple")
	assert_int(_hero.grapple.releases).is_equal(1)
	assert_float(_hero.velocity.y).is_less(0.0)  # a full jump from the anchor


func test_with_the_swing_off_the_hand_reaches_a_platform_and_hangs_still() -> void:
	_arena(Vector2(30.0, 300.0))
	_plank(Rect2(-40, 296, 160, 8))
	await _wait(2)
	F2Tunables.set_value(&"grapple_swing_len", 0.0)
	assert_bool(await _latch()).is_true()
	var t: int = await _until_hold(60)
	assert_int(t).is_greater_equal(0)
	assert_bool(_hero.grapple.swinging).is_false()
	assert_float(_hero.grapple.pull_point().distance_to(_hero.grapple.anchor)).override_failure_message("the hand did not reach the platform").is_less_equal(10.0)


func test_the_hook_latches_on_the_edge_of_a_one_way_platform_from_the_side() -> void:
	_arena(Vector2(100.0, 388.0))
	_plank(Rect2(100, 384, 120, 8))  # the plank's left end is 100 px right of the hero, at hook height
	await _wait(2)
	assert_bool(await _latch()).is_true()
	assert_int(_hero.grapple.latches).is_equal(1)
	assert_str(String(_hero.grapple.anchor_kind)).is_equal("platform")
	assert_float(_hero.grapple.anchor.x).is_between(99.0, 104.0)
	var t: int = await _until_hold(80)
	assert_int(t).is_greater_equal(0)


func test_the_hook_latches_on_the_top_of_a_one_way_platform_from_above() -> void:
	_arena(Vector2(60.0, 330.0))
	_plank(Rect2(20, 330, 120, 8))  # above the hook's line: aim down-right onto its top face is not possible from the floor, so aim up
	_hero.global_position = Vector2(60.0, 330.0 - 4.0)  # the hero stands just above the plank, in the air
	_hero.velocity = Vector2.ZERO
	_hero.set_state(&"air")
	_hero.grapple.aim_point = Vector2(60.0, 330.0 + 40.0)  # straight down at the plank under his feet
	await _wait(1)
	await _throw()
	await _wait(2)
	assert_str(String(_hero.grapple.anchor_kind)).is_equal("platform")
	assert_float(_hero.grapple.anchor.y).is_between(328.0, 332.0)  # the top face


func test_a_hero_inside_a_plank_does_not_latch_on_it() -> void:
	_arena(Vector2(300.0, CHEST_Y))
	_plank(Rect2(-60, 414, 120, 8))  # the hero's chest (y 418) is inside this plank: he is passing through it
	await _wait(2)
	await _throw()
	await _wait(2)
	assert_int(_hero.grapple.latches).override_failure_message("latched on the plank he stands inside").is_equal(0)
	assert_str(String(_hero.grapple.phase)).is_equal("throw")


func test_the_hook_still_latches_on_a_ring_and_a_miss_still_retracts() -> void:
	_arena(Vector2(130.0, CHEST_Y - 80.0))
	var ring: GrappleRing = GrappleRing.new()
	ring.global_position = Vector2(130.0, CHEST_Y - 80.0)
	_hero.get_parent().add_child(ring)
	await _wait(2)
	assert_bool(await _latch()).is_true()
	assert_str(String(_hero.grapple.anchor_kind)).is_equal("ring")
	assert_float(_hero.grapple.anchor.distance_to(ring.global_position)).is_less(1.5)
	# a miss: nothing up there
	ring.queue_free()
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(90)
	_hero.grapple.aim_point = Vector2(0.0, -2000.0)
	var misses: int = _hero.grapple.misses
	await _throw()
	await _wait(40)
	assert_int(_hero.grapple.misses).is_greater(misses)


func test_a_moving_platform_carries_the_anchor_with_it() -> void:
	_arena(Vector2(60.0, 330.0))
	var mp: MovingPlatform = MovingPlatform.new()
	mp.position = Vector2(20.0, 320.0)
	mp.size_px = Vector2i(80, 8)
	mp.travel_px = Vector2i(60, 0)
	mp.wait_f = 0
	_hero.get_parent().add_child(mp)
	await _wait(2)
	assert_bool(await _latch()).is_true()
	assert_int(_hero.grapple.latches).is_equal(1)
	assert_object(_hero.grapple.anchor_body).is_same(mp)
	var x0: float = _hero.grapple.anchor.x
	await _wait(70)
	assert_float(absf(_hero.grapple.anchor.x - x0)).override_failure_message("the anchor stayed where it was latched").is_greater(8.0)
	assert_int(_hero.grapple.releases).override_failure_message("the hero let go of a moving platform").is_equal(0)


# ------------------------------------------------------------------ the swing
func test_a_hook_up_and_to_the_side_becomes_a_swing_and_a_jump_lets_go_with_its_speed() -> void:
	_arena(Vector2(90.0, 330.0))
	MoveKit.box(_hero.get_parent(), Rect2(40, 300, 160, 20))  # a ceiling, underside at y 320
	await _wait(2)
	assert_bool(await _latch()).is_true()
	var t: int = 0
	while t < 80 and not _hero.grapple.swinging:
		await _wait(1)
		t += 1
	assert_bool(_hero.grapple.swinging).override_failure_message("the pull never turned into a swing").is_true()
	assert_int(_hero.grapple.swings).is_equal(1)
	assert_str(String(_hero.grapple.phase)).is_equal("hold")
	assert_float(_hero.grapple.swing_len_now).is_between(36.0, 56.0)
	var first_theta: float = _hero.grapple.swing_theta
	assert_float(absf(first_theta)).override_failure_message("it should start away from straight down").is_greater(0.3)
	var crossed: bool = false
	var max_theta: float = 0.0
	var prev: float = first_theta
	for i: int in 100:
		await _wait(1)
		max_theta = maxf(max_theta, absf(_hero.grapple.swing_theta))
		if signf(_hero.grapple.swing_theta) != signf(prev) and absf(_hero.grapple.swing_theta) > 0.0:
			crossed = true
		prev = _hero.grapple.swing_theta
		assert_str(String(_hero.state)).is_equal("grapple")
		# the hand stays on the rope: its distance to the anchor is the rope length (within a few px of rounding)
		assert_float(_hero.grapple.pull_point().distance_to(_hero.grapple.anchor)).is_between(_hero.grapple.swing_len_now - 4.0, _hero.grapple.swing_len_now + 4.0)
	assert_bool(crossed).override_failure_message("a pendulum swings through the bottom").is_true()
	assert_float(max_theta).is_less_equal(1.46)
	# pump and let go
	Input.action_press(&"move_right")
	await _wait(40)
	Input.action_release(&"move_right")
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_str(String(_hero.state)).is_not_equal("grapple")
	assert_bool(_hero.grapple.swinging).is_false()
	assert_str(String(_hero.grapple.last_release["how"])).is_equal("jump")
	assert_float(_hero.velocity.y).override_failure_message("a jump out of a swing goes up").is_less(0.0)


func test_a_rope_length_of_zero_turns_the_swing_off() -> void:
	_arena(Vector2(90.0, 330.0))
	MoveKit.box(_hero.get_parent(), Rect2(40, 300, 160, 20))
	await _wait(2)
	F2Tunables.set_value(&"grapple_swing_len", 0.0)
	assert_bool(await _latch()).is_true()
	var t: int = await _until_hold(80)
	assert_int(t).override_failure_message("a hook on a ceiling never settled into a hang (the head stops the hand 16 px short)").is_greater_equal(0)
	assert_bool(_hero.grapple.swinging).is_false()
	assert_int(_hero.grapple.swings).is_equal(0)
	await _wait(10)
	assert_float(_hero.velocity.length()).is_equal(0.0)  # hanging still, as before


func test_a_ring_never_swings() -> void:
	_arena(Vector2(90.0, 330.0))
	var ring: GrappleRing = GrappleRing.new()
	ring.global_position = Vector2(90.0, 330.0)
	_hero.get_parent().add_child(ring)
	await _wait(2)
	assert_bool(await _latch()).is_true()
	var t: int = await _until_hold(80)
	assert_int(t).is_greater_equal(0)
	assert_bool(_hero.grapple.swinging).is_false()
