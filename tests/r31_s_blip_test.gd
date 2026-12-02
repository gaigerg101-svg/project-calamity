extends GdUnitTestSuite
## Run 31 S (GG decision 4): character blips. Every 3rd letter, none on spaces or punctuation, >= 60 ms apart, one voice per speaker,
## the narrator / cards / thoughts silent, F2 SOUND > R31 BLIPS OFF = silent (Run 30).

var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Story.headless_on = true
	Story.register_f2()
	Blip.reset_for_test()
	StoryLines.reload()
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	if StoryLines.current != null and is_instance_valid(StoryLines.current):
		StoryLines.current.free()
	StoryLines.current = null
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Blip.reset_for_test()
	Story.headless_on = false
	F2Tunables.end_test()


func test_every_third_letter_and_never_a_space() -> void:
	assert_bool(Blip.wants("a", 1)).is_true()
	assert_bool(Blip.wants("b", 2)).is_false()
	assert_bool(Blip.wants("c", 3)).is_false()
	assert_bool(Blip.wants("d", 4)).is_true()
	assert_bool(Blip.wants(" ", 1)).is_false()
	assert_bool(Blip.wants(".", 4)).is_false()
	assert_bool(Blip.wants("!", 1)).is_false()


func test_sixty_ms_gap() -> void:
	Blip.now_ms_override = 1000
	assert_bool(Blip.play(null, "seren")).is_true()
	Blip.now_ms_override = 1040
	assert_bool(Blip.play(null, "seren")).is_false()
	Blip.now_ms_override = 1061
	assert_bool(Blip.play(null, "seren")).is_true()


func test_voices_per_speaker_and_silent_narrator() -> void:
	assert_str(Blip.voice_for(StoryLines.row("town_v4"))).is_equal("v_kid")
	assert_str(Blip.voice_for(StoryLines.row("town_v2"))).is_equal("v_goat")
	assert_str(Blip.voice_for({"who": "seren"})).is_equal("seren")
	assert_str(Blip.voice_for({"who": "corvin"})).is_equal("corvin")
	assert_str(Blip.voice_for({"who": "desire"})).is_equal("desire")
	assert_str(Blip.voice_for({"who": "soldier"})).is_equal("soldier")
	for silent: String in ["still", "card", "look", "mono"]:
		assert_str(Blip.voice_for({"who": silent})).is_equal("")
	for v: String in Blip.VOICES:
		assert_bool(ResourceLoader.exists(str((Blip.VOICES[v] as Array)[0]))).override_failure_message(v).is_true()


func _type_line(id: String) -> StoryLines:
	_room = Node2D.new()
	get_tree().root.add_child(_room)
	var sp: Node2D = Node2D.new()
	_room.add_child(sp)
	sp.global_position = Vector2(320, 300)
	var l: StoryLines = StoryLines.say(id, sp, 5.0)
	for i: int in 400:
		await get_tree().physics_frame
		if l == null or l.shown >= l.full.length():
			break
	return l


func test_a_said_line_blips_once_per_three_letters() -> void:
	var l: StoryLines = await _type_line("town_v4")
	assert_object(l).is_not_null()
	var letters: int = 0
	for ch: String in l.full:
		if Blip.is_letter(ch):
			letters += 1
	var want: int = int(ceil(float(letters) / 3.0))
	assert_int(l.letters).is_equal(letters)
	assert_int(Blip.played.size()).is_equal(want)  # one letter typed every 2 ticks: 3 letters >= 100 ms, never under the gap
	for v: String in Blip.played:
		assert_str(v).is_equal("v_kid")
	assert_object(l.get_node_or_null(^"Blip")).is_not_null()


func test_row_off_is_silent() -> void:
	F2Tunables.set_value(Blip.F2_ROW, false)
	await _type_line("town_v4")
	assert_int(Blip.played.size()).is_equal(0)


func test_wasteland_lines_merge() -> void:
	assert_bool(StoryLines.EXTRA.has("res://data/story/wasteland.json")).is_true()
	assert_str(StoryLines.who("town_v4")).is_equal("villager")


func test_the_band_grows_a_word_at_a_time() -> void:
	assert_int(StoryLines.word_end("Pip won't graze", 1)).is_equal(3)
	assert_int(StoryLines.word_end("Pip won't graze", 3)).is_equal(3)
	assert_int(StoryLines.word_end("Pip won't graze", 4)).is_equal(3)
	assert_int(StoryLines.word_end("Pip won't graze", 5)).is_equal(9)
	assert_int(StoryLines.word_end("Pip won't graze", 99)).is_equal(15)
	assert_bool(StoryLines.band_by_word()).is_true()
	F2Tunables.set_value(StoryLines.F2_BAND, false)
	assert_bool(StoryLines.band_by_word()).is_false()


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
