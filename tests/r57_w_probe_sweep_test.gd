extends GdUnitTestSuite
## Run 57 lane W: the sweep's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2: a deterministic repro of the input rhythm,
## through tools/r57w/probe_kit.gd: the boss at x 1200 facing left, ONE move begun at once, the scripted inputs on their ticks).
##   standing 250 px in front on the open floor (x 950): the beam fires along the frozen line on tick 70: hit once;
##   under the belly: the turret cannot dip there (25 deg): not hit;
##   behind pile B (x 860..924) hugging its far side, the lamp ~230 px away (cover works from 70 px): not hit.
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
	R57ProbeKit.start(_room, &"sweep", bx, dx, phase)
	if hero_y != 296.0:
		_room.hero.global_position.y = hero_y
	return await R57ProbeKit.run(get_tree(), _room, ticks, script)


func test_standing_in_the_open_is_hit() -> void:
	var r: Dictionary = await _go(1200.0, 250.0, 1, 130, {})
	assert_int(int(r["hits"])).is_equal(1)


func test_under_the_belly_the_beam_cannot_dip() -> void:
	var r: Dictionary = await _go(1200.0, 0.0, 1, 130, {})
	assert_int(int(r["hits"])).is_equal(0)


func test_behind_a_pile_is_cover() -> void:
	var r: Dictionary = await _go(1200.0, 1200.0 - 848.0, 1, 130, {})
	assert_int(int(r["hits"])).is_equal(0)

