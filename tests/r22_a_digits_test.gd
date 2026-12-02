extends GdUnitTestSuite
## Run 22 lane A (live Trials review): DamageNumber.no_digits_scene() called itself (a stack overflow, a SCRIPT ERROR on every hit in any scene). It must answer, true in the
## story rooms and the Trials, false in the labs and arenas.

var _old: Node = null
var _stand_in: Node = null


func before_test() -> void:
	_old = get_tree().current_scene


func after_test() -> void:
	get_tree().current_scene = _old
	if is_instance_valid(_stand_in):
		_stand_in.free()
	_stand_in = null


func _answer_in(path: String) -> bool:
	if is_instance_valid(_stand_in):
		_stand_in.free()
	_stand_in = Node.new()
	_stand_in.name = "StandIn"
	get_tree().root.add_child(_stand_in)
	_stand_in.scene_file_path = path
	get_tree().current_scene = _stand_in
	return DamageNumber.no_digits_scene(get_tree())


func test_no_digits_scene_answers_without_recursing() -> void:
	assert_bool(DamageNumber.no_digits_scene(null)).is_false()
	assert_bool(_answer_in("res://rooms/trials/trials_room.tscn")).is_true()
	assert_bool(_answer_in("res://rooms/finale/finale_world.tscn")).is_true()
	assert_bool(_answer_in("res://rooms/showcase/showcase_room.tscn")).is_true()
	assert_bool(_answer_in("res://rooms/arena/arena.tscn")).is_false()
	assert_bool(DamageNumber.story_scene(get_tree())).is_false()  # the Trials stay a non-story room for the HUD's Ichor counter
