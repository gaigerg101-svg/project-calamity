extends GdUnitTestSuite
## Run 37 lane E (lead 04:10, reserve item 2): the Snow's ambient life (game/world/life/snow_life.gd).
##   * moths: 2-4 per light, circling it within ~20 px, whole pixels, 1-2 px;
##   * crows: a flock drifts high ahead of him on the trail and scatters (and leaves) when he comes near;
##   * footprints: stamped as he runs on snow, fill in and are gone in ~4 s, never on ice, none in the air;
##   * the F2 row turns it all off; the cost of the logic is far under 0.3 ms a tick.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	SnowLife.register_f2()
	F2Tunables.set_value(SnowLife.ROW, true)  # the row ships ON since Run 41 (explicit here so the test reads the same)
	HeroHud.enabled = false


func after_test() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _host() -> Node2D:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.invulnerable = true
	return _hero.get_parent() as Node2D


func _life(scene: String) -> SnowLife:
	var host: Node2D = _host()
	var l: SnowLife = SnowLife.build(host, null, scene)
	assert_object(l).is_not_null()
	l.hero_ref = _hero
	_made.append(l)
	return l


func test_two_to_four_moths_circle_a_lantern_close_to_its_lamp_on_whole_pixels() -> void:
	var host: Node2D = _host()
	var lamp: Node2D = Node2D.new()
	lamp.position = Vector2(300.0, FLOOR_Y)
	lamp.add_to_group(&"snow_lantern")
	host.add_child(lamp)
	_made.append(lamp)
	var l: SnowLife = SnowLife.build(host, null, "trail")
	l.hero_ref = _hero
	_made.append(l)
	await _wait(5)
	assert_int(l.moths.sources.size()).is_equal(1)
	var src: Dictionary = l.moths.sources.values()[0] as Dictionary
	var n: int = (src["moths"] as Array).size()
	assert_bool(n >= 2 and n <= 4).override_failure_message("%d moths at one lantern" % n).is_true()
	var centre: Vector2 = src["pos"] as Vector2
	assert_vector(centre).is_equal(Vector2(300.0, FLOOR_Y - SnowLife.LAMP_UP_PX))
	var far: float = 0.0
	var seen_near: bool = false
	for tk: int in range(0, 600, 3):
		for m: Dictionary in (src["moths"] as Array):
			var p: Vector2 = SnowLife.Moths.moth_at(centre, m, tk)
			assert_float(p.x).is_equal(roundf(p.x))
			assert_float(p.y).is_equal(roundf(p.y))
			far = maxf(far, p.distance_to(centre))
			if p.distance_to(centre) < 9.0:
				seen_near = true
	assert_float(far).override_failure_message("a moth wandered %.0f px from its lamp" % far).is_less(26.0)
	assert_bool(seen_near).is_true()
	await _wait(20)
	assert_int(l.moths.visible_moths).is_equal(n)


func test_a_flock_of_crows_drifts_high_ahead_and_scatters_and_leaves_when_he_comes_near() -> void:
	var l: SnowLife = _life("trail")
	_hero.global_position = Vector2(700.0, FLOOR_Y)
	await _wait(40)
	assert_bool(l.crows.birds.size() >= 2).override_failure_message("no flock appeared ahead of him").is_true()
	for b: Dictionary in l.crows.birds:
		assert_float((b["p"] as Vector2).y).override_failure_message("a crow below 100 px over the floor").is_less(FLOOR_Y - 100.0)
		assert_bool((b["state"] as StringName) == &"drift").is_true()
	var x_flock: float = (l.crows.birds[0]["p"] as Vector2).x
	_hero.global_position = Vector2(x_flock - 90.0, FLOOR_Y)
	_hero.velocity = Vector2.ZERO
	await _wait(40)
	var flee: int = 0
	for b2: Dictionary in l.crows.birds:
		if (b2["state"] as StringName) == &"flee":
			flee += 1
	assert_int(flee).override_failure_message("the flock did not scatter (%d of %d)" % [flee, l.crows.birds.size()]).is_equal(l.crows.birds.size())
	assert_int(l.crows.scattered).is_greater(0)
	await _wait(300)
	assert_int(l.crows.birds.size()).override_failure_message("scattered crows never left").is_equal(0)


func test_no_crows_outside_the_trail() -> void:
	var l: SnowLife = _life("ridge")
	_hero.global_position = Vector2(2000.0, FLOOR_Y)
	await _wait(40)
	assert_int(l.crows.birds.size()).is_equal(0)


func test_footprints_are_stamped_while_he_runs_on_snow_and_are_gone_in_four_seconds() -> void:
	var l: SnowLife = _life("test")
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(100)
	Input.action_release(&"move_right")
	assert_int(l.prints.stamped).override_failure_message("running 100 ticks stamped %d prints" % l.prints.stamped).is_greater(3)
	assert_bool(l.prints.marks.size() <= SnowLife.PRINT_MAX).is_true()
	for m: Dictionary in l.prints.marks:
		assert_float(float(m["y"])).is_equal(roundf(_hero.global_position.y))  # on the walk line
	await _wait(SnowLife.PRINT_LIFE_F + 30)
	assert_int(l.prints.marks.size()).override_failure_message("prints never filled in").is_equal(0)


func test_no_footprints_in_the_air() -> void:
	var l: SnowLife = _life("test")
	await _wait(20)
	_hero.global_position = Vector2(0.0, FLOOR_Y - 300.0)
	_hero.velocity = Vector2(150.0, 0.0)
	var before: int = l.prints.stamped
	await _wait(10)
	assert_int(l.prints.stamped).is_equal(before)


func test_the_f2_row_turns_all_of_it_off() -> void:
	F2Tunables.set_value(SnowLife.ROW, false)
	var host: Node2D = _host()
	var l: SnowLife = SnowLife.build(host, null, "trail")
	assert_object(l).is_null()


func test_the_logic_costs_far_under_a_third_of_a_millisecond_a_tick() -> void:
	var host: Node2D = _host()
	for i: int in 3:
		var lamp: Node2D = Node2D.new()
		lamp.position = Vector2(200.0 + 150.0 * float(i), FLOOR_Y)
		lamp.add_to_group(&"snow_lantern")
		host.add_child(lamp)
		_made.append(lamp)
	var l: SnowLife = SnowLife.build(host, null, "trail")
	l.hero_ref = _hero
	_made.append(l)
	_hero.global_position = Vector2(700.0, FLOOR_Y)
	await _wait(30)
	Input.action_press(&"move_right")
	var t0: int = Time.get_ticks_usec()
	for _i: int in 120:
		l.moths._physics_process(0.016)
		l.crows._physics_process(0.016)
		l.prints._physics_process(0.016)
	var per: float = float(Time.get_ticks_usec() - t0) / 120.0
	assert_float(per).override_failure_message("three nodes' logic took %.0f us a tick" % per).is_less(300.0)


func test_the_row_ships_on() -> void:
	assert_bool(SnowLife.DEFAULT_ON).is_true()  # Run 41: ON by default
