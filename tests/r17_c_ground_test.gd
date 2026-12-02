extends GdUnitTestSuite
## Run 17 lane C: the Bottom (C4, mock-up 06): after the choice he lands on the shore of GG's ending picture, which covers the whole view round
##   him (the ribs, the amber lake, the low sun, the statue's head), its shore line on the ground line; F2 ARENA ART off keeps the plain ground.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(3)


func _walk_right_to(x: float, max_f: int) -> void:
	Input.action_press(&"move_right")
	for i: int in max_f:
		await get_tree().physics_frame
		if _room.hero.global_position.x >= x:
			break
	Input.action_release(&"move_right")




func _end(kill: bool) -> void:
	_room.desire.health.hp = 1
	_room.desire.begin_spent()
	await _wait(10)
	_room.call(&"_choose", &"killed" if kill else &"spared")
	for i: int in 400:
		await get_tree().physics_frame
		if _room.stage == &"over":
			break
	await _wait(60)


func test_he_lands_in_the_bottom_picture() -> void:
	await _load(3)
	await _end(true)
	assert_str(String(_room.stage)).is_equal("over")
	var pic: Sprite2D = _room.bottom_pic
	assert_object(pic).is_not_null()
	var r: Rect2 = Rect2(pic.position, pic.texture.get_size())
	var x: float = _room.hero.global_position.x
	assert_float(r.position.x).is_less_equal(x - 400.0)  # the view round him is all picture, both ways
	assert_float(r.end.x).is_greater_equal(x + 400.0)
	assert_float(r.position.y).is_less_equal(FinaleRoom.GROUND_Y - 360.0)
	assert_float(r.end.y).is_greater_equal(FinaleRoom.GROUND_Y + 60.0)


func test_art_off_keeps_the_plain_ground() -> void:
	F2Tunables.set_value(ArenaStack.ART_ROW, false)
	await _load(3)
	await _end(true)
	assert_object(_room.bottom_pic).is_null()
