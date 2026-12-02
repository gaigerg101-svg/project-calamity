extends GdUnitTestSuite
## Run 56 lane P (REBUILD.md): the Mill Yard's play-layer kit (R56Kit, the Kit56 node lane T's R56Yard adds to training56). It lays only while
## R56Scope.millyard() acts (F2 WORLD > R56 TUTORIAL alone, in the yard); anywhere else it adds nothing. Each data line = one Sprite2D at whole
## pixels with its own z; the ground pictures' top edge sits at the space's floor_y - 8 (the path's top line = the collision's y 320).

var _host: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r56()
	R56Kit.log.clear()
	R56Kit.force_on = false
	R56Kit.data_path = R56Kit.DATA_PATH
	R55Scope.force = -1
	R56Scope.force_place = "-"


func after_test() -> void:
	if is_instance_valid(_host):
		_host.free()
	_host = null
	R56Kit.log.clear()
	R56Kit.force_on = false
	R56Kit.data_path = R56Kit.DATA_PATH
	R55Scope.force = -1
	R56Scope.force_place = "-"
	F2Tunables.end_test()


func _lay() -> R56Kit:
	_host = Node2D.new()
	var k: R56Kit = R56Kit.new()
	k.name = "Kit56"
	_host.add_child(k)
	get_tree().root.add_child(_host)
	return k


func test_off_the_row_lays_nothing() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "training"
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, false)
	var k: R56Kit = _lay()
	assert_int(k.get_child_count()).override_failure_message("R56 TUTORIAL OFF: no kit piece").is_equal(0)


func test_on_in_the_yard_lays_every_line_at_whole_pixels() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "training"
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, true)
	assert_bool(R56Scope.millyard()).is_true()
	var k: R56Kit = _lay()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R56Kit.DATA_PATH)) as Dictionary
	var lines: int = (d.get("pieces", []) as Array).size()
	assert_int(lines).is_greater(12)
	assert_int(k.pieces.size()).override_failure_message("every data line is a piece").is_equal(lines)
	var grounds: int = 0
	for sp: Sprite2D in k.pieces:
		assert_float(sp.position.x).is_equal(roundf(sp.position.x))
		assert_float(sp.position.y).is_equal(roundf(sp.position.y))
		assert_bool(sp.centered).is_false()
		if String(sp.name).begins_with("Kit_ground_"):
			grounds += 1
			assert_float(sp.position.y).override_failure_message("the ground's top edge at floor_y - 8").is_equal(312.0)
			assert_int(sp.z_index).is_equal(-10)
	assert_int(grounds).is_greater(10)


func test_the_road_or_the_snow_never_lays_the_kit() -> void:
	R55Scope.force = 1
	R56Scope.force_place = ""
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, true)
	F2Tunables.set_value(F2Tunables.R56_ASSETS, true)
	var k: R56Kit = _lay()
	assert_int(k.get_child_count()).override_failure_message("the kit is the yard's alone").is_equal(0)
