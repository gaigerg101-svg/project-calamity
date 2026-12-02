extends GdUnitTestSuite
## Run 32 P (GG 18 Nov: "an invisible hitbox before or on the bridge"): the road held him at BreakX - 16 until Seren was past (an invisible
## wall on the deck). Now he walks onto the rotten span with Seren BEHIND him and the planks give (no stop, no wall).

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R57S begin
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, false)  # Run 57 S: this suite pins the bridge that breaks (r57_s_nofall_test holds the ON side: it holds)
	# R57S end
	F2Tunables.persist = false
	Story.scene_handler = func(_p: String) -> void: pass
	Story.headless_on = true
	Story.active = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Story.headless_on = false
	Story.active = false
	Story.scene_handler = Callable()
	F2Tunables.clear_for_test()


func test_he_walks_to_the_break_with_seren_behind() -> void:
	_room = (load("res://rooms/story/road.tscn") as PackedScene).instantiate()
	add_child(_room)
	for i: int in 6:
		await get_tree().physics_frame
	var bx: float = float(_room.get(&"_bx"))
	var hero: Node2D = _room.get(&"hero") as Node2D
	var seren: Node2D = _room.get(&"seren") as Node2D
	assert_object(hero).is_not_null()
	seren.global_position.x = bx - 260.0  # she is behind him
	var x: float = bx - 40.0
	var reached: float = -1.0
	for i: int in 40:
		if not bool(_room.get(&"broke")):
			x += 2.0
			hero.global_position.x = x
		await get_tree().physics_frame
		reached = maxf(reached, hero.global_position.x)
	assert_bool(bool(_room.get(&"broke"))).override_failure_message("the planks never gave with Seren behind him").is_true()
	assert_float(reached).override_failure_message("held at %.0f (BreakX %.0f): an invisible stop" % [reached, bx]).is_greater_equal(bx - 18.0)
