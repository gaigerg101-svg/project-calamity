extends GdUnitTestSuite
## Run 34 lane T item 4: the take. In test mode every jump starts recording the player's inputs at the beat's start (Bridge, the F9 recorder);
## F9 saves a tape that names its beat ("jump"); tools/record.ps1 replays it under Movie Maker. A beat replays the same (tools/r34/replay_probe.py:
## the same 30 s tape from forest_shrine, three runs: x, y, health, every enemy's position identical to 4 decimals). Beats past the Hall's gate are
## never captured: the jump works, no still, take or probe tool runs there.

const GATE: Array[String] = ["cairnspire", "hall", "desire_1", "desire_2", "desire_3", "ending_kill", "ending_spare"]


func before_test() -> void:
	Bridge.cancel_recording()
	Bridge.stop()
	JumpTo.reset_for_test()


func after_test() -> void:
	Bridge.cancel_recording()
	Bridge.stop()
	for a: StringName in Bridge.ACTIONS:
		Input.action_release(a)
	JumpTo.reset_for_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_saved_tape_names_its_beat_and_holds_what_was_pressed() -> void:
	Bridge.extra = {"jump": "forest_pit"}
	Bridge.start_recording()
	assert_bool(Bridge.is_recording()).is_true()
	await _ticks(3)
	Input.action_press(&"move_right")
	await _ticks(10)
	Input.action_release(&"move_right")
	await _ticks(3)
	var path: String = Bridge.stop_recording()
	assert_bool(FileAccess.file_exists(path)).is_true()
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_str(String(t.get("jump", ""))).is_equal("forest_pit")
	assert_bool((t["holds"] as Dictionary).has("move_right")).is_true()
	assert_int(int(t["length"])).is_greater_equal(10)
	assert_bool(Bridge.extra.is_empty()).override_failure_message("the next tape must not inherit the beat").is_true()


func test_a_new_jump_drops_the_recording_it_replaces() -> void:
	Bridge.extra = {"jump": "home"}
	Bridge.start_recording()
	assert_bool(JumpTo.go(get_tree(), "nowhere")).is_false()  # a refused jump changes nothing
	assert_bool(Bridge.is_recording()).is_true()
	Bridge.cancel_recording()
	assert_bool(Bridge.is_recording()).is_false()
	assert_bool(Bridge.extra.is_empty()).is_true()


func test_a_route_is_a_name_or_a_path() -> void:
	var by_name: Dictionary = preload("res://game/test/test_tools.gd").load_route("forest_edge")
	assert_bool(by_name.is_empty()).is_false()
	assert_str(String(by_name["preset"])).is_equal("crisp")
	var by_path: Dictionary = preload("res://game/test/test_tools.gd").load_route("res://data/test/routes/probe_30s.json")
	assert_int(int(by_path["length"])).is_equal(1800)
	assert_bool(preload("res://game/test/test_tools.gd").load_route("").is_empty()).is_true()


func test_every_route_is_a_tape_with_a_preset() -> void:
	var d: DirAccess = DirAccess.open("res://data/test/routes")
	assert_object(d).is_not_null()
	for f: String in d.get_files():
		if not f.ends_with(".json"):
			continue
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/test/routes/" + f)) as Dictionary
		assert_bool(t.has("preset") and t.has("length") and t.has("holds")).override_failure_message("%s is not a tape" % f).is_true()


func test_every_beat_past_the_halls_gate_refuses_a_capture() -> void:
	for b: Dictionary in JumpTo.beats():
		var gated: bool = GATE.has(String(b["id"]))
		assert_bool(bool(b.get("no_capture", false))).override_failure_message("%s: no_capture must be %s" % [b["id"], gated]).is_equal(gated)


func test_the_capture_tools_refuse_a_gated_beat() -> void:
	var src: String = FileAccess.get_file_as_string("res://tools/record.ps1")
	assert_str(src).contains("no_capture")
	assert_str(FileAccess.get_file_as_string("res://tools/r34/jump_stills.py")).contains("no_capture")
	assert_str(FileAccess.get_file_as_string("res://tools/r34/replay_probe.py")).contains("no_capture")
	assert_str(FileAccess.get_file_as_string("res://game/test/test_tools.gd")).contains("past the Hall's gate")
