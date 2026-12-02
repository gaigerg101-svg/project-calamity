extends GdUnitTestSuite
## Night 02 B5 (lane B): the name plates over the doors. Each plate names the room behind the door: LAB, BRIGHT, RAIN, DARK, FOREST (Run 28: the Golem is gone),
## DESIRE (read from the target scene, so a "back" door is named after the room it returns to). Close doors never share a plate height.

const WANT_LAB: Dictionary = {
	&"bright": "BRIGHT", &"rain": "RAIN", &"pitch": "DARK", &"forest_boss": "FOREST", &"desire": "DESIRE",
}


func _room(path: String) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	return scene


func _leave(scene: Node) -> void:
	scene.queue_free()
	Bridge.call("stop")
	GameState.reset()


func test_the_lab_doors_have_the_five_names() -> void:
	var lab: Node = await _room("res://rooms/test/movement_lab.tscn")
	var doors: Dictionary = lab.get("doors")
	for id: StringName in WANT_LAB.keys():
		assert_str((doors[id] as RoomDoor).plate_text()).is_equal(WANT_LAB[id])
	# the doors are 48 px apart and the plates wider: neighbours are on different rows
	var ordered: Array = doors.values()
	ordered.sort_custom(func(a: RoomDoor, b: RoomDoor) -> bool: return a.position.x < b.position.x)
	for i: int in range(1, ordered.size()):
		assert_int((ordered[i] as RoomDoor).plate_row).is_not_equal((ordered[i - 1] as RoomDoor).plate_row)
	_leave(lab)


func test_every_room_has_a_plate_on_its_doors_back_to_the_lab() -> void:
	var want: Dictionary = {
		"res://rooms/light/bright_room.tscn": {&"lab": "LAB", &"arena": "FOREST"},
		"res://rooms/light/rain_room.tscn": {&"lab": "LAB", &"pitch": "DARK"},
		"res://rooms/light/pitch_room.tscn": {&"rain": "RAIN", &"lab": "LAB", &"desire": "DESIRE", &"mood": "MOOD ROOM"},  # Run 13 D: the mood room door
	}
	for path: String in want.keys():
		var room: Node = await _room(path)
		var doors: Dictionary = room.get("doors")
		var expect: Dictionary = want[path]
		assert_int(doors.size()).is_equal(expect.size())
		for id: StringName in expect.keys():
			assert_str((doors[id] as RoomDoor).plate_text()).is_equal(expect[id])
		_leave(room)


func test_the_arena_back_doors_are_named_after_where_you_came_from() -> void:
	var desire: Node = await _room("res://rooms/boss/desire_arena.tscn")
	assert_str((desire.get("door") as RoomDoor).plate_text()).is_equal("LAB")  # reset: no last room, the lab
	_leave(desire)
