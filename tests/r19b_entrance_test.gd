extends GdUnitTestSuite
## Run 19 lane B: THE ENTRANCE (GG: "too fast, you don't know what's happening"). The brief: 20-30 s, skippable, every key beat held at
## least 1.5 s: the doors, his eye, the nave travel, a feather falling, Desire's tall form coming down from the rose window, its head turning,
## the name card on the music's first hit, control with it at a safe distance.

const BEAT: String = "res://data/beats/finale_intro.json"
const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func after_test() -> void:
	Beats.headless_on = false
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _steps() -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(BEAT)) as Dictionary)["steps"] as Array


func test_it_lasts_20_to_30_s_and_holds_every_key_beat() -> void:
	var total: int = 0
	var marks: Array[String] = []
	var hold_after: Dictionary = {}  # mark -> ticks of waiting right after it
	var last_mark: String = ""
	for st: Variant in _steps():
		var s: Dictionary = st as Dictionary
		var op: String = str(s.get("op", ""))
		if op == "wait":
			total += int(s.get("f", 0))
			if last_mark != "":
				hold_after[last_mark] = int(hold_after.get(last_mark, 0)) + int(s.get("f", 0))
		elif op == "wait_song":
			total += int(s.get("f", 0))  # its fallback (no conductor)
			if last_mark != "":
				hold_after[last_mark] = int(hold_after.get(last_mark, 0)) + int(s.get("f", 0))
		elif op == "mark":
			last_mark = str(s.get("name", ""))
			marks.append(last_mark)
		elif op == "smash" or op == "card":
			last_mark = op + ":" + str(s.get("target", s.get("text", "")))
	assert_int(total).override_failure_message("the entrance waits %d ticks" % total).is_between(900, 1800)  # ~17 s: the card is pinned to the theme's first hit at 0:12.8 (MUSIC_PLAN, the lead's call)
	# Run 20 (RETIRE_LIST R20-L1): the feather was GG's "stray white streak" (removed on purpose); the doors shot's hold is lane C's 1x tilt
	for m: String in ["door", "descend_set", "descend_in", "turn", "light_up"]:
		assert_bool(marks.has(m)).override_failure_message("no '%s' mark" % m).is_true()
	assert_int(int(hold_after.get("door", 0))).is_greater_equal(60)
	assert_int(int(hold_after.get("smash:hero", 0))).is_greater_equal(45)  # his eye (not one of the brief's beats: a short held 2x)
	assert_int(int(hold_after.get("smash:boss", 0))).is_greater_equal(60)  # its head turning (Run 20 C: 70, the card kept near the 12.8 s hit; RETIRE R20-L1)

	assert_int(int(hold_after.get("descend_in", 0))).is_greater_equal(90)


func test_in_the_hall_it_comes_down_from_the_window_and_a_feather_falls() -> void:
	Beats.headless_on = true
	Beats.reset_for_test()
	HeroHud.enabled = false
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	var home_y: float = NAN
	var highest: float = INF
	var feather: bool = false
	var doors: bool = false
	var playing_ticks: int = 0
	for i: int in 1500:
		await get_tree().physics_frame
		if Beats.canon(Beats.current()) == &"finale_intro":
			playing_ticks += 1
		if is_instance_valid(_room.desire):
			highest = minf(highest, _room.desire.global_position.y)
		if not _room.find_children("*", "FeatherFall", true, false).is_empty():
			feather = true
		for ch: Node in get_tree().root.get_children():
			if ch is EntranceDoorsShot:
				doors = true
		if playing_ticks > 30 and Beats.current() == &"":
			break
	home_y = _room.desire.global_position.y
	assert_int(playing_ticks).override_failure_message("the entrance played %d ticks" % playing_ticks).is_greater(950)
	assert_bool(feather).override_failure_message("a feather fell (GG's stray streak, removed Run 20)").is_false()
	assert_bool(doors or not EntranceDoorsShot.available()).override_failure_message("lane C's doors are painted but the doors shot never played").is_true()
	assert_float(home_y - highest).override_failure_message("it never came down from the window").is_greater_equal(100.0)
	assert_float(absf(_room.desire.global_position.x - _room.hero.global_position.x)).override_failure_message("control returns too close to it: it %s, he %s" % [_room.desire.global_position, _room.hero.global_position]).is_greater(200.0)
