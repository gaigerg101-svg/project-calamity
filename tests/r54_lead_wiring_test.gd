extends GdUnitTestSuite
## Run 54 lead (step 0 item 7): the eight R54 rows exist at their defaults and start with register_r48(); R54Scope keeps each row in its place
## (REDTEAM 1: the finale takes only R54 BOSS FIXES; the BEGIN route's non-defect parts wait for R54 BEGIN PARTS); the room hook calls lane Q's
## fixes only while R54Scope.fixes().

const ROWS: Array[StringName] = [&"r54_fixes", &"r54_move_fixes", &"r54_move_assists", &"r54_gameplay", &"r54_boss_fixes", &"r54_boss_polish", &"r54_ui", &"r54_begin", &"r54_enemies"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, false)
	R54Scope.force = -1
	R54Overlay.log.clear()


func after_test() -> void:
	R54Scope.force = -1
	R54Overlay.log.clear()
	F2Tunables.end_test()


func _any() -> bool:
	return R54Scope.fixes() or R54Scope.fixes_look() or R54Scope.move_fixes() or R54Scope.move_fixes_proven() or R54Scope.move_assists() or R54Scope.gameplay() 		or R54Scope.boss_fixes() or R54Scope.boss_polish() or R54Scope.ui() or R54Scope.ui_menu() or R54Scope.enemies()


func test_rows_registered_at_their_defaults() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()
	var defaults: Dictionary = {&"r54_fixes": F2Tunables.R54_FIXES_DEFAULT, &"r54_move_fixes": F2Tunables.R54_MOVE_FIXES_DEFAULT, &"r54_move_assists": F2Tunables.R54_MOVE_ASSISTS_DEFAULT,
		&"r54_gameplay": F2Tunables.R54_GAMEPLAY_DEFAULT, &"r54_boss_fixes": F2Tunables.R54_BOSS_FIXES_DEFAULT, &"r54_boss_polish": F2Tunables.R54_BOSS_POLISH_DEFAULT,
		&"r54_ui": F2Tunables.R54_UI_DEFAULT, &"r54_begin": F2Tunables.R54_BEGIN_DEFAULT, &"r54_enemies": F2Tunables.R54_ENEMIES_DEFAULT}
	for id: StringName in ROWS:
		assert_bool(F2Tunables.r54_row(id)).override_failure_message(String(id)).is_equal(bool(defaults[id]))
	assert_bool(F2Tunables.R54_MOVE_ASSISTS_DEFAULT).is_false()  # GG's feel: the assists ship OFF
	assert_bool(F2Tunables.R54_BEGIN_DEFAULT).is_true()  # R58: ON by default since Run 58 (was: the showcase rule)


func test_every_row_off_means_nothing_acts_anywhere() -> void:
	for w: int in [0, 1, 2, 3, 4]:
		R54Scope.force = w
		assert_bool(_any()).override_failure_message("place %d" % w).is_false()


func test_the_finale_takes_only_boss_fixes() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)
	R54Scope.force = 4
	assert_bool(R54Scope.boss_fixes()).is_true()
	assert_bool(R54Scope.fixes() or R54Scope.fixes_look() or R54Scope.move_fixes() or R54Scope.move_fixes_proven() or R54Scope.move_assists() or R54Scope.gameplay()
		or R54Scope.boss_polish() or R54Scope.ui() or R54Scope.enemies()).is_false()
	assert_bool(R54Scope.ui_menu()).is_true()  # a menu is not part of a room


func test_the_begin_route_takes_defect_fixes_only() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)
	F2Tunables.set_value(&"r54_begin", false)
	R54Scope.force = 3
	assert_bool(R54Scope.fixes() and R54Scope.boss_fixes() and R54Scope.move_fixes_proven() and R54Scope.ui()).is_true()
	assert_bool(R54Scope.fixes_look() or R54Scope.move_fixes() or R54Scope.gameplay() or R54Scope.boss_polish() or R54Scope.enemies()).is_false()
	F2Tunables.set_value(&"r54_begin", true)
	assert_bool(R54Scope.fixes_look() and R54Scope.move_fixes() and R54Scope.gameplay() and R54Scope.boss_polish()).is_true()
	F2Tunables.set_value(&"r54_begin", false)
	for w: int in [0, 1, 2]:  # off the BEGIN route the rows act without R54 BEGIN PARTS
		R54Scope.force = w
		assert_bool(R54Scope.fixes_look() and R54Scope.move_fixes() and R54Scope.gameplay() and R54Scope.boss_polish()).override_failure_message("place %d" % w).is_true()
		assert_bool(R54Scope.enemies()).override_failure_message("enemies, place %d" % w).is_true()


func test_scope_reads_the_tree() -> void:
	R54Scope.force = -1
	assert_int(R54Scope.where()).is_equal(0)
	var n: Node2D = Node2D.new()
	n.add_to_group(&"snow_room")
	get_tree().root.add_child(n)
	assert_int(R54Scope.where()).is_equal(1)
	n.remove_from_group(&"snow_room")
	n.add_to_group(&"wasteland_room")
	assert_int(R54Scope.where()).is_equal(2)
	n.free()
	assert_int(R54Scope.where()).is_equal(0)


func test_place_of_a_scene_by_its_paths() -> void:
	assert_int(R54Scope.place_of("res://rooms/snow/boss49/arena49.gd", "res://rooms/snow/boss49/arena49.tscn")).is_equal(1)  # Rimefang's den is the Snow, not the BEGIN route (lane B, 15:16)
	assert_int(R54Scope.place_of("res://rooms/snow/boss46/arena46.gd", "")).is_equal(1)
	assert_int(R54Scope.place_of("", "res://rooms/boss/wasteland_eye.tscn")).is_equal(2)
	assert_int(R54Scope.place_of("res://rooms/forest/forest.gd", "res://rooms/forest/forest.tscn")).is_equal(3)
	assert_int(R54Scope.place_of("res://rooms/boss/forest_boss.gd", "res://rooms/boss/forest_boss.tscn")).is_equal(3)
	assert_int(R54Scope.place_of("res://rooms/story/home28.gd", "")).is_equal(3)
	assert_int(R54Scope.place_of("res://rooms/finale/finale.gd", "res://rooms/finale/finale.tscn")).is_equal(4)
	assert_int(R54Scope.place_of("res://rooms/finale/opening.gd", "")).is_equal(4)
	assert_int(R54Scope.place_of("res://rooms/boss/desire_arena.gd", "")).is_equal(4)
	assert_int(R54Scope.place_of("res://rooms/trials/trials.gd", "")).is_equal(0)
	assert_int(R54Scope.place_of("res://rooms/boss/worm_arena.gd", "")).is_equal(0)
	assert_int(R54Scope.place_of("res://tools/r54m/move_probe.gd", "")).is_equal(0)


func test_room_hook_calls_lane_q_only_while_fixes_acts() -> void:
	var room: Node2D = Node2D.new()
	R54Scope.force = 1
	R54Overlay.apply(room, "snow", "trail")
	assert_array(R54Overlay.log).is_empty()  # the row OFF: nothing read, nothing called
	F2Tunables.set_value(&"r54_fixes", true)
	R54Overlay.apply(room, "snow", "trail")
	assert_array(R54Overlay.log).is_equal(["world:snow/trail"])
	R54Overlay.log.clear()
	R54Scope.force = 4
	R54Overlay.apply(room, "hall", "chamber")
	assert_array(R54Overlay.log).is_empty()
	room.free()
