extends GdUnitTestSuite
## Run 52 W (docs/goal52/ROOM_AUDIT.md J-04): Godot draws a new scene once BEFORE its first `_process`, and ForestRoom sets its far layers' parallax and grade in `_process` (SnowRoom's far layers are placed in `_ready`: checked, not a fault):
## the first rendered tick of the Deep Forest was a bright, hazy, ungraded picture (the strips of a cut, frame 60), then the room. With F2 WORLD > R52 FOREST ROOMS ON the room runs
## that update at the end of `_ready`, so its FIRST frame is the room. OFF: Run 51's order.

var _forest: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, false)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, false)
	ForestRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	ForestRoom.data_override = {}
	ForestRoom.killed.clear()
	Kit.force_active = 1
	Kit.reset_story()


func after_test() -> void:
	if _forest != null and is_instance_valid(_forest):
		_forest.free()
	_forest = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _graded_layers(room: ForestRoom) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for i: int in room.far_layers.size():
		if room.far_factors[i] < 1.0:
			out.append(room.far_layers[i])
	return out


func _deep() -> ForestRoom:
	F2Tunables.set_value(DeepForest.ROW, true)
	var r: ForestRoom = (load("res://rooms/forest/deep.tscn") as PackedScene).instantiate() as ForestRoom
	add_child(r)  # _ready runs here; no frame has passed
	return r


func test_off_the_deeps_first_frame_is_ungraded() -> void:
	_forest = _deep()
	var layers: Array[Node2D] = _graded_layers(_forest)
	assert_bool(layers.is_empty()).override_failure_message("the Deep builds no graded far layer").is_false()
	for l: Node2D in layers:
		assert_that(l.modulate).override_failure_message("Run 51's first frame is expected to be ungraded (white)").is_equal(Color.WHITE)


func test_on_the_deeps_first_frame_is_the_room() -> void:
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, true)
	_forest = _deep()
	var want: Color = Color(0.58, 0.66, 0.76)  # rooms/forest/deep.json "grade" at the start
	for l: Node2D in _graded_layers(_forest):
		assert_bool(l.modulate.is_equal_approx(want)).override_failure_message("the Deep's first frame is ungraded: %s, want %s" % [l.modulate, want]).is_true()
	assert_bool(_forest.grade_now.is_equal_approx(want)).is_true()
