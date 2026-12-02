extends GdUnitTestSuite
## Run 56 lane T (row r56_tutorial, docs/goal56/LESSONS.md v2): the Mill Yard as lesson screens on rooms/story/spaces/training56.tscn.
## Row ON: the yard's space is training56 and R56Yard runs it (three acts, the obstacle / target is the gate, the safe return, the weir);
## row OFF: Run 31's course (training31), no R56Yard (r30_s_training_test / r31_s_course_test hold the OFF side). (Setup from r31_s_course_test.)

const TRAINING: String = "res://rooms/story/training.tscn"

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r56_t_yard.cfg"
	Chain.chain_path = "user://tests/r56_t_yard_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	var h: Callable = func(_p: String) -> void: pass
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	Story.register_f2()
	if ResourceLoader.exists("res://game/fx/r31_places.gd"):
		F2Tunables.add_toggle("WORLD", &"r31_places", "R31 FIRST ACT PLACES", "", true)
		F2Tunables.set_value(&"r31_places", true)
	F2Tunables.register_r56()
	R55Scope.force = 3
	R56Scope.force_place = "training"
	R56Lessons.reset_for_test()
	Kit.force_active = 1  # the story's kit: only the starting kit in the yard (no float, no dash), as BEGIN plays it
	Kit.reset_story()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R55Scope.force = 0
	R56Scope.force_place = "-"
	R56Lessons.reset_for_test()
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


func _open(on: bool) -> Hero:
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, on)
	Showcase.start_chain(get_tree())
	_room = (load(TRAINING) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	return _room.get(&"hero") as Hero


func _yard() -> R56Yard:
	return _room.get_node_or_null(^"R56Yard") as R56Yard


func test_the_row_on_builds_the_mill_yard_and_its_controller() -> void:
	await _open(true)
	var sp: Node = _room.get(&"space") as Node
	assert_str(String(sp.get(&"space_id"))).is_equal("training56")
	var y: R56Yard = _yard()
	assert_object(y).override_failure_message("R56Yard runs the yard with the row ON").is_not_null()
	assert_int(y.plan.size()).is_equal(9)
	assert_int(int(sp.get(&"room_w"))).is_equal(6880)
	for n: String in ["RottenBarrier", "PlankBarrier", "Latch", "WolfSack", "SwingRig1", "SwingRig2", "CrateA1", "HayH2", "Free_straw", "StepA", "PostSpot", "SackSpot"]:
		assert_object(sp.get_node_or_null(NodePath(n))).override_failure_message("training56 has %s" % n).is_not_null()


func test_the_row_off_keeps_run_31s_course() -> void:
	await _open(false)
	var sp: Node = _room.get(&"space") as Node
	assert_str(String(sp.get(&"space_id"))).is_equal("training31")
	assert_object(_yard()).is_null()


func test_two_blows_break_the_rotten_barrier_and_open_the_way() -> void:
	var hero: Hero = await _open(true)
	var y: R56Yard = _yard()
	y.stage = &"lessons"
	y.cur = 4  # Y5 ATTACK
	hero.global_position = Vector2(3670.0, 320.0)
	hero.facing = 1
	await get_tree().physics_frame
	var rb: StaticBody2D = (_room.get(&"space") as Node).get_node(^"RottenBarrier") as StaticBody2D
	y._blow(hero.global_position, true)
	assert_bool(y.opened.has("RottenBarrier")).override_failure_message("one blow cracks it, it still stands").is_false()
	y._blow(hero.global_position, true)
	await get_tree().physics_frame
	assert_bool(y.opened.has("RottenBarrier")).override_failure_message("two blows break it").is_true()
	await get_tree().physics_frame
	assert_bool((rb.get_node(^"Box") as CollisionShape2D).disabled).override_failure_message("the broken barrier no longer blocks").is_true()
	assert_int(int(y.struck.get("RottenBarrier", 0))).is_equal(2)


func test_a_fall_in_a_channel_is_wet_and_puts_him_on_the_near_bank_within_60_ticks_with_no_line() -> void:
	var hero: Hero = await _open(true)
	var y: R56Yard = _yard()
	y.stage = &"lessons"
	y.cur = 1  # Y2 the channels
	hero.global_position = Vector2(1040.0, 320.0)
	for i: int in 4:
		await get_tree().physics_frame
	var safe: Vector2 = y.last_safe
	assert_float(safe.x).is_less(1080.0 - R56Yard.LIP_SAFE_PX + 1.0)
	hero.global_position = Vector2(1106.0, 300.0)  # over the first channel, falling
	hero.velocity = Vector2.ZERO
	var back: int = -1
	for i: int in 120:
		await get_tree().physics_frame
		if y.log.has("return"):
			back = i
			break
	assert_int(back).override_failure_message("he is back on the bank within 60 ticks of leaving it (%d)" % back).is_between(0, 60)
	assert_float(hero.global_position.x).is_equal_approx(safe.x, 2.0)
	for l: String in y.log:
		assert_bool(l.begins_with("line:train_fall")).override_failure_message("no line on a fall").is_false()


## The bot playing the Mill Yard end to end is the WALK's job (the lane check's first10 walk with the row ON; tools/r56t/yard_walk notes):
## inside gdUnit the hero moved at about 1/40 of his speed from the first channel on (17:35, unexplained; logged in ITER_T), so the
## end-to-end proof is the walk, not this suite.


func test_the_attack_plate_stands_from_the_lessons_first_tick_beside_the_barrier() -> void:
	var hero: Hero = await _open(true)
	if StoryLines.busy():
		StoryLines.skip()  # a line left by an earlier case of this suite (StoryLines is static)
	var y: R56Yard = _yard()
	y.stage = &"lessons"
	y.cur = 4  # Y5 ATTACK
	y.shown.append("Y5")
	hero.global_position = Vector2(3682.0, 320.0)  # where he stands to strike it: the plate must not hide under him
	hero.facing = 1
	for i: int in 6:
		await get_tree().physics_frame
		if StoryLines.busy():
			StoryLines.skip()
	var l: R56Lesson = y.lessons[4]
	assert_object(l.cap).override_failure_message("the ATTACK plate exists: f %d cap_id %s passed %s line %s in %s stage %s cur %d idle %d" % [y.f, l.cap_id, l.passed, (_room as StorySpar)._line_busy(), y._in(y.plan[4]), y.stage, y.cur, l.idle_f]).is_not_null()
	if l.cap == null:
		return
	assert_bool(l.cap_up()).override_failure_message("the ATTACK plate is up: visible %s covered %s pos %s word %s glyphs %s" % [l.cap.visible, l.cap._covered, l.cap.position, l.cap.word, l.cap.glyphs]).is_true()
	assert_bool(l.cap._covered).override_failure_message("never under his body").is_false()
	assert_str(l.cap.word).is_equal("ATTACK")


func test_the_swing_plate_says_wait_alone_then_jump_with_its_key() -> void:
	var hero: Hero = await _open(true)
	var y: R56Yard = _yard()
	y.stage = &"lessons"
	y.cur = 3  # Y4 WAIT, JUMP
	y.shown.append("Y4")
	hero.global_position = Vector2(2420.0, 320.0)
	var seen: Dictionary = {}
	for i: int in 200:
		await get_tree().physics_frame
		if StoryLines.busy():
			StoryLines.skip()
		var l: R56Lesson = y.lessons[3]
		if l.cap != null and is_instance_valid(l.cap) and l.cap.visible:
			seen[l.cap.word] = l.cap.no_keys
	assert_bool(seen.has("WAIT") and seen.has("JUMP")).override_failure_message("both states in a swing: %s" % [seen]).is_true()
	assert_bool(bool(seen.get("WAIT", false))).override_failure_message("WAIT stands alone, no key").is_true()
	assert_bool(bool(seen.get("JUMP", true))).override_failure_message("JUMP shows its key").is_false()
