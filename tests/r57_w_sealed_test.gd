extends GdUnitTestSuite
## Run 57 lane W: the new boss's arena is SEALED until its fight ends (the lead's 23:40 finding: the Eye is skippable over its 120 px gate; docs/goal57/BOSS_DESIGN.md
## section 2). A scripted hero with the full kit (dash, double jump, grapple; no wings) tries the nearest pile + a double jump + a dash + a grapple at the seal's top, at
## BOTH ends, and stays inside the trench (x 232..1512); with the fight over the east seal sinks and the road is open.
## Pins: R57 WASTELAND BOSS ON (after F2Tunables.clear_for_test()).
## Seen red: with the lid and the seals cut to 120 px tall (the Eye's gate height) the east try crosses x 1512.

const SCENE: String = "res://rooms/boss/wasteland_r57.tscn"
var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)  # the moonshot pinned OFF here (r57_w_moonshot_test holds the ON side): a default flip never changes this suite
	HeroHud.enabled = false
	GameState.reset()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = 1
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
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	Kit.force_active = -1
	Kit.reset_story()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


func _release() -> void:
	for a: StringName in [&"jump", &"dash", &"move_left", &"move_right", &"grapple"]:
		Input.action_release(a)


func _make() -> void:
	R57Arena.skip_entrance = true
	R57Arena.hero_spawn = Vector2(600.0, 296.0)
	R57Arena.no_auto_reload = true
	_room = (load(SCENE) as PackedScene).instantiate() as R57Arena
	get_tree().root.add_child(_room)


## From `at` (on a pile's top or the floor near a seal) he runs at the seal, jumps, double-jumps, dashes and fires the grapple at the seal's top, three times over.
func _try(at: Vector2, dir: float) -> float:
	var h: Hero = _room.hero
	h.global_position = at
	h.velocity = Vector2.ZERO
	var run: StringName = &"move_right" if dir > 0.0 else &"move_left"
	var seal_x: float = 1512.0 if dir > 0.0 else 232.0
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
				h.input.mouse_override = Vector2(seal_x, -20.0)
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


func test_the_east_end_holds_against_pile_jump_dash_grapple() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var far: float = await _try(Vector2(1292.0, 230.0), 1.0)  # pile C's top
	assert_float(far).is_less(1512.0)
	assert_float(_room.hero.global_position.y).is_greater(-10.0)


func test_the_west_end_holds_against_pile_jump_dash_grapple() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var far: float = await _try(Vector2(452.0, 230.0), -1.0)  # pile A's top
	assert_float(far).is_greater(232.0)


func test_the_tower_top_cannot_reach_over_the_east_seal() -> void:
	_make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var far: float = await _try(Vector2(1160.0, 128.0), 1.0)  # the high plank
	assert_float(far).is_less(1512.0)


func test_after_the_fight_the_east_seal_opens() -> void:
	_make()
	await get_tree().physics_frame
	_room.boss.fight_ended.emit(&"killed")
	for i: int in R57Arena.SEAL_SINK_F + 2:
		await get_tree().physics_frame
	assert_bool(_room.east_open).is_true()
	assert_int(_room.east_seal.collision_layer).is_equal(0)
