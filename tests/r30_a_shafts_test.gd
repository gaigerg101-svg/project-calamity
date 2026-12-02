extends GdUnitTestSuite
## Run 30 A: the window light (game/fx/window_shafts.gd): two patches per lit window (the wall round it, the cobbles in front), the lower past the floor line;
## F2 WORLD > R30 WINDOW LIGHT OFF hides them (OFF = Run 29: none). The town carries one per lit window.

var _root: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	WindowShafts.register_f2()


func after_test() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	F2Tunables.clear_for_test()


func test_one_beam_per_window_reaching_the_cobbles() -> void:
	var ws: WindowShafts = WindowShafts.new()
	ws.windows = PackedVector3Array([Vector3(75.5, 261, 16), Vector3(488.5, 261, 16)])
	_root = ws
	add_child(ws)
	assert_int(ws.beams.size()).is_equal(4)  # a wall patch + a cobble patch per window
	var lowest: float = -1.0e9
	for v: Vector2 in ws.beams[1].polygon:  # [0] the wall patch, [1] the ground strip
		lowest = maxf(lowest, v.y)
	assert_float(lowest).override_failure_message("the lower patch lies on the ground at the wall's foot").is_greater(296.0)
	ws._physics_process(1.0 / 60.0)
	assert_bool(ws.visible).is_true()
	F2Tunables.set_value(WindowShafts.ROW, false)
	ws._physics_process(1.0 / 60.0)
	assert_bool(ws.visible).is_false()


func test_the_town_lights_its_lit_windows() -> void:
	_root = (load("res://rooms/story/spaces/town.tscn") as PackedScene).instantiate()
	add_child(_root)
	var ws: WindowShafts = _root.get_node_or_null(^"WindowShafts") as WindowShafts
	assert_object(ws).is_not_null()
	assert_int(ws.beams.size()).is_equal(2)  # a wall patch + a cobble patch per lit ground window (Run 31 A: the de-copied house's window is dark now: one window)
	assert_object(_root.get_node_or_null(^"GroundFog")).is_not_null()
