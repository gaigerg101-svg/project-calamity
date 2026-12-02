extends GdUnitTestSuite
## Run 28 lane O: the R28 route (F2 STORY > R28 ROUTE, ON): BEGIN -> the shots -> home (playable) -> the town and its spar -> the evening
## -> "Two weeks later" -> the road and the bridge -> the awakening (the pick) -> lane W's Forest (or, until it exists, the chain's
## rooms as after the old opening). OFF: Run 27's BEGIN exactly. Scene changes go through the handlers: nothing is loaded for real,
## except the one test that plays the awakening scene's pick.

var _seen: Array[String] = []
var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r28_o_route.cfg"
	Chain.chain_path = "user://tests/r28_o_route_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	Chain.log.clear()
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	Story.register_f2()
	F2Tunables.set_value(Story.F2_AWAKE29, false)  # Run 30: R29 AWAKENING is ON now; this suite pins Run 28's awakening (r29_d_awakening_test has the new one)
	F2Tunables.set_value(Story.F2_ROUTE30, false)  # Run 30: this suite pins Run 28/29's order (the spar in the town); R30 FIRST ACT is r30_s_training_test
	F2Tunables.set_value(Story.F2_PLAY_FIRST, false)  # Run 32 S: this suite pins the shots first; R32 PLAY FIRST is r32s_play_first_test


func after_test() -> void:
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
	Story.bot_class = &""
	Story.name_path = "user://story.cfg"
	Story.drop_at = Vector2.INF
	var w: Node = get_tree().root.get_node_or_null(^"StoryWatch")
	if w != null:
		w.free()
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func test_the_route_plays_in_order_to_the_forest() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Story.route28()).is_true()
	assert_array(_seen).is_equal([Story.SCENES_R28[&"shots"]])
	var order: Array[StringName] = [&"shots", &"home", &"town", &"evening", &"card", &"road"]
	for i: int in order.size():
		Story.next(get_tree(), order[i])
		var want: StringName = Story.STEPS_R28[i + 1]
		assert_str(_seen.back()).override_failure_message("after %s comes %s" % [order[i], want]).is_equal(Story.SCENES_R28[want])
	assert_bool(Story.unarmed()).override_failure_message("before the awakening: his hands only").is_true()
	Story.pick(&"bow")
	assert_bool(Story.unarmed()).is_false()
	assert_str(String(Loadout.weapon)).is_equal("sagitta")
	Story.next(get_tree(), &"awakening")
	assert_bool(Story.active).is_false()
	assert_array(Story.log).contains(["begin", "shots", "home", "town", "evening", "card", "road", "awakening", "pick:bow", "forest"])
	if ResourceLoader.exists(Story.FOREST):
		assert_str(_seen.back()).override_failure_message("lane W's Forest takes him").is_equal(Story.FOREST)
		Story.forest_done(get_tree())
	assert_str(String(Chain.where)).override_failure_message("then the chain's rooms (the Yard)").is_equal("room")
	assert_bool(_seen.has(Showcase.SCENES[&"opening"])).override_failure_message("the old sky fall and hand are skipped").is_false()


func test_route_off_is_run_27() -> void:
	F2Tunables.set_value(Story.F2_ROUTE, false)
	Showcase.start_chain(get_tree())
	assert_bool(Story.route28()).is_false()
	assert_array(Story.steps()).is_equal(Story.STEPS)
	assert_str(_seen.back()).is_equal(Story.SCENES[&"stills"] if Story.stills_on() else Story.SCENES[&"home"])
	Story.next(get_tree(), &"stills")
	assert_str(_seen.back()).is_equal(Story.SCENES[&"home"])
	Story.next(get_tree(), &"home")
	assert_str(_seen.back()).is_equal(Story.scene_path(&"street"))
	assert_bool(Story.unarmed()).override_failure_message("Run 27 has no empty-handed part").is_false()
	assert_array(StoryStills.ids()).is_equal(["world"])


func test_the_shots_come_from_data() -> void:
	Showcase.start_chain(get_tree())
	var ids: Array[String] = StoryStills.ids()
	assert_int(ids.size()).override_failure_message("5-8 shots (two cut by the judge)").is_between(5, 8)
	assert_str(ids[0]).override_failure_message("Run 27's mountain shot first").is_equal("world")
	var total: int = 0
	for id: String in ids:
		total += StoryStills.min_f(id)
		for l: String in StoryStills.lines_of(id):
			assert_bool(StoryLines.lines().has(l)).override_failure_message("shot %s line %s" % [id, l]).is_true()
	assert_int(total).override_failure_message("60-90 s of shots").is_between(60 * 60, 90 * 60)
	assert_str(String(StoryStills.step_id())).is_equal("shots")


func test_the_town_spar_has_no_pick_and_the_watch_ignores_it() -> void:
	Showcase.start_chain(get_tree())
	Story.next(get_tree(), &"shots")
	Story.next(get_tree(), &"home")
	Story.step = &"street"  # even if a room says it is the street, R28's spar never picks (the pick is the awakening's)
	Story.spar_done(get_tree(), &"magic")
	assert_str(String(Story.picked)).is_equal("")
	assert_bool(Story.awake).is_false()


func test_the_awakening_picks_and_leaves_for_the_forest() -> void:
	Showcase.start_chain(get_tree())
	for s: StringName in [&"shots", &"home", &"town", &"evening", &"card"]:
		Story.next(get_tree(), s)
	Story.bot_class = &"magic"
	_room = (load(Story.SCENES_R28[&"awakening"]) as PackedScene).instantiate()
	add_child(_room)
	var aw: Node = _room
	aw.set(&"skipping", true)  # Esc: straight to the hush, the offer's lines skipped
	for i: int in 1200:
		await get_tree().physics_frame
		if aw.get(&"done"):
			break
	var beats: Array = aw.get(&"beats") as Array
	assert_array(beats).contains(["hush", "pick", "picked:magic", "resume", "leave"])
	assert_str(String(Story.picked)).is_equal("magic")
	assert_bool(Story.awake).is_true()
	assert_bool(_room.find_child("DesireOld", true, false) != null).override_failure_message("Desire's old design is in the awakening").is_true()
