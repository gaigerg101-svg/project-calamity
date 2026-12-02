extends GdUnitTestSuite
## Run 13 lane C: the Beats API and its nine rules (docs/design/BEATS.md).


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	Beats.reset_for_test()
	Beats.headless_on = true
	Beats.persist = false


func after_test() -> void:
	Beats.reset_for_test()
	Beats.headless_on = false
	Beats.book = BeatBook.load_all()
	F2Tunables.end_test()


func _stinger(id: StringName, steps: Array, extra: Dictionary = {}) -> void:
	var d: Dictionary = {"id": id, "kind": "stinger", "label": String(id), "cooldown": 300, "steps": steps}
	d.merge(extra, true)
	Beats.book[id] = d


func _scene(id: StringName, steps: Array, extra: Dictionary = {}) -> void:
	var d: Dictionary = {"id": id, "kind": "scene", "label": String(id), "cooldown": 300, "steps": steps}
	d.merge(extra, true)
	Beats.book[id] = d


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_every_authored_beat_obeys_the_rules() -> void:
	Beats.book = BeatBook.load_all()
	assert_int(Beats.book.size()).is_greater_equal(10)
	var bad: PackedStringArray = PackedStringArray()
	for id: StringName in Beats.book.keys():
		bad.append_array(BeatBook.problems(String(id), Beats.book[id]))
	assert_str("\n".join(bad)).is_equal("")


func test_contract_finale_ids_exist() -> void:
	Beats.book = BeatBook.load_all()
	for id: StringName in [&"finale_intro", &"finale_t1", &"finale_t2", &"finale_clash", &"finale_lightning", &"finale_freeze", &"finale_kill", &"finale_spare", &"opening_push", &"opening_catch"]:
		assert_bool(Beats.book.has(id)).override_failure_message("missing " + String(id)).is_true()


func test_the_validator_refuses_what_the_rules_forbid() -> void:
	var cases: Array[Dictionary] = [
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "zoom", "to": 1.5}]},
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "smash", "target": "hero", "factor": 1.5}, {"op": "unsmash"}]},
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "freeze", "f": 13}]},
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "slow", "scale": 0.0, "f": 5}]},
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "wait", "f": 13}]},
		{"kind": "stinger", "label": "x", "cooldown": 0, "steps": []},
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "flash", "colour": "gold", "f": 2}]},
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "flash", "colour": "white", "f": 4}]},
		{"kind": "scene", "label": "x", "cooldown": 100, "steps": [{"op": "control", "on": false}]},
		{"kind": "stinger", "label": "x", "cooldown": 100, "steps": [{"op": "smash", "target": "hero"}]},
	]
	for c: Dictionary in cases:
		assert_int(BeatBook.problems("case", c).size()).override_failure_message(str(c)).is_greater(0)


func test_finished_fires_and_the_same_steps_give_the_same_trace() -> void:
	_stinger(&"a", [{"op": "wait", "f": 3}, {"op": "shake", "px": 2, "f": 2}, {"op": "wait", "f": 3}])
	var got: Array = []
	var on_end: Callable = func(id: StringName, skipped: bool) -> void: got.append([id, skipped])
	Beats.finished.connect(on_end)
	assert_bool(Beats.play(&"a")).is_true()
	assert_bool(Beats.is_playing()).is_true()
	await _ticks(10)
	assert_bool(Beats.is_playing()).is_false()
	assert_array(got).is_equal([[&"a", false]])
	var first: Array[String] = Beats.trace.duplicate()
	Beats.reset_for_test()
	Beats.play(&"a")
	await _ticks(10)
	assert_array(Beats.trace).is_equal(first)
	Beats.finished.disconnect(on_end)


func test_rule_2_cooldown_and_gap() -> void:
	_stinger(&"a", [{"op": "wait", "f": 2}])
	_stinger(&"b", [{"op": "wait", "f": 2}])
	assert_bool(Beats.play(&"a")).is_true()
	assert_bool(Beats.play(&"b")).is_false()
	assert_str(Beats.log.back()["result"]).is_equal("busy")
	await _ticks(4)
	assert_bool(Beats.play(&"b")).is_false()
	assert_str(Beats.log.back()["result"]).is_equal("gap")
	await _ticks(Beats.GAP_F + 2)
	assert_bool(Beats.play(&"b")).is_true()
	await _ticks(Beats.GAP_F + 8)
	assert_bool(Beats.play(&"b")).is_false()
	assert_str(Beats.log.back()["result"]).is_equal("cooldown")


func test_rule_2_a_stinger_leads_into_a_scene() -> void:
	_stinger(&"a", [{"op": "wait", "f": 2}], {"leads_into": ["s"]})
	_scene(&"s", [{"op": "wait", "f": 2}])
	assert_bool(Beats.play(&"a")).is_true()
	assert_bool(Beats.play(&"s")).is_true()  # lands the stinger, starts the scene
	await _ticks(4)


func test_spam_gets_at_most_one_beat_per_gap() -> void:
	_stinger(&"a", [{"op": "wait", "f": 1}], {"cooldown": 1})
	var played: int = 0
	for i: int in 600:
		if Beats.play(&"a"):
			played += 1
		await get_tree().physics_frame
	assert_int(played).is_less_equal(600 / Beats.GAP_F + 1)


func test_rule_5_skip_lands_on_the_final_state() -> void:
	_scene(&"s", [{"op": "letterbox", "px": 30, "in_f": 10}, {"op": "wait", "f": 200}, {"op": "slow", "scale": 0.5, "f": 100}, {"op": "letterbox", "px": 0, "in_f": 10}, {"op": "wait", "f": 200}])
	var got: Array = []
	var on_end: Callable = func(id: StringName, skipped: bool) -> void: got.append([id, skipped])
	Beats.finished.connect(on_end)
	assert_bool(Beats.play(&"s")).is_true()
	await _ticks(5)
	assert_int(Beats.overlay.bars_px).is_greater(0)
	Beats.skip()
	assert_bool(Beats.is_playing()).is_false()
	assert_int(Beats.overlay.bars_px).is_equal(0)
	assert_float(Engine.time_scale).is_equal(1.0)
	assert_array(got).is_equal([[&"s", true]])
	Beats.finished.disconnect(on_end)


func test_rule_5_jump_skips_a_scene_not_a_stinger() -> void:
	_scene(&"s", [{"op": "wait", "f": 200}])
	assert_bool(Beats.play(&"s")).is_true()
	await _ticks(Beats.SKIP_GUARD_F + 2)
	Input.action_press(&"jump")
	await _ticks(SkipHold.HOLD_F + 2)  # Run 33 S: a scene skips only when Jump is held 0.6 s
	Input.action_release(&"jump")
	assert_bool(Beats.is_playing()).is_false()
	Beats.reset_for_test()
	_stinger(&"a", [{"op": "wait", "f": 12}])
	assert_bool(Beats.play(&"a")).is_true()
	await _ticks(2)
	Input.action_press(&"jump")
	await _ticks(2)
	Input.action_release(&"jump")
	assert_bool(Beats.is_playing()).is_true()


func test_rule_6_slow_never_reaches_zero_and_a_tick_stays_a_60th() -> void:
	_stinger(&"a", [{"op": "slow", "scale": 0.25, "f": 6}])
	assert_bool(Beats.play(&"a")).is_true()
	assert_float(Engine.time_scale).is_greater(0.0)
	assert_float(Engine.time_scale).is_equal(0.25)
	assert_int(Engine.physics_ticks_per_second).is_equal(15)
	assert_float(Engine.time_scale / float(Engine.physics_ticks_per_second)).is_equal_approx(1.0 / 60.0, 0.000001)
	await _ticks(8)
	assert_float(Engine.time_scale).is_equal(1.0)
	assert_int(Engine.physics_ticks_per_second).is_equal(60)


func test_rule_8_no_scene_while_a_hostile_hit_is_live() -> void:
	_scene(&"s", [{"op": "wait", "f": 2}])
	_scene(&"end", [{"op": "wait", "f": 2}], {"ends_fight": true})
	var root: Node = Node.new()
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent.add_child(root)
	var h: Hitbox = Hitbox.new()
	h.team = &"enemy"
	h.active = true
	root.add_child(h)
	if get_tree().current_scene == null:
		print("r13c: no current scene in this runner; rule 8 checked through hostile_under")
		assert_bool(Beats._hostile_under(root)).is_true()
	else:
		assert_str(Beats.refusal(&"s")).is_equal("hostile")
		assert_str(Beats.refusal(&"end")).is_equal("")
	h.active = false
	assert_bool(Beats._hostile_under(root)).is_false()
	root.free()


func test_rule_9_the_master_and_per_beat_switches() -> void:
	_stinger(&"a", [{"op": "wait", "f": 1}])
	F2Tunables.add_toggle("BEATS", Beats.MASTER_ROW, "BEATS", "", true)
	F2Tunables.add_toggle("BEATS", Beats.row_of(&"a"), "A", "", true)
	F2Tunables.set_value(Beats.MASTER_ROW, false)
	assert_str(Beats.refusal(&"a")).is_equal("off")
	F2Tunables.set_value(Beats.MASTER_ROW, true)
	F2Tunables.set_value(Beats.row_of(&"a"), false)
	assert_str(Beats.refusal(&"a")).is_equal("off")
	F2Tunables.set_value(Beats.row_of(&"a"), true)
	assert_str(Beats.refusal(&"a")).is_equal("")


func test_a_scene_seen_before_plays_short_or_not_at_all() -> void:
	_scene(&"s", [{"op": "wait", "f": 2}, {"op": "wait", "f": 2}], {"later": "short", "short": [{"op": "wait", "f": 1}], "cooldown": 1})
	_scene(&"n", [{"op": "wait", "f": 1}], {"later": "none", "cooldown": 1})
	assert_bool(Beats.play(&"s")).is_true()
	await _ticks(6)
	await _ticks(Beats.GAP_F + 2)
	assert_bool(Beats.play(&"s")).is_true()
	assert_int(Beats._steps.size()).is_equal(1)
	await _ticks(3)
	await _ticks(Beats.GAP_F + 2)
	assert_bool(Beats.play(&"n")).is_true()
	await _ticks(3)
	await _ticks(Beats.GAP_F + 2)
	assert_str(Beats.refusal(&"n")).is_equal("seen")


func test_refused_off_in_headless_and_old_tapes() -> void:
	_stinger(&"a", [])
	Beats.headless_on = false
	assert_str(Beats.refusal(&"a")).is_equal("off_here")
	assert_bool(Beats.play(&"a")).is_false()


func test_pan_moves_in_whole_pixels_and_eases() -> void:
	var cam: PixelCamera = PixelCamera.new()
	cam.room_rect = Rect2(-4000, -2000, 8000, 4000)
	add_child(cam)
	await _ticks(1)
	cam.beat_pan(Vector2i(600, 0), 60)
	var xs: Array[float] = []
	for i: int in 60:
		cam._beat_tick()
		cam.snap_now()
		xs.append(cam.global_position.x)
	var first_step: float = xs[1] - xs[0]
	var mid_step: float = xs[31] - xs[30]
	for x: float in xs:
		assert_float(x - floorf(x)).is_equal(0.0)
	assert_float(xs[59]).is_equal(600.0)
	assert_bool(first_step < mid_step).is_true()
	cam.queue_free()


func test_pixel_guard_allows_the_smash_and_fails_anything_else() -> void:
	assert_str(PixelGuard.zoom_problem(Vector2.ONE, false, false)).is_equal("")
	assert_str(PixelGuard.zoom_problem(Vector2.ONE, true, true)).is_equal("")  # the smash, in a beat
	assert_str(PixelGuard.zoom_problem(Vector2.ONE, true, false)).is_not_equal("")  # the smash with no beat
	assert_str(PixelGuard.zoom_problem(Vector2(2, 2), false, true)).is_not_equal("")  # the camera never zooms, even in a beat
	assert_str(PixelGuard.zoom_problem(Vector2(1.5, 1.5), false, false)).is_not_equal("")


func test_the_smash_is_on_or_off_at_once_and_ends_with_the_beat() -> void:
	_stinger(&"a", [{"op": "smash", "target": [0, 0]}, {"op": "wait", "f": 3}, {"op": "unsmash"}])
	assert_bool(Beats.play(&"a")).is_true()
	await _ticks(1)
	var origin: Vector2i = Beats.overlay.smash_origin
	assert_int(origin.x).is_between(0, 320)
	await _ticks(4)
	assert_bool(Beats.overlay.smash_on).is_false()


# ------------------------------------------------------------------ every way out of a slow step puts both engine values back (lead's condition)
func _assert_normal_time(way: String) -> void:
	assert_float(Engine.time_scale).override_failure_message(way + ": time_scale").is_equal(1.0)
	assert_int(Engine.physics_ticks_per_second).override_failure_message(way + ": physics rate").is_equal(60)


func _start_slow(kind_scene: bool = true) -> void:
	var steps: Array = [{"op": "slow", "scale": 0.5, "f": 600}, {"op": "wait", "f": 600}]
	if kind_scene:
		_scene(&"slow", steps)
	else:
		_stinger(&"slow", [{"op": "slow", "scale": 0.5, "f": 4}])
	assert_bool(Beats.play(&"slow")).is_true()
	assert_float(Engine.time_scale).is_equal(0.5)
	assert_int(Engine.physics_ticks_per_second).is_equal(30)


func test_exit_finish_restores_time() -> void:
	_start_slow(false)
	await _ticks(7)
	assert_bool(Beats.is_playing()).is_false()
	_assert_normal_time("finish")


func test_exit_skip_restores_time() -> void:
	_start_slow()
	await _ticks(2)
	Beats.skip()
	_assert_normal_time("skip")


func test_exit_scene_change_restores_time() -> void:
	var a: Node = Node.new()
	var b: Node = Node.new()
	get_tree().root.add_child(a)
	get_tree().root.add_child(b)
	var was: Node = get_tree().current_scene
	get_tree().current_scene = a
	await _ticks(2)
	_start_slow()
	get_tree().current_scene = b
	await _ticks(2)
	assert_bool(Beats.is_playing()).is_false()
	_assert_normal_time("scene change")
	get_tree().current_scene = was
	a.free()
	b.free()


func test_exit_death_restores_time() -> void:
	_start_slow()
	Events.hero_died.emit(Vector2.ZERO)
	assert_bool(Beats.is_playing()).is_false()
	_assert_normal_time("death")


func test_exit_quit_to_menu_from_a_paused_tree_restores_time() -> void:
	var a: Node = Node.new()
	var b: Node = Node.new()
	get_tree().root.add_child(a)
	get_tree().root.add_child(b)
	var was: Node = get_tree().current_scene
	get_tree().current_scene = a
	await _ticks(2)
	_start_slow()
	get_tree().paused = true
	await _ticks(2)
	_assert_normal_time("paused menu")  # the menu runs at normal speed
	assert_bool(Beats.is_playing()).is_true()  # and the beat is held where it was
	get_tree().current_scene = b  # the menu changes room while the tree is paused
	await _ticks(2)
	get_tree().paused = false
	assert_bool(Beats.is_playing()).is_false()
	await _ticks(2)
	_assert_normal_time("quit to menu")
	get_tree().current_scene = was
	a.free()
	b.free()


func test_exit_unpausing_resumes_the_slow() -> void:
	_start_slow()
	get_tree().paused = true
	await _ticks(2)
	get_tree().paused = false
	await _ticks(2)
	assert_float(Engine.time_scale).is_equal(0.5)
	Beats.skip()
	_assert_normal_time("after a pause")


func test_exit_quitting_the_game_restores_time() -> void:
	_start_slow()
	Beats._exit_tree()
	_assert_normal_time("quit")


func test_exit_master_switch_off_restores_time() -> void:
	_start_slow()
	F2Tunables.add_toggle("BEATS", Beats.MASTER_ROW, "BEATS", "", true)
	F2Tunables.set_value(Beats.MASTER_ROW, false)
	await _ticks(2)
	assert_bool(Beats.is_playing()).is_false()
	_assert_normal_time("master off")


# ------------------------------------------------------------------ music cues
func test_music_cues_are_silent_unless_the_switch_is_on() -> void:
	Music.reset_for_test()
	Music.cue(&"swell_1")
	assert_array(Music.cue_log).contains([&"swell_1"])
	Music.step(10.0)
	assert_float(Music.cue_level()).is_equal(0.0)
	F2Tunables.add_toggle("MUSIC", Music.PLACEHOLDER_ROW, "PLACEHOLDER", "", false)
	F2Tunables.set_value(Music.PLACEHOLDER_ROW, true)
	Music.cue(&"swell_1")
	Music.step(10.0)
	assert_float(Music.cue_level()).is_equal(1.0)
	Music.cue(&"cut")
	Music.step(0.1)
	assert_float(Music.cue_level()).is_equal(0.0)
	Music.reset_for_test()


func test_all_contract_music_cues_exist() -> void:
	var cues: Dictionary = Music.cue_data().get("cues", {})
	for id: String in ["p1_calm", "swell_1", "fall_theme", "cut", "sting"]:
		assert_bool(cues.has(id)).override_failure_message(id).is_true()


# ------------------------------------------------------------------ the camera
class _Target:
	extends CharacterBody2D
	var facing: int = 1
	var state: StringName = &"air"
	var move_state: StringName = &""
	var flying: bool = false
	var gliding: bool = false
	var fall_frame: Variant = null
	var share: float = 0.0
	func sprint_share() -> float:
		return share


func _cam_and_target() -> Array:
	var t: _Target = _Target.new()
	add_child(t)
	var cam: PixelCamera = PixelCamera.new()
	cam.room_rect = Rect2(-8000, -8000, 16000, 16000)
	add_child(cam)
	cam.target_path = cam.get_path_to(t)
	await _ticks(1)
	cam.reset()
	return [cam, t]


func test_look_ahead_grows_with_the_sprint() -> void:
	var pair: Array = await _cam_and_target()
	var cam: PixelCamera = pair[0]
	var t: _Target = pair[1]
	t.velocity = Vector2(300, 0)
	await _ticks(80)
	var plain: int = cam.look_px
	t.share = 1.0
	await _ticks(80)
	assert_int(plain).is_equal(cam.look_ahead_px)
	assert_int(cam.look_px).is_equal(cam.look_ahead_px + cam.sprint_lead_px)
	cam.free()
	t.free()


func test_the_tall_window_holds_on_a_wall_and_not_in_a_plain_jump() -> void:
	var pair: Array = await _cam_and_target()
	var cam: PixelCamera = pair[0]
	var t: _Target = pair[1]
	var y0: float = cam.global_position.y
	t.global_position.y -= 100.0  # past the normal 64 px window, inside the tall one
	t.move_state = &"wall_slide"
	await _ticks(30)
	assert_float(cam.global_position.y).is_equal(y0)
	t.move_state = &""
	await _ticks(30)
	assert_bool(cam.global_position.y < y0).is_true()
	cam.free()
	t.free()


func test_the_fall_frame_stays_still() -> void:
	var pair: Array = await _cam_and_target()
	var cam: PixelCamera = pair[0]
	var t: _Target = pair[1]
	cam.room_rect = Rect2(0, 0, 640, 360)
	t.fall_frame = Node.new()
	var seen: Array[Vector2] = []
	for i: int in 30:
		t.global_position += Vector2(9, -7)
		await _ticks(1)
		seen.append(cam.global_position)
	for p: Vector2 in seen:
		assert_vector(p).is_equal(Vector2(320, 180))
	(t.fall_frame as Node).free()
	cam.free()
	t.free()


func test_the_shake_rules() -> void:
	var cam: PixelCamera = PixelCamera.new()
	add_child(cam)
	await _ticks(1)
	assert_bool(cam.shake_request(1, 8)).is_false()  # small: never
	assert_bool(cam.shake_request(3, 8)).is_true()
	assert_bool(cam.shake_request(3, 8)).is_false()  # same size, too soon
	assert_bool(cam.shake_request(4, 8)).is_true()  # bigger goes through
	await _ticks(PixelCamera.SHAKE_GAP_F + 1)
	assert_bool(cam.shake_request(3, 8)).is_true()
	cam.free()


func test_mashing_never_keeps_the_screen_shaking() -> void:
	var cam: PixelCamera = PixelCamera.new()
	add_child(cam)
	await _ticks(1)
	var went: int = 0
	for i: int in 240:
		if cam.shake_request(2, 4):
			went += 1
		await get_tree().physics_frame
	assert_int(went).is_less_equal(240 / PixelCamera.SHAKE_GAP_F + 1)
	cam.free()


# ------------------------------------------------------------------ last wave
func test_the_weather_dies_away_in_eighths_and_a_new_room_brings_it_back() -> void:
	_stinger(&"w", [{"op": "weather", "to": 0.0, "f": 8}])
	assert_bool(Beats.play(&"w")).is_true()
	var seen: Array[float] = []
	for i: int in 10:
		await get_tree().physics_frame
		seen.append(Beats.weather_level)
	assert_float(seen.back()).is_equal(0.0)
	for v: float in seen:
		assert_float(v * 8.0).is_equal(roundf(v * 8.0))
	Beats.weather_level = 0.0
	var a: Node = Node.new()
	get_tree().root.add_child(a)
	var was: Node = get_tree().current_scene
	get_tree().current_scene = a
	await _ticks(2)
	assert_float(Beats.weather_level).is_equal(1.0)
	get_tree().current_scene = was
	a.free()


func test_the_follow_step_moves_the_camera_after_its_target_in_whole_pixels() -> void:
	var cam: PixelCamera = PixelCamera.new()
	cam.room_rect = Rect2(-8000, -8000, 16000, 16000)
	add_child(cam)
	cam.make_current()
	await _ticks(1)
	var used: PixelCamera = Beats._camera()
	assert_object(used).is_not_null()
	var shot: Node2D = Node2D.new()
	add_child(shot)
	shot.global_position = Vector2(used.base_pos() + Vector2i(300, 0))
	_scene(&"f", [{"op": "follow", "target": "shot", "f": 40}, {"op": "wait", "f": 40}], {"soft": true})
	assert_bool(Beats.play(&"f", {"shot": shot})).is_true()
	var xs: Array[int] = [Beats._follow_pos.x]
	for i: int in 40:
		await get_tree().physics_frame
		xs.append(Beats._follow_pos.x)
	for i: int in range(1, xs.size()):
		assert_int(absi(xs[i] - xs[i - 1])).is_less_equal(Beats.FOLLOW_STEP_PX)
	assert_int(xs.back()).is_equal(roundi(shot.global_position.x))
	Beats.skip()
	shot.free()
	cam.free()
