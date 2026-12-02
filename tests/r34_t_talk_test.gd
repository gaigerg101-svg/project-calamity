extends GdUnitTestSuite
## Run 34 lane T item 2: TALK speeds (NORMAL / FAST / INSTANT / AUTO) and the 3x hold, TEST MODE only. Timing only: every line is still said,
## in order, and finishes (the signal scenes wait on), so the story's flags are still set. A player's build (test mode off) is always NORMAL.

const LINE: String = "home_seren_2"

var _room: Node2D = null
var _speaker: Node2D = null
var _done: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	Story.headless_on = true
	Story.register_f2()
	TalkSpeed.reset_for_test()
	Loadout.test_mode = true
	_done.clear()
	_room = Node2D.new()
	get_tree().root.add_child(_room)
	_speaker = StoryScene._StandIn.new()
	_room.add_child(_speaker)
	_speaker.global_position = Vector2(300.0, 300.0)
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	if StoryLines.current != null and is_instance_valid(StoryLines.current):
		StoryLines.current.free()
	StoryLines.current = null
	if is_instance_valid(_room):
		_room.free()
	_room = null
	TalkSpeed.reset_for_test()
	Loadout.test_mode = false
	Engine.time_scale = 1.0
	Story.headless_on = false
	F2Tunables.end_test()


## Ticks from the line's start to its end (-1: still up after `cap` ticks); the text is checked on the way.
func _life(cap: int) -> int:
	var l: StoryLines = StoryLines.say(LINE, _speaker)
	assert_object(l).is_not_null()
	l.finished.connect(func(id: String) -> void: _done.append(id))
	for i: int in cap:
		await get_tree().physics_frame
		if not is_instance_valid(l) or l._ended:
			return i + 1
	return -1


func test_normal_is_todays_timing() -> void:
	var n: int = await _life(900)
	assert_int(n).is_greater(60)  # a letter every 2 ticks plus the hold by its words
	assert_array(_done).is_equal([LINE])


func test_each_faster_mode_is_shorter_and_still_finishes_the_line() -> void:
	var normal: int = await _life(900)
	var spans: Dictionary[StringName, int] = {}
	for m: StringName in [&"fast", &"instant", &"auto"]:
		_done.clear()
		TalkSpeed.mode = m
		spans[m] = await _life(900)
		assert_array(_done).override_failure_message("%s: the line did not finish (the story waits on it): %s" % [m, _done]).is_equal([LINE])
		assert_int(spans[m]).override_failure_message("%s: not faster (%d vs %d)" % [m, spans[m], normal]).is_less(normal)
	assert_int(spans[&"instant"]).is_less(spans[&"fast"])
	assert_int(spans[&"auto"]).is_less(spans[&"instant"])


func test_instant_shows_the_whole_line_at_once() -> void:
	TalkSpeed.mode = &"instant"
	var l: StoryLines = StoryLines.say(LINE, _speaker)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(l.shown).is_equal(l.full.length())


func test_auto_moves_on_by_itself_about_four_tenths_of_a_second_after_the_line() -> void:
	TalkSpeed.mode = &"auto"
	var n: int = await _life(900)
	assert_int(n).is_between(int(TalkSpeed.AUTO_HOLD_S * 60.0), int(TalkSpeed.AUTO_HOLD_S * 60.0) + 8)


func test_the_text_never_changes() -> void:
	var t: String = StoryLines.text(LINE)
	for m: StringName in TalkSpeed.MODES:
		TalkSpeed.mode = m
		assert_str(StoryLines.text(LINE)).is_equal(t)
		var l: StoryLines = StoryLines.say(LINE, _speaker)
		assert_str(l.full).is_equal(t)
		l.free()
		StoryLines.current = null


func test_a_players_build_is_always_normal() -> void:
	TalkSpeed.mode = &"instant"
	Loadout.test_mode = false
	assert_str(String(TalkSpeed.effective())).is_equal("normal")
	assert_int(TalkSpeed.type_f()).is_equal(2)
	assert_bool(TalkSpeed.instant()).is_false()
	assert_int(TalkSpeed.hold_f(100)).is_equal(100)
	assert_int(TalkSpeed.read_f(50)).is_equal(50)


func test_the_row_cycles_in_order_and_wraps() -> void:
	assert_str(TalkSpeed.label()).is_equal("NORMAL")
	var seen: Array[String] = []
	for i: int in 5:
		TalkSpeed.cycle(1)
		seen.append(TalkSpeed.label())
	assert_array(seen).is_equal(["FAST", "INSTANT", "AUTO", "NORMAL", "FAST"])
	TalkSpeed.cycle(-1)
	assert_str(TalkSpeed.label()).is_equal("NORMAL")


func test_the_esc_cheats_page_has_the_talk_row_in_test_mode_only() -> void:
	F2Tunables.set_value(&"loadout_test_mode", true)
	var ids: Array[StringName] = []
	for r: Dictionary in CheatsPage.rows():
		ids.append(r["id"])
	assert_bool(ids.has(&"talk")).is_true()
	assert_bool(ids.has(&"record")).is_true()
	assert_str(CheatsPage.value_text(&"talk")).is_equal("NORMAL")
	CheatsPage.step(&"talk", 1)
	assert_str(CheatsPage.value_text(&"talk")).is_equal("FAST")
	F2Tunables.set_value(&"loadout_test_mode", false)
	ids.clear()
	for r: Dictionary in CheatsPage.rows():
		ids.append(r["id"])
	assert_bool(ids.has(&"talk")).is_false()
	assert_bool(ids.has(&"record")).is_false()


# ------------------------------------------------------------------ the 3x hold
func test_three_x_only_while_held_in_test_mode_and_not_paused() -> void:
	assert_bool(FastForward.wants(true, true, false)).is_true()
	assert_bool(FastForward.wants(false, true, false)).is_false()  # released: 1x
	assert_bool(FastForward.wants(true, false, false)).is_false()  # a player's build
	assert_bool(FastForward.wants(true, true, true)).is_false()  # a menu is open
	FastForward.apply(true)
	assert_float(Engine.time_scale).is_equal(3.0)
	FastForward.apply(false)
	assert_float(Engine.time_scale).is_equal(1.0)


func test_three_x_never_undoes_a_time_scale_somebody_else_set() -> void:
	Engine.time_scale = 0.5
	FastForward.apply(false)
	assert_float(Engine.time_scale).is_equal(0.5)
	Engine.time_scale = 1.0


func test_three_x_keeps_the_tick_rate_so_a_tape_stays_valid() -> void:
	assert_int(Engine.physics_ticks_per_second).is_equal(60)
	FastForward.apply(true)
	assert_int(Engine.physics_ticks_per_second).is_equal(60)
	FastForward.apply(false)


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
