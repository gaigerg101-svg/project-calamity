extends GdUnitTestSuite
## Run 29 lane D: the new awakening (F2 STORY > R29 AWAKENING; rooms/story/awakening29). OFF = Run 28's awakening scene exactly.
## Each class pick plays the whole scene (Esc-skipped) and leaves for the Forest; pressing toward a weapon picks it.

var _seen: Array[String] = []
var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r29_d_awakening.cfg"
	Chain.chain_path = "user://tests/r29_d_awakening_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	Chain.log.clear()
	StoryLines.said.clear()
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	Story.register_f2()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Story.bot_class = &""
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	Story.headless_on = false
	Story.reset_for_test()
	F2Tunables.clear_for_test()


func test_switch_picks_the_scene() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Story.awakening29()).override_failure_message("Run 30 (GG decision 5): ON by default").is_true()
	assert_str(Story.scene_path(&"awakening")).is_equal(Story.AWAKE29)
	F2Tunables.set_value(Story.F2_AWAKE29, false)
	assert_str(Story.scene_path(&"awakening")).override_failure_message("OFF = Run 28's scene").is_equal(Story.SCENES_R28[&"awakening"])


func _play(cls: StringName) -> Node:
	Showcase.start_chain(get_tree())
	F2Tunables.set_value(Story.F2_AWAKE29, true)
	for s: StringName in [&"shots", &"home", &"town", &"evening", &"card"]:
		Story.next(get_tree(), s)
	Story.bot_class = cls
	_room = (load(Story.AWAKE29) as PackedScene).instantiate()
	add_child(_room)
	_room.set(&"skipping", true)
	for i: int in 1500:
		await get_tree().physics_frame
		if _room.get(&"done"):
			break
	return _room


func _check(cls: StringName) -> void:
	var aw: Node = await _play(cls)
	var beats: Array = aw.get(&"beats") as Array
	assert_array(beats).contains(["catch", "hush", "offer", "offered", "pick", "picked:" + String(cls), "resume", "leave"])
	assert_str(String(Story.picked)).is_equal(String(cls))
	assert_bool(Story.awake).is_true()
	assert_bool(aw.find_child("DesireNew", true, false) != null).override_failure_message("Desire's new drawing").is_true()
	assert_bool(aw.find_child("DesireOld", true, false) == null).override_failure_message("no bust, no giant hand").is_true()
	assert_int((aw.get(&"weapons") as Array).size()).override_failure_message("three weapons out of its palm").is_equal(3)
	var emerged: Array = beats.filter(func(b: Variant) -> bool: return String(b).begins_with("emerge:"))
	assert_int(emerged.size()).override_failure_message("one at a time").is_equal(3)


func test_pick_sword() -> void:
	await _check(&"sword")


func test_pick_magic() -> void:
	await _check(&"magic")
	assert_str(String(Loadout.weapon)).is_equal("arcanum")


func test_pick_bow() -> void:
	await _check(&"bow")
	assert_str(String(Loadout.weapon)).is_equal("sagitta")


func test_press_toward_one() -> void:
	Showcase.start_chain(get_tree())
	_room = (load(Story.AWAKE29) as PackedScene).instantiate()
	add_child(_room)
	await get_tree().physics_frame
	var keys: Array = _room.get(&"keys") as Array
	assert_int(keys.size()).is_equal(3)
	assert_str(String(_room.call(&"key_for", &"move_left"))).override_failure_message("Left = the first (the arc's left)").is_equal(String(keys[0]))
	assert_str(String(_room.call(&"key_for", &"move_up"))).override_failure_message("Up = the second").is_equal(String(keys[1]))
	assert_str(String(_room.call(&"key_for", &"move_right"))).override_failure_message("Right = the third").is_equal(String(keys[2]))
	assert_str(String(_room.call(&"key_for", &"weapon_3"))).override_failure_message("3 still picks the third").is_equal(String(keys[2]))
	assert_str(String(_room.call(&"key_for", &"move_down"))).override_failure_message("Down is toward nothing").is_equal("")
