extends GdUnitTestSuite
## Run 16 lane C, the Fall (GG: "the third phase still falls a little too fast"; "more wind lines, and their length and number must follow how fast
## he is really falling"). The scroll is about 15% slower on an even step pattern that never limps; the wind lines are more and longer the faster he
## really falls (the world's scroll plus his own dive), fewer and shorter when he climbs.

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false


func after_test() -> void:
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load_fall() -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(20)


func test_faster_means_more_and_longer_wind_lines() -> void:
	var slow: float = 1.33  # on a foothold: the world's scroll alone
	var mid: float = 3.17  # the plain sink
	var fast: float = 6.0  # a dive
	assert_int(FallSky.wind_count(mid)).is_greater(FallSky.wind_count(slow))
	assert_int(FallSky.wind_count(fast)).is_greater(FallSky.wind_count(mid))
	assert_int(FallSky.wind_len(mid)).is_greater(FallSky.wind_len(slow))
	assert_int(FallSky.wind_len(fast)).is_greater(FallSky.wind_len(mid))
	assert_int(FallSky.wind_step(fast, 0)).is_greater(FallSky.wind_step(slow, 0))  # ... and quicker
	assert_int(FallSky.wind_count(fast)).is_greater_equal(FallSky.wind_count(slow) * 3)  # "more of them": a dive shows at least three times a drift's
	# never none while he falls, never more than the pool
	assert_int(FallSky.wind_count(0.0)).is_equal(FallSky.WIND_MIN)
	assert_int(FallSky.wind_count(99.0)).is_less_equal(FallSky.WIND_POOL)


func test_the_lines_on_screen_follow_his_real_fall_speed() -> void:
	await _load_fall()
	assert_bool(_room.sky.follow_fall).is_true()
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	_room.hero.set_physics_process(false)  # the test sets his speed inside the frame; the room reads it every tick
	_room.hero.velocity = Vector2.ZERO  # as on a foothold: only the world's scroll
	await _wait(60)
	var foot_v: float = _room.fall_speed_px_f()
	var foot_n: int = _room.sky.wind_drawn
	var foot_len: int = FallSky.wind_len(_room.sky.wind_v)
	assert_float(foot_v).is_between(1.2, 1.5)
	assert_float(_room.sky.wind_v).is_equal_approx(foot_v, 0.1)
	assert_int(foot_n).is_greater(0)
	_room.hero.velocity.y = 110.0  # the plain sink
	await _wait(60)
	var sink_n: int = _room.sky.wind_drawn
	var sink_len: int = FallSky.wind_len(_room.sky.wind_v)
	assert_int(sink_n).override_failure_message("the sink drew %d lines, the foothold %d" % [sink_n, foot_n]).is_greater(foot_n + 8)
	assert_int(sink_len).is_greater(foot_len + 8)
	_room.hero.velocity.y = 280.0  # a dive: the same world, but he is really falling faster
	await _wait(80)
	assert_int(_room.sky.wind_drawn).override_failure_message("a dive drew %d lines, the sink %d" % [_room.sky.wind_drawn, sink_n]).is_greater(sink_n + 8)
	assert_int(FallSky.wind_len(_room.sky.wind_v)).is_greater(sink_len + 8)
	# the count never jumps: it eases
	var last: int = _room.sky.wind_drawn
	var worst: int = 0
	_room.hero.velocity.y = -300.0  # a flare: he climbs against the fall
	for i: int in 120:
		await _wait(1)
		worst = maxi(worst, absi(_room.sky.wind_drawn - last))
		last = _room.sky.wind_drawn
	assert_int(worst).is_less_equal(2)
	assert_int(_room.sky.wind_drawn).is_less(sink_n)


func test_the_fall_scrolls_about_15_percent_slower_on_an_even_pattern() -> void:
	await _load_fall()
	var r: int = _room.field.rate_x60()
	assert_int(r).is_equal(80)  # 4/3 px a tick = 80 px a second (Run 14-15: 96)
	assert_float(1.0 - float(r) / 96.0).is_between(0.12, 0.2)
	# the step pattern repeats every 3 ticks, steps are 1 or 2 px, never 0 and never 3: steady to the eye
	var steps: Array[int] = []
	for t: int in 60:
		steps.append(FallDebrisField.step_px60(t, r))
	for t: int in range(3, 60):
		assert_int(steps[t]).is_equal(steps[t - 3])
		assert_int(steps[t]).is_between(1, 2)
	# the rate in tenths is untouched where no x60 is given (the lab's fall): 16 tenths is the same 1,2,1,2,2 as ever
	for t: int in 40:
		assert_int(FallDebrisField.step_px60(t, 96)).is_equal(FallDebrisField.step_px(t, 16))
	# and the field really moves that far
	var before: int = _room.field.scrolled
	await _wait(60)
	assert_int(_room.field.scrolled - before).is_between(78, 82)
