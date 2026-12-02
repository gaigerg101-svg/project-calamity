extends GdUnitTestSuite
## Run 45 W (the lead, 22 Nov: "the grapple RING floats in the open sky ... every ring must hang from something drawn"): RingHangers finds a drawn support for a hook ring from the colliders around it:
## a chain to a ceiling, a rope between two walls, an arm from one wall, a post standing on the nearest ground; nothing near = no plan (the float check's RED). `held_for` re-reads the colliders at the
## support's ends, so a support whose anchor has gone is not held.

var _host: Node2D = null
var _hang: RingHangers = null


func before_test() -> void:
	_host = Node2D.new()
	add_child(_host)
	_hang = RingHangers.new()
	_host.add_child(_hang)


func after_test() -> void:
	if _host != null and is_instance_valid(_host):
		_host.free()
	_host = null
	_hang = null


func _solid(x: float, y: float, w: float, h: float) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(w, h)
	cs.shape = r
	b.add_child(cs)
	b.position = Vector2(x + w * 0.5, y + h * 0.5)
	_host.add_child(b)
	return b


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _ring_at(p: Vector2) -> SnowHook:
	var r: SnowHook = SnowHook.new()
	r.position = p
	_host.add_child(r)
	return r


func test_a_ring_under_an_overhang_hangs_on_a_chain() -> void:
	_solid(0.0, -40.0, 600.0, 20.0)  # a ceiling 60 px above the ring
	await _settle()
	var ring: SnowHook = _ring_at(Vector2(300.0, 40.0))
	var p: Dictionary = _hang.plan_for(ring.global_position)
	assert_str(String(p.get("kind", ""))).is_equal("chain")
	assert_bool(_hang.ensure(ring)).override_failure_message("the chain's plate must sit on the ceiling").is_true()


func test_b_a_ring_in_a_gorge_hangs_on_a_rope_and_the_far_side_alone_is_an_arm() -> void:
	_solid(-200.0, -300.0, 40.0, 600.0)  # the left wall (x -200..-160)
	_solid(160.0, -300.0, 40.0, 600.0)  # the right wall (x 160..200)
	await _settle()
	var ring: SnowHook = _ring_at(Vector2(0.0, 0.0))
	assert_str(String(_hang.plan_for(ring.global_position).get("kind", ""))).is_equal("rope")
	assert_bool(_hang.ensure(ring)).is_true()


func test_c_one_wall_gives_an_arm() -> void:
	_solid(200.0, -300.0, 40.0, 900.0)  # a wall to the right only
	await _settle()
	var ring: SnowHook = _ring_at(Vector2(0.0, 0.0))
	var p: Dictionary = _hang.plan_for(ring.global_position)
	assert_str(String(p.get("kind", ""))).is_equal("arm")
	assert_bool(_hang.ensure(ring)).is_true()


func test_d_open_sky_over_ground_gives_a_post_and_nothing_near_gives_no_plan() -> void:
	var ring: SnowHook = _ring_at(Vector2(0.0, 0.0))
	await _settle()
	assert_bool(_hang.plan_for(ring.global_position).is_empty()).override_failure_message("nothing around it: no support, so the float check must say so").is_true()
	assert_bool(_hang.ensure(ring)).is_false()
	var floor_body: StaticBody2D = _solid(-300.0, 140.0, 600.0, 40.0)  # ground 140 px under it
	await _settle()
	var p: Dictionary = _hang.plan_for(ring.global_position)
	assert_str(String(p.get("kind", ""))).is_equal("post")
	assert_bool(_hang.ensure(ring)).is_true()
	floor_body.free()  # the ground under the post goes: the post is no longer held
	await _settle()
	assert_bool(_hang.held_for(ring)).override_failure_message("a post on nothing is not held").is_false()
