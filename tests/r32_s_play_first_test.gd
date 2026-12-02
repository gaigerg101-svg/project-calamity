extends GdUnitTestSuite
## Run 32 S (GG 18 Nov: "this first opening minute and a half is just ... not fun"): F2 STORY > R32 PLAY FIRST (ON): BEGIN goes straight
## to the home (control at once); the opening shots are skipped. OFF: Run 31 exactly (the shots first). The world's hook still lands in
## the home: Corvin names the amber as the god's blood and what it cost (home_corvin_2).

var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r32_s_play_first.cfg"
	Chain.chain_path = "user://tests/r32_s_play_first_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	Chain.log.clear()
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	Story.register_f2()
	StoryLines.reload()


func after_test() -> void:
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
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func test_begin_goes_straight_to_the_home() -> void:
	assert_bool(Story.play_first()).override_failure_message("R32 PLAY FIRST is ON by default").is_true()
	Showcase.start_chain(get_tree())
	assert_bool(Story.route28()).is_true()
	assert_array(_seen).is_equal([Story.scene_path(&"home")])
	assert_bool(Story.log.has("shots")).override_failure_message("no opening shots before control").is_false()


func test_off_plays_the_shots_first() -> void:
	F2Tunables.set_value(Story.F2_PLAY_FIRST, false)
	Showcase.start_chain(get_tree())
	assert_array(_seen).is_equal([Story.scene_path(&"shots")])


func test_the_hook_is_said_in_the_home() -> void:
	var t: String = StoryLines.text("home_corvin_2").to_lower()
	assert_str(t).contains("god's blood")
	assert_str(t).contains("ichor")  # leftover 4 (main): the word said plainly once in the first two minutes
	assert_str(t).contains("took her")
