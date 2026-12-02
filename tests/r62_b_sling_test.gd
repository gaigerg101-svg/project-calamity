extends GdUnitTestSuite
## Run 62 lane B (FEEL > R62 HOOK SLING, R62Scope.sling()): a Jump in the 10-tick grace after arriving at a ring slings him along the ROPE's
## line (from where his hand was when the hook bit to the ring). OFF (pinned too): along the last tick's pull remainder, which for this approach
## (the ring 200 px across, 120 px up, thrown from the ground) is straight UP (vx 0, vy -821: tools/r62b/sling_probe.gd, 20 of 300 slings).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	R61Scope.register_f2()
	R62Scope.register_f2()


func after_test() -> void:
	for a: StringName in [&"grapple", &"jump"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Hook the ring at (dx, dy above the chest) from the ground, ride in, Jump on the hold's first tick; returns the velocity after it.
func _sling(row_on: bool, dx: float, dy: float) -> Vector2:
	F2Tunables.set_value(R62Scope.ROW_SLING, row_on)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	var at: Vector2 = Vector2(dx, FLOOR_Y - 30.0 - dy)
	var ring: GrappleRing = GrappleRing.new()
	ring.global_position = at
	_hero.get_parent().add_child(ring)
	await _wait(4)
	_hero.grapple.aim_point = at
	Input.action_press(&"grapple")
	await _wait(2)
	Input.action_release(&"grapple")
	var held: bool = false
	for i: int in 120:
		await _wait(1)
		if _hero.grapple.phase == Grapple.PHASE_HOLD:
			held = true
			break
	assert_bool(held).override_failure_message("never held the ring").is_true()
	var s0: int = _hero.grapple.slings_launched
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_int(_hero.grapple.slings_launched).override_failure_message("the jump in the grace did not sling").is_equal(s0 + 1)
	return _hero.velocity


func test_on_the_sling_goes_along_the_rope() -> void:
	var v: Vector2 = await _sling(true, 200.0, 90.0)
	assert_float(v.x).override_failure_message("ON: the sling must carry him across the way the rope pulled: %s" % str(v)).is_greater(0.35 * v.length())


func test_off_it_is_today_s_sling() -> void:
	var v: Vector2 = await _sling(false, 200.0, 90.0)
	assert_float(absf(v.x)).override_failure_message("OFF: today's sling along the last remainder (straight up here): %s" % str(v)).is_less(0.35 * v.length())
