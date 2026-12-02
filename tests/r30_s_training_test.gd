extends GdUnitTestSuite
## Run 30 lane S: the new first-act order (R30 FIRST ACT): the town is a walk with Seren ahead (never on a resident, the notice or a door),
## then the training ground (rooms/story/training.tscn): move, jump, combo on the post, the air kick on the sack, a short spar, in that
## order, each done on the yard itself; then the evening. Only the starting kit there.

const TRAINING: String = "res://rooms/story/training.tscn"

var _room: Node = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R58 begin: R58 TUTORIAL (ON by default since Build 1) opens tutorial58 at the training step; this suite proves the OLD yard (training.tscn)
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, false)
	# R58 end
	GameState.reset()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r30_s_training.cfg"
	Chain.chain_path = "user://tests/r30_s_training_chain.cfg"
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
		F2Tunables.set_value(&"r31_places", false)  # Run 31: this suite pins Run 30's yard (r31_s_course_test plays the course)
	_r60_pin_rows()  # Run 60 flip proof
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	_r60_unpin_rows()  # Run 60 flip proof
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


func test_the_training_ground_comes_after_the_town() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Story.route30()).is_true()
	Story.next(get_tree(), &"town")
	assert_str(_seen.back()).override_failure_message("after the town: the training ground").is_equal(Story.TRAINING)
	Story.next(get_tree(), &"training")
	assert_str(_seen.back()).override_failure_message("then the evening").is_equal(Story.SCENES_R28[&"evening"])


func test_first_act_off_is_run_29() -> void:
	F2Tunables.set_value(Story.F2_ROUTE30, false)
	Showcase.start_chain(get_tree())
	assert_array(Story.steps()).is_equal(Story.STEPS_R28)


func test_lessons_play_in_order_on_the_yard() -> void:
	Showcase.start_chain(get_tree())
	_room = (load(TRAINING) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	var hero: Hero = _room.get(&"hero") as Hero
	assert_object(hero).is_not_null()
	assert_bool(Kit.has(&"dash")).override_failure_message("the starting kit only in the yard").is_false()
	var trace: Array[String] = []
	for i: int in 5400:
		if i % 200 == 0:
			trace.append("%d %s s%d x%d y%d fl%s busy%s ph%d sh%d" % [i, _room.get(&"tstage"), int(_room.get(&"step")), int(hero.global_position.x), int(hero.global_position.y), hero.is_on_floor(), hero.combat.is_busy(), int(_room.get(&"post_hits")), int(_room.get(&"sack_hits"))])
		_room.call(&"bot_tick")
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()
		await get_tree().physics_frame
		if bool(_room.get(&"_done_emitted")):
			break
	var done: Array = _room.get(&"steps_done") as Array
	assert_array(done).override_failure_message("lessons done: %s
%s" % [done, "
".join(trace)]).is_equal(["move", "jump", "combo", "air_attack", "spar"])
	assert_int(int(_room.get(&"post_hits"))).is_greater_equal(3)
	assert_int(int(_room.get(&"sack_hits"))).is_greater_equal(1)
	assert_int(hero.hp).override_failure_message("she never takes him under 1 HP").is_greater_equal(1)
	assert_array(_room.get(&"lines_said") as Array).contains(["town_seren_wait", "train_1", "train_move", "train_jump", "train_post", "train_sack", "spar_start", "spar_stop"])
	var e: EyeTrail = EyeTrail.of(hero)
	if e != null:
		assert_bool(e.visible).override_failure_message("no glow before the awakening").is_false()


func test_the_town_talks_and_seren_waits_clear_of_everyone() -> void:
	Showcase.start_chain(get_tree())
	_room = (load(Story.SCENES_R28[&"town"]) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_bool(bool(_room.get(&"r30"))).override_failure_message("R30: the town is a walk").is_true()
	var talk: Talk = _room.get(&"talk") as Talk
	assert_object(talk).is_not_null()
	assert_int(talk.spots.size()).override_failure_message("4 residents and the notice").is_equal(5)
	var vs: Array = _room.get(&"villagers") as Array
	for v: Variant in vs:
		var x: float = (_room as Node).call(&"r30_clear_x", (v as Node2D).global_position.x) as float
		for w: Variant in vs:
			assert_float(absf(x - (w as Node2D).global_position.x)).override_failure_message("Seren waits clear of every resident").is_greater_equal(29.0)
	var hero: Hero = _room.get(&"hero") as Hero
	var v1: Node2D = vs[0] as Node2D
	hero.global_position = Vector2(v1.global_position.x + 10.0, hero.global_position.y)
	for i: int in 90:
		await get_tree().physics_frame
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()
	Input.action_press(&"interact")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"interact")
	await get_tree().physics_frame
	assert_array(talk.said).override_failure_message("Q by a resident: their line (busy %s, near %s, lock %s, said %s)" % [StoryLines.busy(), talk.current, hero.input.enabled, talk.said]).contains(["town_v1"])
	assert_array(_room.get(&"passed") as Array).override_failure_message("no pass-by lines on R30").is_empty()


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


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_no_dialogue"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false
