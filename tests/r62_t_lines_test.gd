extends GdUnitTestSuite
## Run 62 T (D1, GG 1 Dec ~16:00: "no dialogue in this game ... just the screen will instruct you"): STORY > R62 NO DIALOGUE, both sides.
##   ON: StoryLines.say draws nothing (null, the id kept in R62Lines.held), a Talk shows no cap and Q says nothing, StoryHook.fire is a
##       no-op, ForestLevel.say waits 0 s, the story's steps skip the evening and the card (a CONTINUE saved there walks on to the road).
##   OFF: Run 61 exactly (the line is drawn and counted once by the detector, the evening and the card in the steps).
## Every case pins R62 NO DIALOGUE and the route rows it reads (R28 / R30 route, R57 NO FALL) on its own side.

var _spk: Node2D = null
var _talk: Talk = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	Story.reset_for_test()
	Story.headless_on = true
	R57Scope.register_f2()
	R60Scope.register_f2()
	R62Scope.register_f2()
	Story.register_f2()
	F2Tunables.set_value(Story.F2_ROUTE30, true)
	F2Tunables.set_value(Story.F2_ROUTE, true)
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, true)
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, false)
	StoryLines.reload()
	StoryLines.current = null
	R62Lines.reset()
	StoryHook.reset()


func after_test() -> void:
	if StoryLines.current != null and is_instance_valid(StoryLines.current):
		StoryLines.current.free()
	StoryLines.current = null
	if is_instance_valid(_talk):
		_talk.free()
	_talk = null
	if is_instance_valid(_spk):
		_spk.free()
	_spk = null
	R62Lines.reset()
	StoryHook.reset()
	Story.reset_for_test()
	Story.headless_on = false
	F2Tunables.end_test()


func _speaker() -> Node2D:
	_spk = Node2D.new()
	_spk.name = "R62TSpeaker"
	_spk.position = Vector2(320.0, 200.0)
	get_tree().root.add_child(_spk)
	return _spk


func test_on_say_draws_nothing() -> void:
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, true)
	var l: StoryLines = StoryLines.say("awaken_1", _speaker())
	assert_object(l).is_null()
	assert_bool(StoryLines.busy()).is_false()
	assert_array(R62Lines.held).contains(["awaken_1"])
	assert_int(R62Lines.count()).is_equal(0)


func test_off_say_draws_and_counts_once() -> void:
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, false)
	var l: StoryLines = StoryLines.say("awaken_1", _speaker())
	assert_object(l).is_not_null()
	assert_bool(StoryLines.busy()).is_true()
	for i: int in 20:
		l._physics_process(1.0 / 60.0)
		l._draw()
	assert_int(R62Lines.count()).is_equal(1)
	assert_str(R62Lines.log[0]).starts_with("desire:awaken_1@")
	assert_array(R62Lines.held).is_empty()


func test_on_hook_is_a_no_op() -> void:
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, true)
	assert_bool(StoryHook.fire(&"hook_snow_arrival", _speaker())).is_false()
	assert_array(StoryHook.log).is_empty()


func test_on_forest_say_waits_nothing() -> void:
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, true)
	assert_float(ForestLevel.say("sap_gift", _speaker())).is_equal(0.0)
	assert_array(R62Lines.held).contains(["sap_gift"])
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, false)
	assert_float(ForestLevel.say("sap_gift", _speaker())).is_greater(0.0)


func test_steps_skip_the_evening_and_card_on() -> void:
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, true)
	assert_array(Story.steps()).is_equal(Story.STEPS_R62)
	assert_str(String(Story.after(&"training"))).is_equal("road")
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, false)
	assert_array(Story.steps()).is_equal(Story.STEPS_R57)
	assert_str(String(Story.after(&"training"))).is_equal("evening")


func test_on_continue_at_the_evening_goes_to_the_road() -> void:
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, true)
	F2Tunables.set_value(R60Scope.ROW_CHECKPOINTS, false)  # no CONTINUE point is written by a test
	var went: Array[String] = []
	Story.scene_handler = func(p: String) -> void: went.append(p)
	Story.active = true
	Story.next(get_tree(), &"evening")
	Story.next(get_tree(), &"card")
	Story.scene_handler = Callable()
	assert_array(went).is_equal([Story.scene_path(&"road"), Story.scene_path(&"road")])


func test_on_talk_shows_no_cap() -> void:
	var resident: Node2D = _speaker()
	_talk = Talk.new()
	_talk.cap = Talk._TalkCap.new()
	_talk.add_child(_talk.cap)
	_talk.add(resident, ["town_seren_1"])
	get_tree().root.add_child(_talk)
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, true)
	_talk._physics_process(1.0 / 60.0)
	assert_bool(_talk.cap.visible).is_false()
	assert_object(_talk.current).is_null()
	assert_array(_talk.said).is_empty()
	assert_int(R62Lines.count()).is_equal(0)
