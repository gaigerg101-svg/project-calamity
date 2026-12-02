extends GdUnitTestSuite
## Run 31 lane S (GG note 4): the yard as a paced seven-step course on lane A's training31. (Setup copied from r30_s_training_test.)
## Run 30 lane S: the new first-act order (R30 FIRST ACT): the town is a walk with Seren ahead (never on a resident, the notice or a door),
## then the training ground (rooms/story/training.tscn): move, jump, combo on the post, the air kick on the sack, a short spar, in that
## order, each done on the yard itself; then the evening. Only the starting kit there.

const TRAINING: String = "res://rooms/story/training.tscn"

var _room: Node = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r31_s_course.cfg"
	Chain.chain_path = "user://tests/r31_s_course_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	Story.register_f2()
	if ResourceLoader.exists("res://game/fx/r31_places.gd"):
		F2Tunables.add_toggle("WORLD", &"r31_places", "R31 FIRST ACT PLACES", "", true)
		F2Tunables.set_value(&"r31_places", true)  # lane A's course


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	var w: Node = get_tree().root.get_node_or_null(^"StoryWatch")
	if w != null:
		w.free()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func _open() -> Hero:
	Showcase.start_chain(get_tree())
	_room = (load(TRAINING) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	return _room.get(&"hero") as Hero


func test_the_seven_steps_play_in_order() -> void:
	var hero: Hero = await _open()
	assert_bool(bool(_room.get(&"course"))).override_failure_message("training31 is in: the course").is_true()
	var trace: Array[String] = []
	for i: int in 9000:
		if i % 200 == 0:
			trace.append("%d %s s%d x%d y%d fl%s falls%d sx%d" % [i, _room.get(&"tstage"), int(_room.get(&"step")), int(hero.global_position.x), int(hero.global_position.y), hero.is_on_floor(), int(_room.get(&"falls")), int((_room.get(&"seren") as Node2D).global_position.x)])
		_room.call(&"bot_tick")
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()
		await get_tree().physics_frame
		if bool(_room.get(&"_done_emitted")):
			break
	var done: Array = _room.get(&"steps_done") as Array
	assert_array(done).override_failure_message("steps done: %s
%s" % [done, "
".join(trace)]).is_equal(["step", "gap", "ledge", "swing", "combo", "air_attack", "spar"])
	assert_array(_room.get(&"lines_said") as Array).contains(["train_step", "train_gap", "train_ledge", "train_swing", "train_post", "train_sack", "spar_start"])
	var sx: float = (_room.get(&"seren") as Node2D).global_position.y
	assert_float(sx).override_failure_message("Seren never fell in a pit").is_less_equal(330.0)


func test_a_fall_returns_a_few_steps_back() -> void:
	var hero: Hero = await _open()
	var b: Vector2 = _room.call(&"_marker_v", &"RetryB", Vector2.INF) as Vector2
	hero.global_position = Vector2(460.0, 360.0)  # in the ditch
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(int(_room.get(&"falls"))).is_equal(1)
	assert_float(hero.global_position.x).is_equal_approx(b.x, 1.0)
	var d: Vector2 = _room.call(&"_marker_v", &"RetryD", Vector2.INF) as Vector2
	hero.global_position = Vector2(760.0, 380.0)  # in the pit
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(int(_room.get(&"falls"))).is_equal(2)
	assert_float(hero.global_position.x).override_failure_message("never the yard's gate").is_equal_approx(d.x, 1.0)


func test_the_dummy_swings_by_position_only() -> void:
	await _open()
	var dm: Node2D = _room.get(&"_dummy") as Node2D
	assert_object(dm).is_not_null()
	var xs: Array[float] = []
	for i: int in 160:
		await get_tree().physics_frame
		xs.append(dm.global_position.x)
		assert_float(dm.global_rotation).is_equal(0.0)
	assert_float(xs.max() - xs.min()).is_greater(60.0)
