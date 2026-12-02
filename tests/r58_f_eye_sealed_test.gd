extends GdUnitTestSuite
## Run 58 F (lane F item 4, BUGS L5, a pure fix: no row): the Warden's Eye's exit gate is SEALED until its fight ends, as the new boss's arena
## is (tests/r57_w_sealed_test.gd): its wall reaches from above the view's top to the floor. A scripted hero with the full kit (dash, double
## jump, grapple) runs at the gate from the trench floor, jumps, double-jumps, dashes and fires the grapple at the gate's top three times over,
## and stays west of it. Seen red: with the old wall (y 216-336, 120 px) he crossed it.
## Pins: R57 WASTELAND BOSS OFF (the Eye is that row's OFF side; after F2Tunables.clear_for_test()).

var _room: EyeArena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, false)
	HeroHud.enabled = false
	GameState.reset()
	EyeArena.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	for n: Node in get_tree().root.get_children():
		if n is EyeArena:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_release()
	for n: Node in get_tree().root.get_children():
		if n is EyeArena:
			n.free()
	EyeArena.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	Kit.force_active = -1
	Kit.reset_story()
	JumpTo.reset_for_test()
	Chain.leave()
	F2Tunables.end_test()


func _release() -> void:
	for a: StringName in [&"jump", &"dash", &"move_left", &"move_right", &"grapple"]:
		Input.action_release(a)


func test_the_gate_holds_against_jump_double_jump_dash_grapple_while_the_eye_lives() -> void:
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)  # the Eye's shots never end a try
	EyeArena._r54_from_death = true  # a retry's start: no held approach (his keys work from the first tick)
	_room = (load(EyeArena.SCENE) as PackedScene).instantiate() as EyeArena
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var g: Array = _room.arena.get("exit_gate", [1590, 216, 1620, 336]) as Array
	var gate_x: float = float(g[0])
	assert_int(_room.gate.collision_layer).is_equal(Actor.L_WORLD)
	var h: Hero = _room.hero
	var far: float = 0.0
	for round_i: int in 3:
		h.global_position = Vector2(gate_x - 120.0, 330.0)
		h.velocity = Vector2.ZERO
		for f: int in 90:
			Input.action_press(&"move_right")
			if f == 2 or f == 22:
				Input.action_press(&"jump")
			if f == 14 or f == 34:
				Input.action_release(&"jump")
			if f == 40:
				Input.action_press(&"dash")
			if f == 44:
				Input.action_release(&"dash")
			if f == 50:
				h.input.mouse_override = Vector2(gate_x, -20.0)
				Input.action_press(&"grapple")
			if f == 56:
				Input.action_release(&"grapple")
			await get_tree().physics_frame
			far = maxf(far, h.global_position.x)
		_release()
		for f2: int in 30:
			await get_tree().physics_frame
	assert_float(far).is_less(gate_x)
