extends GdUnitTestSuite
## Run 30 S (GG live, 20:50): story speech sits just over its speaker's head, centred on it, inside the screen, and never over any
## figure's head (three people by the fire: the box rises over all of them).

var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Story.headless_on = true
	Story.register_f2()
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	if StoryLines.current != null and is_instance_valid(StoryLines.current):
		StoryLines.current.free()
	StoryLines.current = null
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Story.headless_on = false
	F2Tunables.end_test()


func _fig(x: float, tall: float) -> Node2D:
	var n: StoryScene._StandIn = StoryScene._StandIn.new()
	n.tall = tall
	_room.add_child(n)
	n.global_position = Vector2(x, 300.0)
	return n


func test_speech_sits_over_the_speakers_head_and_clear_of_every_face() -> void:
	assert_bool(Story.route30()).is_true()
	_room = Node2D.new()
	get_tree().root.add_child(_room)
	var a: Node2D = _fig(300.0, 44.0)
	var seren: Node2D = _fig(322.0, 44.0)
	var c: Node2D = _fig(346.0, 50.0)
	var l: StoryLines = StoryLines.say("home_seren_2", seren)
	assert_object(l).is_not_null()
	for i: int in 200:
		await get_tree().physics_frame
		if l.shown >= l.full.length():
			break
	var box: Rect2 = l.box
	assert_bool(Rect2(0, 0, 640, 360).encloses(box)).override_failure_message("inside the screen: %s" % box).is_true()
	for fr: Rect2 in l.figure_rects():
		assert_bool(box.intersects(fr)).override_failure_message("over a face: box %s figure %s" % [box, fr]).is_false()
	var head: float = (seren.call(&"say_at") as Vector2).y
	assert_float(box.end.y).override_failure_message("just over her head").is_less_equal(head)
	assert_float(head - 60.0 - box.end.y).override_failure_message("not far above (%s)" % box).is_less(0.0)
	assert_float(absf(box.get_center().x - 322.0)).override_failure_message("centred on her").is_less(30.0)
	assert_int(l.figure_rects().size()).is_equal(3)
	assert_object(a).is_not_null()
	assert_object(c).is_not_null()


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
