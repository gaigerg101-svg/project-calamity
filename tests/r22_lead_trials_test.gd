extends GdUnitTestSuite
## Run 22 lead: the Trials show no damage digits (the brief: "keep it consistent" with the story rooms), but do show the Ichor counter.

var _room: Node = null
var _old: Node = null


func after_test() -> void:
	if _old != null:
		get_tree().current_scene = _old
	if is_instance_valid(_room):
		_room.queue_free()
	_room = null


func _as_scene(path: String) -> void:
	_old = get_tree().current_scene
	_room = Node2D.new()
	_room.scene_file_path = path
	get_tree().root.add_child(_room)
	get_tree().current_scene = _room


func test_no_damage_digits_in_the_trials_but_the_ichor_counter_shows() -> void:
	_as_scene("res://rooms/trials/trials_room.tscn")
	assert_bool(DamageNumber.no_digits_scene(get_tree())).is_true()
	assert_bool(DamageNumber.story_scene(get_tree())).override_failure_message("the Trials is not a story room: its Ichor counter shows").is_false()
	var n0: int = DamageNumbers.shown_total
	DamageNumbers.spawn(get_tree(), Vector2(100, 100), 8)
	assert_int(DamageNumbers.shown_total).is_equal(n0)


func test_the_labs_keep_their_numbers() -> void:
	_as_scene("res://rooms/combat/combat_lab.tscn")
	assert_bool(DamageNumber.no_digits_scene(get_tree())).is_false()
