extends GdUnitTestSuite
## Run 42 (the lead, Run 41 LEARNED 8): JUMP TO owns the kit AND the chain's step. Past the S2 shrine a JUMP TO gave the grapple key while
## `Progression.unlocked(&"grapple")` (the hook's own gate, Grapple.enabled) stayed false under BEGIN's chain, so every hook failed. Every beat
## whose kit lists the grapple must leave the hook's gate open, the same way the story's own shrine does. Setup and cleanup are r34_t_jump_test's.

var _went: Array[String] = []
var _room: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	Loadout.test_mode = false
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r34_t_story.cfg"
	Chain.chain_path = "user://tests/r34_t_chain.cfg"
	PlaceNames.seen_path = "user://tests/r34_t_places.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	ChapterCard.reset_for_test()
	JumpTo.reset_for_test()
	ForestRoom.killed.clear()
	_went.clear()
	var h: Callable = func(p: String) -> void: _went.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	ForestRoute.scene_handler = h
	JumpTo.scene_handler = h
	Story.register_f2()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Bridge.stop()
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	JumpTo.reset_for_test()
	ShowcaseRoute.card_then_hall = false
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	PlaceNames.seen_path = "user://places_seen.cfg"
	for n: String in ["StoryWatch", "JumpPlacer", "ChainPrebake", "PlaceNamesWatch", "LoreWatch"]:
		var w: Node = get_tree().root.get_node_or_null(NodePath(n))
		if w != null:
			w.free()
	Loadout.test_mode = false
	Loadout.reset_to_defaults()
	Kit.reset_for_test()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _go(id: String) -> void:
	_went.clear()
	assert_bool(JumpTo.go(get_tree(), id)).override_failure_message("no beat %s" % id).is_true()


func test_every_beat_that_lists_the_grapple_can_throw_a_hook() -> void:
	var n: int = 0
	for b: Dictionary in JumpTo.beats():
		if not (b.get("kit", []) as Array).has("grapple"):
			continue
		var id: String = String(b["id"])
		if String(b.get("kind", "")) in ["hall", "finale", "ending", "card"]:
			continue  # from the card on the kit is not gated (r34_t_jump_test: test_from_the_hall_on_he_has_everything)
		n += 1
		_go(id)
		assert_bool(Kit.has(&"grapple")).override_failure_message("%s: the kit lacks the grapple" % id).is_true()
		assert_bool(Progression.unlocked(&"grapple")).override_failure_message("%s: the kit lists the grapple but the hook's gate (Progression.unlocked) is shut" % id).is_true()
		Bridge.stop()
		Chain.leave()
	assert_int(n).override_failure_message("no grapple beats found").is_greater_equal(8)
