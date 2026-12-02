extends GdUnitTestSuite
## Run 59 F (N13; GG 30 Nov 18:20: "space should not be what presses through dialouge becaus ethen uou just jump"): STORY > R59 TALK KEY
## (`r59_talk_key`, read through R59Scope.talk_key() / TalkKey.on()), pinned ON and OFF in every case.
## ON: a line moves on with interact (Q as bound) or Enter (ui_accept without jump); Space (jump) and attack do nothing to it; the
## cap draws the interact key; a scene's hold-to-skip (SkipHold, Beats) is on interact / Enter / Esc, never Space.
## OFF: Run 58 exactly (jump, attack_a and interact move a line on; the hold is on jump and Esc).

var _host: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	Story.register_f2()
	StoryLines.reload()
	for n: Node in get_tree().root.find_children("StoryLine_*", "", true, false):
		n.free()
	StoryLines.current = null
	SkipHold.reset_for_test()
	_release_all()
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	_release_all()
	for n: Node in get_tree().root.find_children("StoryLine_*", "", true, false):
		n.free()
	StoryLines.current = null
	if is_instance_valid(_host):
		_host.free()
	_host = null
	var mark: Node = get_tree().root.get_node_or_null(NodePath(SkipHold.MARK_NAME))
	if mark != null:
		mark.free()
	SkipHold.reset_for_test()
	InputSampler.r59f_line_f = -1000
	TalkKey.line_closed_frame = -1000
	F2Tunables.end_test()


func _release_all() -> void:
	for a: StringName in [&"jump", &"attack_a", &"interact", &"grapple", &"ui_accept", &"pause", &"ui_cancel"]:
		if InputMap.has_action(a):
			Input.action_release(a)


func _row(on: bool) -> void:
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, on)
	assert_bool(R59Scope.talk_key()).is_equal(on)
	assert_bool(TalkKey.on()).is_equal(on)


var _ended: bool = false
var _full: int = 0
var _l: Variant = null


## A long line (78 letters, 156 ticks to type) with a long hold: only a press ends it inside the test.
func _line() -> void:
	if _host == null:
		_host = Node2D.new()
		_host.name = "R59FTalkHost"
		get_tree().root.add_child(_host)
	var sp: Node2D = Node2D.new()
	_host.add_child(sp)
	sp.global_position = Vector2(300.0, 300.0)
	_ended = false
	var l: StoryLines = StoryLines.say("town_v3", sp, 30.0)
	assert_object(l).is_not_null()
	_full = l.full.length()
	l.finished.connect(func(_id: String) -> void: _ended = true)
	_l = l


## The letters shown (-1 once the line has ended).
func _shown() -> int:
	if _ended or not is_instance_valid(_l):
		return -1
	return int((_l as Object).get(&"shown"))


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## One press inside a physics frame (the line's _physics_process reads it as just pressed this tick), released two ticks later.
func _tap(a: StringName) -> void:
	await get_tree().physics_frame
	Input.action_press(a)
	await _ticks(2)
	Input.action_release(a)
	await _ticks(1)


func test_with_the_row_on_space_and_attack_do_nothing_to_a_line_and_interact_moves_it_on() -> void:
	_row(true)
	_line()
	await _ticks(10)
	assert_int(_shown()).is_between(1, _full - 1)  # typing
	await _tap(&"jump")
	assert_int(_shown()).is_between(1, _full - 1)  # Space neither finished the typing nor ended the line
	await _tap(&"attack_a")
	assert_int(_shown()).is_between(1, _full - 1)
	await _tap(&"grapple")  # E is the grapple: never the talk key
	assert_int(_shown()).is_between(1, _full - 1)
	await _tap(&"interact")  # the first press finishes the typing
	assert_int(_shown()).is_equal(_full)
	await _tap(&"jump")
	assert_int(_shown()).is_equal(_full)  # a typed line: Space still does nothing
	await _tap(&"interact")  # the second press ends it
	assert_int(_shown()).is_equal(-1)


func test_with_the_row_on_enter_moves_a_line_on_but_space_as_ui_accept_does_not() -> void:
	_row(true)
	_line()
	await _ticks(10)
	# Space is ui_accept AND jump: pressed together they are Space, which never moves a line on
	await get_tree().physics_frame
	Input.action_press(&"jump")
	Input.action_press(&"ui_accept")
	await _ticks(2)
	_release_all()
	await _ticks(1)
	assert_int(_shown()).is_between(1, _full - 1)
	await _tap(&"ui_accept")  # Enter alone
	assert_int(_shown()).is_equal(_full)
	await _tap(&"ui_accept")
	assert_int(_shown()).is_equal(-1)


func test_with_the_row_off_space_moves_a_line_on_as_in_run_58() -> void:
	_row(false)
	_line()
	await _ticks(10)
	await _tap(&"jump")
	assert_int(_shown()).is_equal(_full)
	await _tap(&"jump")
	assert_int(_shown()).is_equal(-1)


func test_the_cap_and_the_hold_follow_the_row() -> void:
	_row(true)
	assert_str(String(TalkKey.action())).is_equal("interact")
	Input.action_press(&"jump")
	assert_bool(SkipHold.keys_down()).is_false()  # Space never holds a skip
	Input.action_press(&"ui_accept")
	assert_bool(SkipHold.keys_down()).is_false()  # Space as ui_accept neither
	_release_all()
	Input.action_press(&"interact")
	assert_bool(SkipHold.keys_down()).is_true()
	_release_all()
	Input.action_press(&"ui_accept")
	assert_bool(SkipHold.keys_down()).is_true()  # Enter
	_release_all()
	Input.action_press(&"pause")
	assert_bool(SkipHold.keys_down()).is_true()  # Esc stays
	_release_all()
	_row(false)
	assert_str(String(TalkKey.action())).is_equal("jump")
	Input.action_press(&"jump")
	assert_bool(SkipHold.keys_down()).is_true()  # Run 58: the hold is on jump
	_release_all()
	Input.action_press(&"interact")
	assert_bool(SkipHold.keys_down()).is_false()
	_release_all()


## Critic 8: one Q press never does two things. The press that moves a line on is the line's: the hero's InputSampler (doors, talk, beat
## triggers, the flask) sees no interact press while a line is up and for TalkKey.AFTER_F ticks after it closes; OFF: Run 58 (it sees it).
func _sampler_sees_q(s: InputSampler) -> bool:
	await get_tree().physics_frame
	Input.action_press(&"interact")
	s.sample()
	var p: bool = s.pressed(&"interact")
	Input.action_release(&"interact")
	s.sample()
	return p


func test_a_q_press_on_a_line_is_the_lines_and_the_world_sees_none_with_the_row_on() -> void:
	var s: InputSampler = InputSampler.new()
	_row(true)
	_line()
	await _ticks(4)
	assert_bool(await _sampler_sees_q(s)).is_false()  # a line is up: the door / talk / trigger never see it
	StoryLines.skip()
	assert_bool(TalkKey.world_blocked()).is_true()  # just closed: still the line's
	await _ticks(TalkKey.AFTER_F + 2)
	assert_bool(TalkKey.world_blocked()).is_false()
	assert_bool(await _sampler_sees_q(s)).is_true()  # no line: Q is the world's again
	_row(false)
	_line()
	await _ticks(4)
	assert_bool(TalkKey.world_blocked()).is_false()
	assert_bool(await _sampler_sees_q(s)).is_true()  # Run 58: the sampler always saw Q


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
