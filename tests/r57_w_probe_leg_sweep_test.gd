extends GdUnitTestSuite
## Run 57 lane W: the leg_sweep's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2: a deterministic repro of the input rhythm,
## through tools/r57w/probe_kit.gd: the boss at x 700 (clear of the piles) facing left, ONE move begun at once, the scripted inputs on their ticks).
##   (P2) standing 100 px in front (x 600): the kick's low wave (from the front foot, 7.5 px/tick from tick 42) reaches him ~tick 48: hit once;
##   a jump on tick 43: not hit (the wave is 20 px tall).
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
	R57ProbeKit.start(_room, &"leg_sweep", bx, dx, phase)
	if hero_y != 296.0:
		_room.hero.global_position.y = hero_y
	return await R57ProbeKit.run(get_tree(), _room, ticks, script)


# R58B begin: Run 58 lane B rebuilt the kick as the UNDER SWEEP (data "dir": "under", tell 46): a low wave (14 px) from the near rear foot (x 754) forward
# under the belly at 4 px/tick for 150 px (to x 604). Where the person bot stands under the belly (x 670) he is hit once standing (the wave reaches him
# about tick 66), not hit with a jump on tick 63 as it comes; 160 px in front (x 540), past the lane's end, nothing reaches him.
# Seen red: the first on the Run 57 forward kick (it never reached x 670).
func test_standing_in_the_kick_is_hit() -> void:
	var r: Dictionary = await _go(700.0, 30.0, 2, 100, {})
	assert_int(int(r["hits"])).is_equal(1)


func test_a_jump_clears_the_kick() -> void:
	var r: Dictionary = await _go(700.0, 30.0, 2, 100, {63: [["jump", 14]]})
	assert_int(int(r["hits"])).is_equal(0)


func test_the_floor_past_the_lane_is_safe() -> void:
	var r: Dictionary = await _go(700.0, 160.0, 2, 100, {})
	assert_int(int(r["hits"])).is_equal(0)
# R58B end

