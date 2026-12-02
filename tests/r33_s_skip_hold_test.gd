extends GdUnitTestSuite
## Run 33 S, class note 3: a cutscene skips only when the skip key is HELD 0.6 s (SkipHold.HOLD_F); a click never skips; a tap never skips;
## the fill mark counts while the key is held.

const ACTIONS: Array[StringName] = [&"jump", &"pause", &"ui_cancel", &"attack_a"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	Beats.reset_for_test()
	Beats.headless_on = true
	Beats.persist = false
	SkipHold.reset_for_test()
	_release_all()


func after_test() -> void:
	_release_all()
	Beats.reset_for_test()
	Beats.headless_on = false
	Beats.book = BeatBook.load_all()
	SkipHold.reset_for_test()
	F2Tunables.end_test()


func _release_all() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _scene() -> void:
	Beats.book[&"r33_s"] = {"id": &"r33_s", "kind": "scene", "label": "r33_s", "cooldown": 0, "steps": [{"op": "wait", "f": 400}]}


func test_hold_is_six_tenths_of_a_second() -> void:
	assert_int(SkipHold.HOLD_F).is_equal(36)


func test_a_scene_skips_only_on_a_held_skip_key() -> void:
	_scene()
	assert_bool(Beats.play(&"r33_s")).is_true()
	await _ticks(Beats.SKIP_GUARD_F + 2)
	Input.action_press(&"attack_a")  # a click held a whole second: never a skip
	await _ticks(60)
	Input.action_release(&"attack_a")
	assert_bool(Beats.is_playing()).override_failure_message("a click skipped the scene").is_true()
	Input.action_press(&"jump")  # a tap: never a skip
	await _ticks(3)
	Input.action_release(&"jump")
	await _ticks(2)
	assert_bool(Beats.is_playing()).override_failure_message("a tap skipped the scene").is_true()
	Input.action_press(&"jump")
	await _ticks(SkipHold.HOLD_F - 10)
	assert_bool(Beats.is_playing()).override_failure_message("skipped before 0.6 s").is_true()
	assert_int(SkipHold.last_n).override_failure_message("the fill mark does not count").is_greater(0)
	await _ticks(14)
	Input.action_release(&"jump")
	assert_bool(Beats.is_playing()).override_failure_message("a 0.6 s hold did not skip").is_false()


func test_a_drawn_shot_skips_on_hold_never_on_a_click() -> void:
	var s: CinemaShot = auto_free(CinemaShot.new()) as CinemaShot
	Input.action_press(&"attack_a")
	var any: bool = false
	for i: int in 90:
		any = any or s._skip_pressed()
	Input.action_release(&"attack_a")
	assert_bool(any).override_failure_message("a click skipped a drawn shot").is_false()
	s._skip_pressed()  # keys up: armed
	Input.action_press(&"ui_cancel")
	var at: int = -1
	for i: int in 90:
		if s._skip_pressed() and at < 0:
			at = i
	Input.action_release(&"ui_cancel")
	assert_int(at).override_failure_message("Esc held never skipped").is_equal(SkipHold.HOLD_F - 1)
