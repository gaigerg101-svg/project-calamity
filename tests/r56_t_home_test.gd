extends GdUnitTestSuite
## Run 56 lane T (row r56_tutorial; docs/goal56/LESSONS.md H1-H3): home teaches MOVE alone first (no line, no Q cap while it is up), then his
## wake thought, then JUMP at the chest, then LOOK; the whisper plays at the first of its three triggers, before Seren. Row OFF: Run 31's home
## lesson (r31_s_home_lesson_test holds it). (Setup from r31_s_home_lesson_test.)

const HOME: String = "res://rooms/story/home28.tscn"

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	GameState.reset()
	Kit.reset_for_test()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r56_t_home.cfg"
	Chain.chain_path = "user://tests/r56_t_home_chain.cfg"
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Story.register_f2()
	F2Tunables.set_value(&"r31_places", true)
	F2Tunables.register_r56()
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, true)
	R55Scope.force = 3
	R56Scope.force_place = "home"
	R56Lessons.reset_for_test()
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R55Scope.force = 0
	R56Scope.force_place = "-"
	R56Lessons.reset_for_test()
	Chain.scene_handler = Callable()
	Story.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	F2Tunables.end_test()


func _open() -> Hero:
	_room = (load(HOME) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	return _room.get(&"hero") as Hero


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()


func test_move_alone_first_then_the_thought_then_jump_then_look() -> void:
	var hero: Hero = await _open()
	var h: R56Home = _room.get_node_or_null(^"R56Home") as R56Home
	assert_object(h).override_failure_message("R56Home runs home with the row ON").is_not_null()
	var t: int = 0
	while h.phase != &"move" and t < 600:
		await _ticks(1)
		t += 1
	assert_str(String(h.phase)).is_equal("move")
	await _ticks(10)
	assert_bool(h.move.cap_up()).override_failure_message("the MOVE plate stands").is_true()
	assert_bool(StoryLines.busy()).override_failure_message("no line while MOVE is asked").is_false()
	var talk: Node = _room.get(&"talk") as Node
	assert_bool(talk.is_physics_processing()).override_failure_message("no Q cap while MOVE is asked").is_false()
	for i: int in 3:  # he walks (moved by hand: in gdUnit the story bot drives him and the hero's physics runs slow, see ITER_T 17:35)
		hero.global_position.x += 45.0
		await _ticks(2)
	await _ticks(4)
	assert_bool(h.move.learnt()).override_failure_message("80 px walked: MOVE learnt (%d)" % h.move.successes).is_true()
	assert_bool(h.log.has("thought")).override_failure_message("his wake thought after MOVE").is_true()
	t = 0
	while h.phase != &"jump" and t < 900:
		await _ticks(1)
		t += 1
	assert_str(String(h.phase)).is_equal("jump")
	await _ticks(4)
	assert_bool(h.jump.cap_up()).override_failure_message("the JUMP plate at the chest").is_true()
	assert_float(h.jump.plant.x).is_equal_approx((_room.call(&"spot", "HomeChest", Vector2.ZERO) as Vector2).x - 46.0, 1.0)  # beside the chest, never on it
	for i: int in 2:
		h.jump.success()  # the jump itself is the walk's proof (the BEGIN walk with the row ON: two jumps at the chest, 12.9 s and 13.6 s)
		await _ticks(2)
	await _ticks(2)
	assert_bool(h.jump.learnt()).override_failure_message("two jumps: JUMP learnt (%d)" % h.jump.successes).is_true()
	assert_str(String(h.phase)).is_equal("look")
	assert_bool(talk.is_physics_processing()).override_failure_message("the looks open after JUMP").is_true()


func test_the_whisper_comes_600_ticks_after_the_jumps_if_he_never_looks() -> void:
	var hero: Hero = await _open()
	var h: R56Home = _room.get_node_or_null(^"R56Home") as R56Home
	var t: int = 0
	while h.phase != &"move" and t < 600:
		await _ticks(1)
		t += 1
	h.move.successes = 2  # past MOVE and the thought, straight to the jumps
	h.phase = &"jump"
	for i: int in 2:
		h.jump.success()
		await _ticks(2)
	await _ticks(2)
	assert_str(String(h.phase)).is_equal("look")
	await _ticks(R56Home.WHISPER_JUMP_F + 30)
	assert_bool((_room.get(&"lesson") as Array).has("whisper")).override_failure_message("the whisper never waits on a look he may skip: %s" % [h.log]).is_true()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_opening"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false
