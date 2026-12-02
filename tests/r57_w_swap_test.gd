extends GdUnitTestSuite
## Run 57 lane W: the ONE swap line (`# R57W` in EyeArena.take(), docs/goal57/BOSS_DESIGN.md section 2). The Wasteland's far edge goes to the new boss's arena with
## BOSSES > R57 WASTELAND BOSS ON and to the Warden's Eye exactly as before with it OFF; after the fight the arena's far edge hands on (take() returns false once:
## `passed`), so the route goes on to the Cairnspire card either way.
## Pins: r57_boss ON and OFF per case, r42e_warden_eye ON (the Eye's own row: the route reaches a boss at all), all after F2Tunables.clear_for_test().
## Seen red: not yet (written after the swap line; ITER_W says so).

var _went: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R42Enemies.register_f2()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)  # the moonshot pinned OFF here (r57_w_moonshot_test holds the ON side)
	F2Tunables.set_value(EyeArena.ROUTE_ROW, true)
	EyeArena.reset_for_test()
	R57Arena.reset_for_test()
	_went.clear()
	ForestRoute.scene_handler = func(p: String) -> void: _went.append(p)


func after_test() -> void:
	ForestRoute.scene_handler = Callable()
	EyeArena.reset_for_test()
	R57Arena.reset_for_test()
	F2Tunables.end_test()


func test_row_on_goes_to_the_new_arena() -> void:
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	assert_bool(EyeArena.take(null)).is_true()
	assert_array(_went).is_equal([R57Scope.BOSS_SCENE])
	assert_bool(R57Arena.log.has("enter")).is_true()


func test_row_off_goes_to_the_eye_exactly() -> void:
	F2Tunables.set_value(R57Scope.ROW_BOSS, false)
	assert_bool(EyeArena.take(null)).is_true()
	assert_array(_went).is_equal([EyeArena.SCENE])
	assert_bool(R57Arena.log.is_empty()).is_true()


func test_the_far_edge_after_the_fight_hands_on() -> void:
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	assert_bool(EyeArena.take(null)).is_true()
	assert_bool(EyeArena.take(null)).is_false()  # the arena's own far edge: the route goes on (ShowcaseRoute.join_done)
	assert_int(_went.size()).is_equal(1)


## W16: a JUMP TO straight into the arena (take() never ran) then its far edge handed the route back to take(), which sent him into the arena AGAIN (the walk fought
## twice). The arena marks the route as passed when it opens: its far edge goes on to the card.
func test_after_a_jump_into_the_arena_its_far_edge_hands_on() -> void:
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	R57Arena.skip_entrance = true
	R57Arena.no_auto_reload = true
	R57Scope.force_arena = 1
	var room: R57Arena = (load(R57Scope.BOSS_SCENE) as PackedScene).instantiate() as R57Arena
	get_tree().root.add_child(room)
	await get_tree().physics_frame
	assert_bool(EyeArena.take(null)).is_false()
	assert_array(_went).is_empty()
	room.free()
	R57Scope.force_arena = -1

