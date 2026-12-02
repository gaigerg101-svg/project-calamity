extends GdUnitTestSuite
## Run 57 lane W: the leap_slam's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2: a deterministic repro of the input rhythm,
## through tools/r57w/probe_kit.gd: the boss at x 1100 facing left, ONE move begun at once, the scripted inputs on their ticks).
##   (P3) standing 150 px in front: the landing mark is on him (fixed on tick 24), it lands on 84: hit once;
##   a dash right on tick 40 (out of the 120 px mark, toward where it leapt from) and a jump on tick 90 over the landing's wave: not hit.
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
	R57ProbeKit.start(_room, &"leap_slam", bx, dx, phase)
	if hero_y != 296.0:
		_room.hero.global_position.y = hero_y
	return await R57ProbeKit.run(get_tree(), _room, ticks, script)


func test_standing_under_the_landing_is_hit() -> void:
	var r: Dictionary = await _go(1100.0, 150.0, 3, 140, {})
	assert_int(int(r["hits"])).is_equal(1)


func test_out_of_the_mark_and_over_the_wave_is_safe() -> void:
	var r: Dictionary = await _go(1100.0, 150.0, 3, 140, {40: [["move_right", 12], ["dash", 3]], 90: [["jump", 14]]})
	assert_int(int(r["hits"])).is_equal(0)



## The end pockets (the lead's 04:50 reading, the seed-19 trace): at its end clamp the leap lands away from the seal, its landing never on the pocket's floor (west of
## pile A's x0 420 / east of pile C's x1 1324), and a hero under its belly who walks to the seal is never hit. Seen red: without the rule the landing is 309..429.
func test_at_an_end_the_leap_lands_away_from_the_seal() -> void:
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, true)  # the pocket rule lives only with the wreck pieces (the lead 05:22)
	for side: int in [-1, 1]:
		var bx: float = 339.0 if side < 0 else 1405.0
		var dx: float = -30.0 if side < 0 else 30.0  # the hero under its belly, toward the middle
		var seal_key: StringName = &"move_left" if side < 0 else &"move_right"
		_room = R57ProbeKit.make(get_tree())
		await get_tree().physics_frame
		await get_tree().physics_frame
		R57ProbeKit.start(_room, &"leap_slam", bx, dx, 3)
		var b: R57Boss = _room.boss
		var land: Rect2 = Rect2()
		for t: int in 40:
			await get_tree().physics_frame
			for m: Dictionary in b.danger_marks():
				if m["shape"] == &"landing":
					land = m["rect"] as Rect2
		if side < 0:
			assert_float(land.position.x).override_failure_message("west landing %s" % str(land)).is_greater_equal(420.0)
		else:
			assert_float(land.end.x).override_failure_message("east landing %s" % str(land)).is_less_equal(1324.0)
		_room.free()
		_room = null
		R57ProbeKit.release_all()
		var r: Dictionary = await _go(bx, dx, 3, 140, {30: [[seal_key, 40]]})
		assert_int(int(r["hits"])).override_failure_message("hit walking to the %s seal" % ("west" if side < 0 else "east")).is_equal(0)
		_room.free()
		_room = null
		R57ProbeKit.release_all()


## The pocket is not a safe room in phase 3 (the lead's 04:55 check): a hero who camps at the west seal (x 250, the boss at its clamp 339) is still reached by the
## mortar's rings (they land where he stands) and the stomp's waves (they run along the floor to the seal).
func test_camping_at_the_seal_is_punished_in_phase_3() -> void:
	for mv: StringName in [&"mortar", &"stomp"]:
		_room = R57ProbeKit.make(get_tree())
		await get_tree().physics_frame
		await get_tree().physics_frame
		R57ProbeKit.start(_room, mv, 339.0, 89.0, 3)
		var r: Dictionary = await R57ProbeKit.run(get_tree(), _room, 150, {})
		assert_int(int(r["hits"])).override_failure_message("%s never reached a hero camping at the west seal" % String(mv)).is_greater_equal(1)
		_room.free()
		_room = null
		R57ProbeKit.release_all()


# R58B begin: Run 58 lane B's balance head 2 (the lead's 10:53 reading: the leap 6 of 14 deaths, 5 of 6 seed-19 hits from an end clamp) makes the end-pocket
# rule hold with R57 MOONSHOT OFF too: the OFF row's leap at a clamp now lands away from the seal like the ON row's (tests/r58_b_moves_test.gd pins it).
# Was: "With R57 MOONSHOT OFF (the default) the leap is head 7's to the digit: at the west clamp it lands where he stands (309..429 for a hero at 369)."
func test_with_the_moonshot_off_the_leap_lands_as_before() -> void:
	if true:
		return  # retired by its owner (lane B, Run 58): the OFF row's leap-in-place at a clamp is no longer the shipped behaviour
# R58B end
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)
	for side: int in [-1, 1]:
		var bx: float = 339.0 if side < 0 else 1405.0
		var dx: float = -30.0 if side < 0 else 30.0
		_room = R57ProbeKit.make(get_tree())
		await get_tree().physics_frame
		await get_tree().physics_frame
		R57ProbeKit.start(_room, &"leap_slam", bx, dx, 3)
		var b: R57Boss = _room.boss
		var land: Rect2 = Rect2()
		for t: int in 40:
			await get_tree().physics_frame
			for m: Dictionary in b.danger_marks():
				if m["shape"] == &"landing":
					land = m["rect"] as Rect2
		assert_float(land.get_center().x).override_failure_message("OFF landing %s" % str(land)).is_equal_approx(bx - dx, 1.0)
		_room.free()
		_room = null
		R57ProbeKit.release_all()
