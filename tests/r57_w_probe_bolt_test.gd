extends GdUnitTestSuite
## Run 57 lane W: the bolt's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2: a deterministic repro of the input rhythm,
## through tools/r57w/probe_kit.gd: the boss at x 1240 facing left, ONE move begun at once, the scripted inputs on their ticks).
##   standing 240 px in front (x 1000: no pile between): the gold bolt (aim locked on 24, fired on 40) hits him once;
##   PARRY pressed when the gold shot is within 30 px (read off the drawn marks): no hit, the bolt goes home (the turret loses 8), the beast kneels.
## Pins: R57 WASTELAND BOSS ON (after F2Tunables.clear_for_test()). Seen red 01:14 with the first geometry (the hero on or behind sandbag pile B: the pile took the blow); the move itself was not seen red.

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
	R57ProbeKit.start(_room, &"bolt", bx, dx, phase)
	if hero_y != 296.0:
		_room.hero.global_position.y = hero_y
	return await R57ProbeKit.run(get_tree(), _room, ticks, script)


func test_standing_is_hit_by_the_bolt() -> void:
	var r: Dictionary = await _go(1240.0, 240.0, 1, 150, {})
	assert_int(int(r["hits"])).is_equal(1)
	assert_int(int(r["marked"])).override_failure_message("the bolt's hit with no live mark (the lead 01:44: claim c)").is_equal(1)


func test_a_parry_sends_it_home() -> void:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"bolt", 1240.0, 240.0, 1)
	var b: R57Boss = _room.boss
	var t0: int = b.part_hp(&"turret")
	var hurt: Array[int] = [0]
	var cb: Callable = func(_p: Vector2, _d: int) -> void: hurt[0] += 1
	Events.hero_hurt.connect(cb)
	var pressed: bool = false
	var kneeled: bool = false
	for t: int in 160:
		var near: bool = false
		for m: Dictionary in b.danger_marks():
			if m["kind"] == &"gold" and m["shape"] == &"shot" and (m["rect"] as Rect2).get_center().distance_to(_room.hero.global_position + Vector2(0.0, -24.0)) < 30.0:
				near = true
		if near and not pressed:
			pressed = true
			_room.hero.input.mouse_override = b.global_position + Vector2(0.0, -120.0)
			Input.action_press(&"parry")
		elif pressed:
			Input.action_release(&"parry")
		await get_tree().physics_frame
		if b.state != &"move" and b.state != &"kneel":
			b.gap_f = 9999
		kneeled = kneeled or b.state == &"kneel"
	Input.action_release(&"parry")
	Events.hero_hurt.disconnect(cb)
	assert_bool(pressed).is_true()
	assert_int(hurt[0]).is_equal(0)
	assert_bool(kneeled).is_true()
	assert_int(b.part_hp(&"turret")).is_less(t0)



func test_from_under_the_belly_it_hops_back_and_fires() -> void:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"bolt", 1100.0, 0.0, 1)  # he stands under its belly (the lead 01:32: the bolt had 0 uses): it makes its own distance
	var b: R57Boss = _room.boss
	var fired: bool = false
	var backed: float = 0.0
	for t: int in 160:
		await get_tree().physics_frame
		backed = maxf(backed, b.global_position.x - 1100.0)
		fired = fired or (b._bolt != null and is_instance_valid(b._bolt) and b._bolt.active)
		if b.state != &"move" and t > 10:
			break
	assert_float(backed).is_greater_equal(120.0)
	assert_bool(fired).is_true()
