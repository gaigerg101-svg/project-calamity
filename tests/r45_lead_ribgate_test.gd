extends GdUnitTestSuite
## Run 45 lead (the Rib Gate freeze): the walk's boss bot (rimefang_arena.gd bot_tick) walks to and fro with Input.action_press(move_left / move_right) and never lets go;
## the actions are global, so a key still held when the arena is freed is still held in the Rib Gate, where the SnowBot presses move_right: left + right = no walk (vx 0).
## Which key is held at the change depends on the half-second the choice resolved on (so 2 walks of 3 froze). The fix: a SnowBot starts by releasing every action.

const JOIN_SCENE: String = "res://rooms/snow/join.tscn"

var _room: SnowRoom = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	SnowRoom.scene_handler = func(p: String) -> void: _seen.append(p)
	_seen.clear()
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	SnowRoom.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _join(x: float) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/join.json")) as Dictionary
	d["start_x"] = x
	d["start_y"] = 320.0
	SnowRoom.data_override = d
	SnowRoom.spawn_on = false
	_room = (load(JOIN_SCENE) as PackedScene).instantiate() as SnowRoom
	_room.name = "RibGateTest"
	get_tree().root.add_child(_room)
	await _wait(2)


func _walk_with(stale: StringName) -> float:
	await _join(40.0)
	if stale != &"":
		Input.action_press(stale)  # what the arena's bot left held
	var sb: SnowBot = SnowBot.new()
	sb.name = "WalkSnowBot"
	sb.room = _room
	sb.style = &"person"
	_room.add_child(sb)
	var x0: float = _room.hero.global_position.x
	await _wait(120)
	return _room.hero.global_position.x - x0


func test_a_clean_start_walks_right() -> void:
	var dx: float = await _walk_with(&"")
	assert_float(dx).is_greater(120.0)


func test_a_key_left_held_by_the_arenas_bot_does_not_freeze_the_walk() -> void:
	var dx: float = await _walk_with(&"move_left")
	assert_float(dx).is_greater(120.0)


func test_both_held_keys_are_let_go_in_either_order() -> void:
	for stale: StringName in [&"move_left", &"move_right"]:
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		Input.action_press(stale)
		var sb: SnowBot = SnowBot.new()
		var host: SnowRoom = null  # no room: _ready still lets go first
		sb.room = host
		get_tree().root.add_child(sb)
		assert_bool(Input.is_action_pressed(stale)).is_false()
		sb.free()


func test_leaving_the_rimefang_arena_lets_go_of_the_bots_move_keys() -> void:
	var arena: Node = (load("res://rooms/snow/boss/rimefang_arena.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(arena)
	await _wait(2)
	Input.action_press(&"move_left")  # bot_tick's to-and-fro after the kill
	Input.action_press(&"move_right")
	arena.free()
	assert_bool(Input.is_action_pressed(&"move_left")).is_false()
	assert_bool(Input.is_action_pressed(&"move_right")).is_false()
