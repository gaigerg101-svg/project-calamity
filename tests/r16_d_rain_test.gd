extends GdUnitTestSuite
## Run 16 lane D (GG: "the rain is uniform vertical lines"): FallRain, the rain of the opening fall and the finale. Three depth layers, every
## drop its own length and speed, a wind slant, streaks that bend with his fall, splashes on floors; seeded, so a tape sees the same rain.


var _weather_was: float = 1.0


## Session 4 (the lead's full gate on Build 3: "the layered rain was not drawn", though it passes alone): the sky draws rain x Beats.weather_level,
## and in the gate's one long process an earlier suite can leave that level under 1 (a beat that lets the rain die away) or leave a beat holding.
## This suite now starts from the weather a new room has, and puts back what it found.
func before_test() -> void:
	F2Tunables.clear_for_test()
	FallRain.register_f2()
	_weather_was = Beats.weather_level
	Beats.reset_for_test()
	_stop_weather_fade()
	Beats.weather_level = 1.0


## Run 51 Q (the Run 50 gate flake "the layered rain was not drawn", passes alone): Beats.reset_for_test() does not stop a weather FADE an earlier suite
## began (a beat's "rain dies away": Beats._weather(to, f)); its _tick_weather goes on lerping weather_level toward 0 every tick for f ticks and
## overrides the 1.0 set here, so the sky drew a thinned rain. Stop any fade in progress (the room's own reset does the same: _weather_n = 0).
static func _stop_weather_fade() -> void:
	Beats._weather_n = 0
	Beats._weather_i = 0


func after_test() -> void:
	Beats.weather_level = _weather_was
	F2Tunables.end_test()


func _layer_stats(r: FallRain, li: int) -> Dictionary:
	var lens: Array[int] = []
	var vs: Array[float] = []
	for i: int in r.count():
		if r.layer[i] == li:
			lens.append(r.len_px[i])
			vs.append(r.v_share[i])
	return {"n": lens.size(), "len_min": lens.min(), "len_max": lens.max(), "v_min": vs.min(), "v_max": vs.max()}


func test_three_depth_layers_far_is_short_dim_slow_and_many_near_is_long_pale_fast_and_few() -> void:
	var r: FallRain = FallRain.new()
	var far: Dictionary = _layer_stats(r, 0)
	var mid: Dictionary = _layer_stats(r, 1)
	var near: Dictionary = _layer_stats(r, 2)
	assert_int(int(far["n"])).is_greater(int(mid["n"]))
	assert_int(int(mid["n"])).is_greater(int(near["n"]))
	assert_int(int(far["len_max"])).is_less(int(mid["len_min"]))
	assert_int(int(mid["len_max"])).is_less(int(near["len_min"]))
	assert_float(float(far["v_max"])).is_less(float(mid["v_min"]))
	assert_float(float(mid["v_max"])).is_less(float(near["v_min"]))
	for d: Dictionary in [far, mid, near]:  # not uniform inside a layer either
		assert_int(int(d["len_max"])).is_greater(int(d["len_min"]))
		assert_float(float(d["v_max"])).is_greater(float(d["v_min"]))
	var c: Array[Color] = [FallRain.LAYERS[0]["col"], FallRain.LAYERS[1]["col"], FallRain.LAYERS[2]["col"]]
	assert_float(c[0].v).is_less(c[1].v)
	assert_float(c[1].v).is_less(c[2].v)
	for col: Color in c:  # the dull end of the palette: nothing as bright as him or an attack
		assert_float(col.s).is_less(0.4)
		assert_float(col.v).is_less(0.85)


func test_it_is_seeded_the_same_rain_every_time() -> void:
	var a: FallRain = FallRain.new()
	var b: FallRain = FallRain.new()
	for i: int in 40:
		a.step(false, 12, 0.3, 0, Vector2.ZERO, null)
		b.step(false, 12, 0.3, 0, Vector2.ZERO, null)
	assert_array(Array(a.x)).is_equal(Array(b.x))
	assert_array(Array(a.y)).is_equal(Array(b.y))


func test_the_wind_slants_it_and_the_row_sets_how_far() -> void:
	var r: FallRain = FallRain.new()
	F2Tunables.set_value(FallRain.SLANT_ROW, -4.0)
	for i: int in 120:
		r.step(true, 12, 0.0, 0, Vector2.ZERO, null)
	assert_float(r.lean_fast).is_equal_approx(-0.4, 0.02)
	assert_int(r.bend_x(10, 11)).is_between(-5, -3)  # 10 px up the streak, 4 px over: a stepped slanted line
	F2Tunables.set_value(FallRain.SLANT_ROW, 0.0)
	for i2: int in 160:
		r.step(true, 12, 0.0, 0, Vector2.ZERO, null)
	assert_float(absf(r.lean_fast)).is_less(0.02)
	assert_int(r.bend_x(10, 11)).is_equal(0)
	r.step(true, 12, 0.0, 3, Vector2.ZERO, null)  # the Gale's tilt leans it too
	assert_float(r.lean_fast).is_greater(0.1)


func test_in_a_fall_the_streaks_bend_with_him() -> void:
	var r: FallRain = FallRain.new()
	F2Tunables.set_value(FallRain.SLANT_ROW, 0.0)
	for i: int in 100:
		r.step(false, 12, 0.3, 0, Vector2.ZERO, null)
	var len0: float = r.stretch
	assert_float(absf(r.lean_fast)).is_less(0.02)
	for i2: int in 6:  # he drifts right hard: the air passes him to the left
		r.step(false, 12, 0.3, 0, Vector2(220.0, 0.0), null)
	assert_float(r.lean_fast).is_less(-0.2)
	assert_float(absf(r.lean_slow)).override_failure_message("the tail turned as fast as the head: no bend").is_less(absf(r.lean_fast) * 0.75)
	assert_float(absf(r.lean_fast - r.lean_slow)).override_failure_message("a hook, not a bend").is_less_equal(0.31)
	assert_int(absi(r.bend_x(1, 16))).is_less_equal(1)
	var head_step: float = r.lean_fast
	var tail_x: int = r.bend_x(15, 16)
	assert_float(absf(float(tail_x))).override_failure_message("a straight line: the streak did not bend").is_less(absf(head_step * 15.0) - 0.5)
	for i3: int in 80:  # held: the whole streak leans
		r.step(false, 12, 0.3, 0, Vector2(220.0, 0.0), null)
	assert_float(r.lean_slow).is_equal_approx(r.lean_fast, 0.03)
	for i4: int in 40:  # a dive: longer streaks
		r.step(false, 12, 0.3, 0, Vector2(0.0, 300.0), null)
	assert_float(r.stretch).is_greater(len0 + 0.3)


func test_on_the_ground_a_drop_ends_at_the_floor_in_a_splash() -> void:
	var r: FallRain = FallRain.new()
	F2Tunables.set_value(FallRain.SLANT_ROW, 0.0)
	r.floor_y.fill(300)  # a floor across the screen (the room's ray casts fill this in play)
	for i: int in 90:
		r.step(true, 12, 0.0, 0, Vector2.ZERO, null)
	assert_int(r.splashed).override_failure_message("no drop splashed on the floor").is_greater(10)
	for i2: int in r.count():
		assert_float(r.y[i2]).override_failure_message("a drop fell through the floor").is_less(300.0)
	for s: Vector3i in r.splashes:
		assert_int(s.y).is_equal(300)
		assert_int(s.z).is_less(FallRain.SPLASH_F)
	assert_int(r.splashes.size()).is_less_equal(FallRain.MAX_SPLASH)
	var before: int = r.splashed
	F2Tunables.set_value(FallRain.SPLASH_ROW, false)
	for i3: int in 60:
		r.step(true, 12, 0.0, 0, Vector2.ZERO, null)
	assert_int(r.splashed).is_equal(before)
	assert_int(r.splashes.size()).is_equal(0)


func test_the_sky_draws_it_and_the_row_brings_the_old_rain_back() -> void:
	var sky: FallSky = FallSky.new()
	add_child(sky)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	assert_bool(FallRain.on()).is_true()
	assert_int(sky.rainfx.drawn).override_failure_message("the layered rain was not drawn").is_greater(150)
	var y0: float = sky.rainfx.y[0]
	sky.paused = true  # the awakening: the rain hangs in the air
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(sky.rainfx.y[0]).is_equal(y0)
	sky.paused = false
	F2Tunables.set_value(FallRain.ROW, false)
	sky.rainfx.drawn = 0
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(sky.rainfx.drawn).is_equal(0)
	sky.queue_free()


## Run 51 Q: the gate flake's mechanism, seen red without _stop_weather_fade in before_test: a fade left running by an earlier suite thins the rain.
func test_a_weather_fade_left_running_does_not_thin_the_rain() -> void:
	Beats._weather(0.0, 600)  # what an earlier suite's finale beat leaves behind (rain dies away over 10 s) ...
	Beats._weather_i = 590  # ... nearly run out when this suite starts: every tick now sets the level near 0
	before_test()
	var sky: FallSky = FallSky.new()
	add_child(sky)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	assert_float(Beats.weather_level).override_failure_message("a fade left running moved the weather to %.3f" % Beats.weather_level).is_equal(1.0)
	assert_int(sky.rainfx.drawn).override_failure_message("the layered rain was thinned: %d drops" % sky.rainfx.drawn).is_greater(150)
	sky.queue_free()
