extends GdUnitTestSuite
## Run 57 lane W: the STOMP's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2: a deterministic repro of the input rhythm).
## The boss at x 700 facing left (clear of the piles); its near front foot lands at x 663 on move tick 46; the waves start OUTSIDE the feet span (648..769) and run 160 px out at 4 px/tick.
##   standing 120 px in front (x 580): hit once by the wave (~tick 62);
##   the same spot, a jump pressed on tick 54 (8 ticks before the wave reaches him): not hit (the wave is 14 px tall);
##   standing between the feet (x 700, under the belly): not hit (the lead's 00:50 finding: the wave's first rect trailed 16 px inside the span).
## Pins: R57 WASTELAND BOSS ON. Seen red: not against the product (written after the 00:52 wave-rect fix; ITER_W says so).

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


func _go(dx: float, script: Dictionary) -> Dictionary:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"stomp", 700.0, dx, 1)
	return await R57ProbeKit.run(get_tree(), _room, 110, script)


func test_standing_in_the_wave_is_hit() -> void:
	var r: Dictionary = await _go(120.0, {})
	assert_int(int(r["hits"])).is_equal(1)
	assert_int(int(r["marked"])).is_equal(int(r["rows"]))


func test_a_jump_clears_the_wave() -> void:
	var r: Dictionary = await _go(120.0, {54: [["jump", 14]]})
	assert_int(int(r["hits"])).is_equal(0)


func test_between_the_feet_is_safe() -> void:
	var r: Dictionary = await _go(0.0, {})
	assert_int(int(r["hits"])).is_equal(0)
