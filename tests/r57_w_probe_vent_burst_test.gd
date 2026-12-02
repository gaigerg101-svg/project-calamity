extends GdUnitTestSuite
## Run 57 lane W: the vent_burst's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2: a deterministic repro of the input rhythm,
## through tools/r57w/probe_kit.gd: the boss at x 900 facing left, ONE move begun at once, the scripted inputs on their ticks).
##   (P2) standing on the floor 100 px in front: the column is over the roof and the jets rise away: not hit;
##   in the air over the roof (the hero held at y 150): the column: hit once.
## Pins: R57 WASTELAND BOSS ON (after F2Tunables.clear_for_test()). Seen red: not yet (written against the built move; ITER_W says so).

var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)  # the moonshot pinned OFF here (r57_w_moonshot_test holds the ON side): a default flip never changes this suite
	HeroHud.enabled = false
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump"]:
		Kit.unlock(k)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R57ProbeKit.release_all()
	BossDeath.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	Kit.force_active = -1
	Kit.reset_story()
	F2Tunables.end_test()


func _go(bx: float, dx: float, phase: int, ticks: int, script: Dictionary, hero_y: float = 296.0) -> Dictionary:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"vent_burst", bx, dx, phase)
	if hero_y != 296.0:
		_room.hero.global_position.y = hero_y
	return await R57ProbeKit.run(get_tree(), _room, ticks, script)


func test_low_beside_it_is_safe() -> void:
	var r: Dictionary = await _go(900.0, 100.0, 2, 90, {})
	assert_int(int(r["hits"])).is_equal(0)


func test_above_the_roof_is_hit() -> void:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"vent_burst", 900.0, 0.0, 2)
	var hurt: Array[int] = [0]
	var cb: Callable = func(_p: Vector2, _d: int) -> void: hurt[0] += 1
	Events.hero_hurt.connect(cb)
	for t: int in 80:
		_room.hero.global_position = Vector2(905.0, 150.0)  # held in the air over the vents (the anti-air column)
		_room.hero.velocity = Vector2.ZERO
		await get_tree().physics_frame
		_room.boss.gap_f = 9999
	Events.hero_hurt.disconnect(cb)
	assert_int(hurt[0]).is_greater_equal(1)

