extends GdUnitTestSuite
## Run 59 lane H (N18; docs/goal59/BOSS_DESIGN.md section 2; the critic's findings 6 and 13): the last fight's arena at Cairnspire.
## It is NOT the Wasteland (a thin base: no wasteland_room group, no ash, no Wasteland light; R55Scope.where() = 0); the west seal rises when the
## entrance starts; it is SEALED both ends against run + double jump + dash + grapple at the seal's top until the fight ends; the lid is at the
## view's top (y >= 0); the fight's end opens the east seal, the side door shows by paths.json, the door takes him to the Hall, the far edge is
## the route's end. The arena does not read the row (JUMP TO shows it whatever the row says); R59 FINAL BOSS pinned ON here, OFF in r59_h_route_test.
## Seen red: built on WastelandRoom (the first shell), test_not_the_wasteland finds the AshDrift and the wasteland_room group.

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
var _room: R59Arena = null
var _went: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	HeroHud.enabled = false
	GameState.reset()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Paths.reset_for_test()
	_went.clear()
	R59Route.scene_handler = func(p: String) -> void: _went.append(p)
	WastelandRoom.entry = Vector2.INF
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_release()
	BossDeath.release_all()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Paths.reset_for_test()
	Kit.force_active = -1
	Kit.reset_story()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


func _release() -> void:
	for a: StringName in [&"jump", &"dash", &"move_left", &"move_right", &"grapple", &"interact"]:
		Input.action_release(a)


func _make(at: Vector2, skip: bool) -> void:
	R59Arena.skip_entrance = skip
	R59Arena.hero_spawn = at
	R59Arena.no_auto_reload = true
	_room = (load(SCENE) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _all_nodes(n: Node, out: Array[Node]) -> void:
	out.append(n)
	for c: Node in n.get_children():
		_all_nodes(c, out)


func test_not_the_wasteland() -> void:
	_make(Vector2(96.0, 296.0), false)
	await _ticks(2)
	assert_int(get_tree().get_nodes_in_group(&"wasteland_room").size()).is_equal(0)
	assert_int(R55Scope.where()).is_equal(0)
	var all: Array[Node] = []
	_all_nodes(_room, all)
	for n: Node in all:
		assert_bool(n is AshDrift).override_failure_message("an AshDrift in the Academy hall: %s" % n.get_path()).is_false()
		assert_bool(n is PlaceLights).override_failure_message("a place light (the Wasteland's) in the hall: %s" % n.get_path()).is_false()
	assert_float(_room.lid.get_child(0).position.y - 8.0).is_greater_equal(0.0)  # the lid's top at the view's top: nothing hangs above the view
	var dress: Node = _room.get_node_or_null(^"GreyDressing")  # BUGS_H H3: every gallery is drawn (a plank + two posts), never an invisible collider
	assert_object(dress).is_not_null()
	assert_int(dress.get_child_count()).is_equal(3 * 4 + 1)


func test_the_entrance_raises_the_west_seal_and_starts_the_fight() -> void:
	_make(Vector2(96.0, 296.0), false)
	await _ticks(2)
	assert_bool(_room.west_up).is_false()
	assert_int(_room.west_seal.collision_layer).is_equal(0)
	_room.hero.global_position = Vector2(320.0, 296.0)
	await _ticks(R59Arena.SEAL_RISE_F + 4)
	assert_bool(_room.west_up).is_true()
	assert_float(_room.west_seal.position.y).is_equal(0.0)
	assert_bool(_room.boss.started).is_false()
	await _ticks(R59Arena.ENTRANCE_F)
	assert_bool(_room.boss.started).is_true()
	assert_bool(_room.hero.input.is_locked(&"r59_entrance")).is_false()


## From `at` he runs at the seal, jumps, double-jumps, dashes and fires the grapple at the seal's top, three times over.
func _try(at: Vector2, dir: float) -> float:
	var h: Hero = _room.hero
	h.global_position = at
	h.velocity = Vector2.ZERO
	var run: StringName = &"move_right" if dir > 0.0 else &"move_left"
	var seal_x: float = 2112.0 if dir > 0.0 else 272.0
	var far: float = h.global_position.x
	for round_i: int in 3:
		for f: int in 90:
			Input.action_press(run)
			if f == 2 or f == 22:
				Input.action_press(&"jump")
			if f == 14 or f == 34:
				Input.action_release(&"jump")
			if f == 40:
				Input.action_press(&"dash")
			if f == 44:
				Input.action_release(&"dash")
			if f == 50:
				h.input.mouse_override = Vector2(seal_x, 4.0)
				Input.action_press(&"grapple")
			if f == 56:
				Input.action_release(&"grapple")
			await get_tree().physics_frame
			far = maxf(far, h.global_position.x) if dir > 0.0 else minf(far, h.global_position.x)
		_release()
		for f2: int in 30:
			await get_tree().physics_frame
	_release()
	return far


func test_the_east_end_holds() -> void:
	_make(Vector2(1800.0, 296.0), true)
	await _ticks(2)
	var far: float = await _try(Vector2(1880.0, 200.0), 1.0)  # gallery C
	assert_float(far).is_less(2112.0)
	assert_float(_room.hero.global_position.y).is_greater(0.0)


func test_the_west_end_holds() -> void:
	_make(Vector2(600.0, 296.0), true)
	await _ticks(2)
	var far: float = await _try(Vector2(460.0, 200.0), -1.0)  # gallery A
	assert_float(far).is_greater(272.0)


func test_the_end_opens_the_east_seal_the_side_door_and_the_far_edge() -> void:
	_make(Vector2(1800.0, 296.0), true)
	await _ticks(2)
	assert_bool(_room.door.visible).is_false()
	_room.boss.fight_ended.emit(&"spared")
	await _ticks(R59Arena.SEAL_SINK_F + 3)
	assert_bool(_room.east_open).is_true()
	assert_int(_room.east_seal.collision_layer).is_equal(0)
	assert_str(String(R59Route.result)).is_equal("spared")
	assert_bool(_room.door_shown).is_true()
	assert_bool(_room.door.visible).is_true()
	_room.hero.global_position = Vector2(_room.door_rect.get_center().x, 296.0)
	await _ticks(2)
	Input.action_press(&"interact")
	await _ticks(3)
	Input.action_release(&"interact")
	await _ticks(2)
	assert_array(_went).contains(["hall"])
	_went.clear()
	_room.hero.global_position = Vector2(2550.0, 296.0)
	await _ticks(3)
	assert_array(_went).contains(["res://rooms/showcase/title.tscn"])
