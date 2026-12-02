extends GdUnitTestSuite
## Run 24 lane A, A3 fix 2 (lane C's bot hung 200 s in the Cistern): he holds the grapple on a RING that belongs to a body (the Warded
## Pilgrim's ward hook); the body dies and the ring is freed: he lets go at once (release "lost", out of the grapple state), never hanging
## on nothing until Jump or Down.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CHEST_Y: float = FLOOR_Y - 30.0

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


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


func test_a_ring_that_dies_under_him_lets_him_go() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	var at: Vector2 = Vector2(110.0, CHEST_Y - 70.0)
	_hero.grapple.aim_point = at
	var owner_body: Node2D = Node2D.new()  # what the Pilgrim is to its ward hook
	_hero.get_parent().add_child(owner_body)
	var ring: GrappleRing = GrappleRing.new()
	ring.global_position = at
	owner_body.add_child(ring)
	await _wait(2)
	Input.action_press(&"grapple")
	await _wait(2)
	Input.action_release(&"grapple")
	var held: bool = false
	for i: int in 90:
		await _wait(1)
		if _hero.grapple.phase == Grapple.PHASE_HOLD:
			held = true
			break
	assert_bool(held).override_failure_message("never reached the hold on the ring (phase %s, state %s)" % [String(_hero.grapple.phase), String(_hero.state)]).is_true()
	owner_body.queue_free()  # the Pilgrim dies: its ward hook goes with it
	var in_grapple: int = 0
	for i: int in 60:
		await _wait(1)
		in_grapple += int(_hero.state == &"grapple")
	print("R24A ring freed: ticks still in the grapple %d, phase %s, state %s" % [in_grapple, String(_hero.grapple.phase), String(_hero.state)])
	assert_int(in_grapple).is_less_equal(2)
	assert_str(String(_hero.state)).is_not_equal("grapple")
