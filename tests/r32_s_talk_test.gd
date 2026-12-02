extends GdUnitTestSuite
## Run 32 S (GG 18 Nov: "things are overlapped like with dialog ... moves and talks so weird"): clean talk.
## 1. One box at a time, and a line is never cut before it is read: a second line waits, hidden, until the first is read.
##    A line marked "cuts" (the bridge's snap) still cuts in at once.
## 2. A speaker stands still while it talks (walk_to holds the walker in place while its line is up).
## 3. No box off screen: wherever the speaker stands, the whole box is inside the 640 x 360 screen.
## (Q during a line never starts a second one: r31/14f99fc8a's own test, kept.)

const HOME: String = "res://rooms/story/home28.tscn"

var _host: Node2D = null
var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r32_s_talk.cfg"
	Chain.chain_path = "user://tests/r32_s_talk_chain.cfg"
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Story.register_f2()
	StoryLines.reload()
	# Run 32 gate fix: an earlier suite's leftover box counted as "two boxes at once" in the sharded gate (Run 21 lesson 4: clear the tree in before_test)
	for n: Node in get_tree().root.find_children("StoryLine_*", "", true, false):
		n.free()
	StoryLines.current = null
	StoryLines.walked.clear()
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	for n: Node in get_tree().root.find_children("StoryLine_*", "", true, false):
		n.free()
	StoryLines.current = null
	if is_instance_valid(_host):
		_host.free()
	_host = null
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Chain.scene_handler = Callable()
	Story.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	F2Tunables.end_test()


func _speaker(x: float, y: float = 300.0) -> Node2D:
	if _host == null:
		_host = Node2D.new()
		_host.name = "R32TalkHost"
		get_tree().root.add_child(_host)
	var n: Node2D = Node2D.new()
	_host.add_child(n)
	n.global_position = Vector2(x, y)
	return n


func _visible_boxes() -> int:
	var n: int = 0
	for c: Node in get_tree().root.find_children("StoryLine_*", "", true, false):
		var l: StoryLines = c as StoryLines
		if l != null and not l._ended and l.visible:
			n += 1
	return n


func test_one_box_at_a_time_and_never_cut_before_read() -> void:
	var a: StoryLines = StoryLines.say("town_v1", _speaker(200.0))
	await get_tree().physics_frame
	var b: StoryLines = StoryLines.say("town_seren_1", _speaker(400.0))
	assert_object(b).is_not_null()
	var most: int = 0
	var a_left_at_b_start: int = -1
	for i: int in 600:
		await get_tree().physics_frame
		most = maxi(most, _visible_boxes())
		if a_left_at_b_start < 0 and is_instance_valid(b) and b.visible and b.f > 0:
			a_left_at_b_start = 0 if not is_instance_valid(a) or a._ended else a.read_left_f()
		if not StoryLines.busy():
			break
	assert_int(most).override_failure_message("two boxes on screen at once").is_equal(1)
	assert_int(a_left_at_b_start).override_failure_message("the second line started before the first was read").is_equal(0)
	assert_bool(StoryLines.said.has("town_seren_1")).is_true()


func test_a_cutting_line_cuts_in_at_once() -> void:
	var a: StoryLines = StoryLines.say("mono_bridge", _speaker(200.0))
	await get_tree().physics_frame
	var b: StoryLines = StoryLines.say("bridge_2", _speaker(300.0))
	assert_bool(not is_instance_valid(a) or a._ended).override_failure_message("the snap's shout cuts in").is_true()
	assert_bool(b.visible).is_true()


func test_a_speaker_stands_still_while_it_talks() -> void:
	_room = (load(HOME) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	var c: Node2D = _room.get(&"corvin") as Node2D
	StoryLines.current = null
	var x0: float = c.global_position.x
	var l: StoryLines = StoryLines.say("home_corvin", c, 3.0)
	assert_object(l).is_not_null()
	_room.call(&"walk_to", c, x0 + 200.0, 400, 1.2)
	for i: int in 60:
		await get_tree().physics_frame
	assert_float(c.global_position.x).override_failure_message("he walked while talking").is_equal(x0)
	assert_bool(StoryLines.walked.has("home_corvin")).override_failure_message("the walk watcher saw him move").is_false()
	l._end()
	for i: int in 30:
		await get_tree().physics_frame
	assert_float(c.global_position.x).override_failure_message("he walks on once the line is over").is_greater(x0 + 10.0)


func test_no_box_off_screen() -> void:
	var spots: Array[Vector2] = [Vector2(-300.0, 300.0), Vector2(2.0, 20.0), Vector2(320.0, 400.0), Vector2(900.0, 300.0), Vector2(638.0, 6.0)]
	for p: Vector2 in spots:
		for id: String in ["eve_1", "mono_cot", "awaken_1", "lore_riders_1"]:
			var l: StoryLines = StoryLines.say(id, _speaker(p.x, p.y))
			if l._after != null:
				l._after._end()
				l._after = null
			l._place()
			var screen: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
			assert_bool(screen.encloses(l.box)).override_failure_message("%s at %s: box %s off screen" % [id, p, l.box]).is_true()
			l._end()


func test_at_most_one_line_waits() -> void:
	var a: StoryLines = StoryLines.say("town_v1", _speaker(200.0))
	await get_tree().physics_frame
	var b: StoryLines = StoryLines.say("train_fall_1", _speaker(300.0))
	var c: StoryLines = StoryLines.say("train_fall_2", _speaker(300.0))
	assert_bool(not is_instance_valid(b) or b._ended).override_failure_message("a second waiting line piles up").is_true()
	assert_bool(is_instance_valid(a) and not a._ended).override_failure_message("the line on screen is never cut unread").is_true()
	assert_object(c._after).is_same(a)


## Leftover 3 (main, 12:00): Seren's voice from the gorge's rim ("Stay by the river!") never reads as a box with no speaker: it sits at the
## screen's top with a mark pointing up to her, the mark inside the screen, wherever he stands.
func test_a_voice_from_above_points_up_to_its_speaker() -> void:
	for x: float in [-200.0, 6.0, 320.0, 634.0, 900.0]:
		var l: StoryLines = StoryLines.say("forest_seren", _speaker(x, 300.0))
		if l._after != null:
			l._after._end()
			l._after = null
		l._place()
		assert_int(l.off_side).override_failure_message("no up mark at %s" % x).is_equal(2)
		assert_bool(Rect2(0.0, 0.0, 640.0, 360.0).encloses(l.box)).override_failure_message("box %s off screen" % l.box).is_true()
		assert_float(l.box.position.y - 7.0).override_failure_message("the up mark is off the screen's top").is_greater_equal(0.0)
		l._end()


## Leftover 5 (the person-pace pass: Seren's town line typed over Old Tam, Seren off the screen): a speaker past an edge gets an arrow
## inside the screen pointing to it, never a bare box at the edge.
func test_a_speaker_off_the_side_gets_an_arrow_inside_the_screen() -> void:
	for p: Vector2 in [Vector2(-120.0, 300.0), Vector2(900.0, 300.0)]:
		var l: StoryLines = StoryLines.say("town_seren_1", _speaker(p.x, p.y))
		if l._after != null:
			l._after._end()
			l._after = null
		l._place()
		assert_int(l.off_side).is_equal(-1 if p.x < 0.0 else 1)
		var arrow_x: float = l.box.position.x - 7.0 if l.off_side < 0 else l.box.end.x + 7.0
		assert_bool(arrow_x >= 0.0 and arrow_x <= 640.0).override_failure_message("the arrow at %s is off the screen" % arrow_x).is_true()
		l._end()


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
