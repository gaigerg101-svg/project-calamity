extends GdUnitTestSuite
## Run 17 lane C, Step 0 (the brief's bugs in lane C's files):
##   - the ruined 16x64 pillar on the Cloister deck is gone: a ray along the deck at the hero's chest height is clear from the Lip to the Edge;
##   - no gate boxes him in: on a checkpoint-2 retry (he stands on the Lip) he walks right, down both rubble steps, onto the deck and past
##     x 1600 with no jump; the gate in the breach is shut only once he is outside;
##   - the rain draws in front of the background plates and layers: its node is in the room's own canvas at a z over every back plate.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(3)


func _ray_blocked(a: Vector2, b: Vector2) -> bool:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(a, b, Actor.L_WORLD)
	return not _room.get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func test_no_pillar_on_the_deck() -> void:
	await _load(2)
	assert_bool(_room.sections.is_empty()).is_false()
	for s: LedgeSection in _room.sections:
		var shapes: int = 0
		for c: Node in s.get_children():
			if c is CollisionShape2D:
				shapes += 1
			elif c is CollisionObject2D:
				assert_int((c as CollisionObject2D).collision_layer & Actor.L_WORLD).is_equal(0)  # a plinth is one-way, never a wall
		assert_int(shapes).is_equal(1)  # one collision shape: the slab (or the rope bridge), nothing solid standing on it
	var y: float = float(FinaleRoom.LEDGE_Y) - 20.0
	assert_bool(_ray_blocked(Vector2(float(FinaleRoom.LEDGE_X0) + 4.0, y), Vector2(float(FinaleRoom.LEDGE_END) - 4.0, y))).is_false()


func test_a_retry_on_the_lip_walks_onto_the_deck() -> void:
	await _load(2)
	assert_float(_room.hero.global_position.x).is_less(float(FinaleRoom.LEDGE_X0))  # he starts on the Lip
	# Run 20 B (gate triage): this pins the WALKWAY (no gate, the rubble steps), not Desire. Since Run 19 its drawn body is a wall he
	# cannot walk through (the crawl waits at 1459 and its blow stops him at 1394), so it is parked at the far end with its brain off.
	F2Tunables.set_value(&"desire_ai", false)
	_room.desire._fx = float(FinaleRoom.LEDGE_END) - 60.0
	_room.desire._snap()
	await _wait(2)
	Input.action_press(&"move_right")
	var start: float = _room.hero.global_position.x
	for i: int in 240:
		await get_tree().physics_frame
		if _room.hero.global_position.x > 1600.0:
			break
	Input.action_release(&"move_right")
	assert_float(_room.hero.global_position.x).is_greater(1600.0)
	assert_float(_room.hero.global_position.x - start).is_greater(400.0)
	F2Tunables.set_value(&"desire_ai", true)
	# the gate in the breach is shut now that he is outside: he cannot walk back into the Hall during the fight
	assert_int(_room.back_gate.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_float(_room.back_gate.get_child(0).position.x).is_less_equal(FinaleRoom.BREACH.end.x)


func test_the_rain_draws_over_the_plates() -> void:
	await _load(2)
	var host: FallSky.WeatherHost = _room.rain_host
	assert_object(host).is_not_null()
	assert_object(_room.sky.weather.get_parent()).is_same(host)
	assert_object(host.get_parent()).is_same(_room)  # the room's own canvas, not the sky's canvas layer (-90) behind the world
	for id: StringName in [&"far", &"mid_far", &"mid_near"]:
		assert_int(host.z_index).is_greater(int(ArenaStack.Z[id]))
	assert_int(host.z_index).is_less(int(_room.desire.z_index))
	assert_int(host.z_index).is_greater(-6)  # over the Cloister's deck and the fall's cliff strip (-7)
	assert_bool(host.visible).is_true()  # outside, the sky and its rain show
	# it sits on the camera's view: drawn in screen px from the view's top-left
	assert_that(host.position).is_equal(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0))


func test_footholds_draw_under_desire_and_him() -> void:
	await _load(2)
	assert_int(_room.field.z_index).is_less(int(_room.desire.z_index))  # the lead: a foothold drew across Desire's true form
	assert_int(_room.field.z_index).is_less(int(_room.hero.z_index))
	assert_int(_room.field.z_index).is_greater(_room.rain_host.z_index)
	assert_bool(_room.field.z_as_relative).is_true()
