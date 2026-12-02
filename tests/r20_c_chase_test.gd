extends GdUnitTestSuite
## Run 20 lane C, R2 (GG: "phase 2 to 3 should be a cutscene where both run to the right, then the fall"; the edge and drag was
## "too harsh"): the drawn chase (game/story/chase_shot.gd).
##   * on its own it plays its 6 shots, ends by itself in 8-13 s, and the camera only ever shows 1x or the authored 2x;
##   * it is animated: its bound (8 drawings) and leap play, his run cycle plays; no drawing is held over 12 ticks;
##   * it bounds AWAY from him: it is always ahead of him (never drawn over him), and it leaps before the walkway's end;
##   * in the room: the edge blow's beat starts it on the same tick and ends in the Fall; with F2 THE CHASE off, the old drag plays.

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.enabled = false
	CinemaShot.seen.clear()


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
	CinemaShot.seen.clear()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _key(s: Sprite2D) -> String:
	return "%s|%s|%s" % [s.texture.resource_path if s.texture != null else "", str(s.region_rect), str(s.visible)]


func test_it_plays_six_animated_shots_and_ends_by_itself() -> void:
	var s: ChaseShot = ChaseShot.play(get_tree())
	assert_object(s).is_not_null()
	var fin: Array[bool] = [false]
	s.finished.connect(func() -> void: fin[0] = true)
	var smashes: Dictionary = {}
	var bound: Dictionary = {}
	var leap: Dictionary = {}
	var run: Dictionary = {}
	var shots: Dictionary = {}
	var ahead_fail: int = 0
	var past_end: int = 0
	var n: int = 0
	while not fin[0] and n < 900:
		await _wait(1)
		n += 1
		if s.done:
			break
		smashes[s.smash] = true
		shots[s.shot] = true
		if s.desire.visible and s.desire.texture != null:
			if s.desire.texture.resource_path.ends_with("desire_bound.png"):
				bound[s.desire.region_rect.position.x] = true
			elif s.desire.texture.resource_path.ends_with("desire_leap.png"):
				leap[s.desire.region_rect.position.x] = true
		if s.hero.texture != null and s.hero.texture.resource_path.ends_with("/run.png"):
			run[s.hero.region_rect.position.x] = true
		if s.shot >= 1 and s.dx - s.hx < 40.0:
			ahead_fail += 1
		if s.d_mode == &"bound" and s.dx > s.end_x:
			past_end += 1
	assert_bool(fin[0]).override_failure_message("the chase never ended (%d ticks)" % n).is_true()
	assert_int(n).override_failure_message("%d ticks" % n).is_between(480, 780)
	assert_int(shots.size()).is_equal(6)
	assert_bool(smashes.keys().all(func(v: Variant) -> bool: return int(v) == 1 or int(v) == 2)).is_true()
	assert_int(bound.size()).override_failure_message("only %d bound drawings played" % bound.size()).is_equal(8)
	assert_int(leap.size()).override_failure_message("only %d leap drawings played" % leap.size()).is_greater_equal(4)
	assert_int(run.size()).override_failure_message("his run cycle: %d drawings" % run.size()).is_greater_equal(8)
	assert_int(ahead_fail).override_failure_message("it was not ahead of him on %d ticks" % ahead_fail).is_equal(0)
	assert_int(past_end).override_failure_message("it ran past the walkway's end on %d ticks" % past_end).is_equal(0)
	assert_bool(ChaseShot.leaping).override_failure_message("the leap never came (the quiet section waits for it)").is_true()


func test_no_drawing_is_held_over_12_ticks() -> void:
	var s: ChaseShot = ChaseShot.play(get_tree())
	var last_d: String = ""
	var last_h: String = ""
	var hold_d: int = 0
	var hold_h: int = 0
	var worst_d: int = 0
	var worst_h: int = 0
	var n: int = 0
	while n < 900:
		await _wait(1)
		n += 1
		if s.done:
			break
		var kd: String = _key(s.desire) + _key(s.desire_hurt)
		var kh: String = _key(s.hero)
		hold_d = hold_d + 1 if kd == last_d else 1
		hold_h = hold_h + 1 if kh == last_h else 1
		last_d = kd
		last_h = kh
		if s.waiting == 0:  # a cut's beat wait keeps the shot moving; it is counted too
			pass
		worst_d = maxi(worst_d, hold_d)
		worst_h = maxi(worst_h, hold_h)
	assert_int(worst_d).override_failure_message("its drawing held %d ticks" % worst_d).is_less_equal(12)
	assert_int(worst_h).override_failure_message("his drawing held %d ticks" % worst_h).is_less_equal(12)


func test_the_frame_is_whole_pixel_and_its_layers_are_all_inside_the_frame_node() -> void:
	var s: ChaseShot = ChaseShot.play(get_tree())
	await _wait(80)
	assert_bool(s.desire.get_parent() == s.stage).is_true()
	assert_bool(s.hero.get_parent() == s.stage).is_true()
	assert_bool(s.stage.get_parent() == s.frame).is_true()
	for i: int in 300:
		await _wait(1)
		if s.done:
			break
		assert_float(s.stage.position.x).is_equal(roundf(s.stage.position.x))
		assert_float(s.desire.position.x).is_equal(roundf(s.desire.position.x))
		assert_float(s.hero.position.y).is_equal(roundf(s.hero.position.y))


func test_skipping_lands_on_the_leap_and_finishes() -> void:
	var s: ChaseShot = ChaseShot.play(get_tree())
	await _wait(30)
	s.skip()
	assert_bool(s.done).is_true()
	assert_bool(ChaseShot.leaping).is_true()
	assert_bool(ChaseShot.running).is_false()


func _room_at_the_edge() -> void:
	Beats.headless_on = true
	Beats.clear()
	FinaleRoom.start_checkpoint = 2
	FinaleRoom.skip_beats = true
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(30)
	FinaleRoom.skip_beats = false
	Beats.set(&"_seen", {} as Dictionary[StringName, bool])


func test_in_the_room_the_edge_blow_starts_the_chase_and_it_ends_in_the_fall() -> void:
	await _room_at_the_edge()
	_room.call(&"_start_t2")
	await _wait(2)
	assert_str(String(_room.stage)).is_equal("t2")
	assert_bool(ChaseShot.running).override_failure_message("no chase on the edge blow").is_true()
	var n: int = 0
	while String(_room.stage) != "fall" and n < 1500:
		await _wait(1)
		n += 1
	assert_str(String(_room.stage)).override_failure_message("still %s after %d ticks" % [_room.stage, n]).is_equal("fall")
	assert_int(n).is_less(1300)
	assert_int(FinaleScenes.of(_room).grab_t).override_failure_message("the old grab ran under the chase").is_equal(-1)


## Run 21 (RETIRE_LIST R21-3): test_with_the_chase_off_the_old_drag_plays retired with the row (GG 13 Nov: "too harsh").
