extends GdUnitTestSuite
## Run 57 lane W: the vent_fan's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2: a deterministic repro of the input rhythm,
## through tools/r57w/probe_kit.gd: the boss at x 700 (clear of the piles) facing left, ONE move begun at once, the scripted inputs on their ticks).
##   (P3) standing 200 px in front: the spot on his x (fixed on tick 20) lands on 58: hit once;
##   a dash right on tick 40 carries him 112 px, into the gap between the +76 and +152 spots: not hit.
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
	R57ProbeKit.start(_room, &"vent_fan", bx, dx, phase)
	if hero_y != 296.0:
		_room.hero.global_position.y = hero_y
	return await R57ProbeKit.run(get_tree(), _room, ticks, script)


func test_standing_on_the_spot_is_hit() -> void:
	var r: Dictionary = await _go(700.0, 200.0, 3, 95, {})
	assert_int(int(r["hits"])).is_equal(1)


func test_a_dash_into_a_gap_is_safe() -> void:
	var r: Dictionary = await _go(700.0, 200.0, 3, 95, {40: [["move_right", 12], ["dash", 3]]})
	assert_int(int(r["hits"])).is_equal(0)

