extends GdUnitTestSuite
## Run 63 lane K (the grapple's refinements, FEEL > R63 COMBAT; GG 1 Dec: "refind grappel controls"): rows pinned on both sides.
##   OFF: no rim node, no target, a press is never held, a jump mid-pull keeps Grapple's 20-tick keep (Run 62 exactly).
##   ON: the ONE ring E would take (in reach, on the aim) is the target and wears the rim node; a ring out of reach is not; a sealed hook (R63Hex)
##   has no target and drops a held press; a jump that lets go mid-pull leaves keep_until at most 1 tick ahead; a press while the ring is just out of
##   reach is held and throws at it once it is in reach (tools/r63k/hook_probe: 20 of 20 ON, 0 of 20 OFF).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	R61Scope.register_f2()
	R62Scope.register_f2()
	R63Hex.reset_for_test()


func after_test() -> void:
	for a: StringName in [&"grapple", &"jump", &"move_right", &"move_left"]:
		Input.action_release(a)
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R63Hex.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _setup(on: bool) -> Array[GrappleRing]:
	F2Tunables.set_value(R63Scope.ROW_COMBAT, on)
	_hero = MoveKit.arena(get_tree(), Vector2(100, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	var near: GrappleRing = GrappleRing.new()
	near.global_position = Vector2(300, FLOOR_Y - 160)
	_hero.get_parent().add_child(near)
	var far: GrappleRing = GrappleRing.new()
	far.global_position = Vector2(560, FLOOR_Y - 120)
	_hero.get_parent().add_child(far)
	return [near, far]


func test_off_no_rim_no_target_no_hold() -> void:
	var rings: Array[GrappleRing] = _setup(false)
	await _wait(3)
	_hero.grapple.aim_point = rings[0].global_position
	assert_object(_hero.get_node_or_null(^"R63RingRim")).is_null()
	assert_object(R63Grapple.target(_hero.grapple)).is_null()
	assert_bool(R63Grapple.buffer(_hero.grapple, true)).is_true()  # (Grapple.tick never asks it with the row OFF; the answer is the press as is)


func test_on_the_ring_e_would_take_wears_the_rim() -> void:
	var rings: Array[GrappleRing] = _setup(true)
	await _wait(3)
	_hero.grapple.aim_point = rings[0].global_position
	await _wait(2)
	assert_object(R63Grapple.target(_hero.grapple)).is_same(rings[0])
	var rim: R63RingRim = _hero.get_node_or_null(^"R63RingRim") as R63RingRim
	assert_object(rim).is_not_null()
	assert_object(rim.target).is_same(rings[0])
	_hero.grapple.aim_point = rings[1].global_position
	await _wait(2)
	assert_object(R63Grapple.target(_hero.grapple)).override_failure_message("out of reach: no rim").is_null()


func test_on_a_sealed_hook_has_no_target_and_drops_a_held_press() -> void:
	var rings: Array[GrappleRing] = _setup(true)
	await _wait(3)
	_hero.grapple.aim_point = rings[0].global_position
	_hero.grapple.r63k_pend = 6
	R63Hex.seal(_hero, &"grapple")
	await _wait(2)
	assert_object(R63Grapple.target(_hero.grapple)).is_null()
	assert_int(_hero.grapple.r63k_pend).is_equal(0)
	assert_int(_hero.grapple.throws).is_equal(0)


func test_on_a_press_just_out_of_reach_waits_and_hooks() -> void:
	var rings: Array[GrappleRing] = _setup(true)
	await _wait(3)
	rings[0].global_position = Vector2(100 + 330, FLOOR_Y - 30 - 60)  # about 30 px past the reach
	_hero.grapple.aim_point = rings[0].global_position
	assert_object(R63Grapple.target(_hero.grapple)).is_null()
	assert_object(R63Grapple.target(_hero.grapple, R63Grapple.COMING_PX)).is_same(rings[0])
	assert_bool(R63Grapple.buffer(_hero.grapple, true)).override_failure_message("held, not thrown").is_false()
	assert_int(_hero.grapple.r63k_pend).is_equal(R63Grapple.BUFFER_F)
	rings[0].global_position = Vector2(100 + 250, FLOOR_Y - 30 - 60)  # now in reach (as if he ran in)
	assert_bool(R63Grapple.buffer(_hero.grapple, false)).override_failure_message("thrown at the ring the tick it is in reach").is_true()
	assert_int(_hero.grapple.r63k_pend).is_equal(0)


func test_on_a_jump_mid_pull_gives_control_back_within_a_tick() -> void:
	var rings: Array[GrappleRing] = _setup(true)
	await _wait(3)
	_hero.grapple.aim_point = rings[0].global_position
	Input.action_press(&"grapple")
	await _wait(2)
	Input.action_release(&"grapple")
	for i: int in 30:
		await _wait(1)
		if _hero.grapple.phase == Grapple.PHASE_PULL and _hero.grapple._pulled >= 4:
			break
	assert_str(String(_hero.grapple.phase)).is_equal("pull")
	R63Grapple.after_release(_hero.grapple, &"jump", Grapple.PHASE_PULL)
	_hero.grapple.keep_until = _hero.tick + 20
	R63Grapple.after_release(_hero.grapple, &"jump", Grapple.PHASE_PULL)
	assert_int(_hero.grapple.keep_until - _hero.tick).is_less_equal(R63Grapple.CANCEL_KEEP_F)
	_hero.grapple.keep_until = _hero.tick + 20
	R63Grapple.after_release(_hero.grapple, &"jump", Grapple.PHASE_HOLD)  # a jump from the hold (and the slingshot, which never calls it): untouched
	assert_int(_hero.grapple.keep_until - _hero.tick).is_equal(20)
