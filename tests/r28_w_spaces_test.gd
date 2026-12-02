extends GdUnitTestSuite
## Run 28 W: the town and the road as StorySpaces for lane O. Each loads its art (the new sky/near/fg layers too), carries the markers O's
## scenes read, and the road has the Bridge body O switches off at the break, with nothing under the gorge (the floor ends at the Edge).

var _sp: Node2D = null


func after_test() -> void:
	if is_instance_valid(_sp):
		_sp.free()
	_sp = null


func _load(id: String) -> StorySpace:
	_sp = (load("res://rooms/story/spaces/%s.tscn" % id) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(_sp)
	return _sp as StorySpace


func test_the_town_has_its_layers_and_markers() -> void:
	var s: StorySpace = _load("town")
	for n: StringName in [&"sky", &"far", &"mid", &"near", &"play", &"fg"]:
		assert_bool(s.layers.has(n)).override_failure_message("town layer %s" % n).is_true()
	assert_int(s.layers[&"fg"].z_index).override_failure_message("the foreground draws in front of him").is_greater(0)
	for m: String in ["HeroSpot", "SerenSpot", "Villager1", "Villager2", "Villager3", "Notice", "RingL", "RingR", "FloorY", "Door"]:
		assert_object(s.get_node_or_null(NodePath(m))).override_failure_message("town marker %s" % m).is_not_null()
	assert_int(s.room_w).is_equal(1280)


func test_the_road_has_a_bridge_over_nothing() -> void:
	var s: StorySpace = _load("road")
	for m: String in ["BridgeL", "BridgeR", "BreakX", "Edge"]:
		assert_object(s.get_node_or_null(NodePath(m))).override_failure_message("road marker %s" % m).is_not_null()
	var b: StaticBody2D = s.get_node_or_null(^"Bridge") as StaticBody2D
	assert_object(b).override_failure_message("the Bridge body O turns off").is_not_null()
	var brk: float = s.spot(&"BreakX").x
	assert_float(brk).is_greater(s.spot(&"BridgeL").x)
	assert_float(brk).is_less(s.spot(&"BridgeR").x)
	# under the break nothing of the space's own floor: it ends at the Edge
	for c: Node in s.floor_body.get_children():
		var cs: CollisionShape2D = c as CollisionShape2D
		var r: Rect2 = Rect2(cs.position - (cs.shape as RectangleShape2D).size * 0.5, (cs.shape as RectangleShape2D).size)
		assert_bool(r.has_point(Vector2(brk, 330.0))).override_failure_message("a floor under the break: %s" % r).is_false()


func test_the_old_spaces_are_unchanged() -> void:
	var s: StorySpace = _load("street")
	assert_bool(s.layers.has(&"sky") or s.layers.has(&"near") or s.layers.has(&"fg")).is_false()
	assert_bool(s.layers.has(&"far") and s.layers.has(&"play")).is_true()
