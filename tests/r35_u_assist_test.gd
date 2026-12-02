extends GdUnitTestSuite
## Run 35 lane U, item 6 (brief: "Assist settings, for family"; GG's defaults unchanged): three rows in Esc > Settings, labels only: DAMAGE TAKEN 100 / 50 / 0 %, GAME SPEED 100 / 80 %, AIM HELP OFF / ON.
## Each applies (R35Assist); the saved values are read only in live play, so a test opts in with force_live and an in-memory store and puts both back.

var _hero: Hero = null
var _nodes: Array[Node] = []


func before_test() -> void:
	GameSettings.reset_store(ConfigStore.new("", false))
	GameSettings.force_live = true
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()


func after_test() -> void:
	Engine.time_scale = 1.0
	GameSettings.force_live = false
	GameSettings.reset_store()
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	F2Tunables.end_test()


func test_a_the_defaults_are_gg_s_numbers() -> void:
	assert_float(GameSettings.damage_taken_mult()).is_equal(1.0)
	assert_float(GameSettings.game_speed()).is_equal(1.0)
	assert_bool(GameSettings.aim_help()).is_false()
	assert_float(Inventory.stat(&"damage_taken_mult", 1.0)).is_equal(1.0)  # no gear, no assist: untouched
	assert_float(R35Assist.speed()).is_equal(1.0)


func test_b_the_settings_page_has_the_three_rows_with_labels_only() -> void:
	var pm: PauseMenu = PauseMenu.new()
	add_child(pm)
	_nodes.append(pm)
	pm._go(&"settings")
	var by_id: Dictionary = {}
	for r: Dictionary in pm.rows():
		by_id[r["id"]] = r
	for id: StringName in [&"damage_taken", &"game_speed", &"aim_help"]:
		assert_bool(by_id.has(id)).override_failure_message("no row %s" % id).is_true()
		assert_str(String((by_id[id] as Dictionary)["desc"])).override_failure_message("%s has a line under it" % id).is_empty()
		assert_int(HintTable.word_count(String((by_id[id] as Dictionary)["label"]))).is_between(1, 2)
	assert_str(String((by_id[&"damage_taken"] as Dictionary)["value"])).is_equal("100%")
	assert_str(String((by_id[&"game_speed"] as Dictionary)["value"])).is_equal("100%")
	assert_str(String((by_id[&"aim_help"] as Dictionary)["value"])).is_equal("OFF")
	# the steps: 100 -> 50 -> 0 and 100 -> 80
	pm._go(&"settings", &"damage_taken")
	pm.step(1)
	assert_float(GameSettings.damage_taken_mult()).is_equal(1.0)  # up from 100 stays 100 (the arrows step the slider)
	pm.step(-1)
	assert_float(GameSettings.damage_taken_mult()).is_equal(0.5)
	pm.step(-1)
	assert_float(GameSettings.damage_taken_mult()).is_equal(0.0)
	pm._go(&"settings", &"game_speed")
	pm.step(-1)
	assert_float(GameSettings.game_speed()).is_equal_approx(0.8, 0.001)
	pm._go(&"settings", &"aim_help")
	pm.step(1)
	assert_bool(GameSettings.aim_help()).is_true()


func test_c_damage_taken_scales_every_hit_and_zero_keeps_the_bar_full() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	assert_int(_hero.armour_damage(4)).is_equal(4)  # 100 %
	GameSettings.set_value(&"damage_taken", 0.5)
	assert_float(Inventory.stat(&"damage_taken_mult", 1.0)).is_equal(0.5)
	assert_int(_hero.armour_damage(4)).is_equal(2)
	GameSettings.set_value(&"damage_taken", 0.0)
	assert_int(_hero.armour_damage(4)).is_equal(0)
	_hero.hp = maxi(1, _hero.max_hp - 3)  # a late parry's chip or a hazard bypasses armour_damage: the bar is put back
	R35Assist.keep_full(_hero)
	assert_int(_hero.hp).is_equal(_hero.max_hp)
	GameSettings.set_value(&"damage_taken", 1.0)
	_hero.hp = maxi(1, _hero.max_hp - 3)
	R35Assist.keep_full(_hero)
	assert_int(_hero.hp).is_equal(maxi(1, _hero.max_hp - 3))  # 100 %: nothing is given back


func test_d_game_speed_sets_the_engine_time_scale_in_live_play_only() -> void:
	GameSettings.set_value(&"game_speed", 0.8)
	assert_float(Engine.time_scale).is_equal_approx(0.8, 0.001)
	GameSettings.set_value(&"game_speed", 1.0)
	assert_float(Engine.time_scale).is_equal(1.0)
	GameSettings.force_live = false  # a test, a headless run or a tape: never slowed
	GameSettings.set_value(&"game_speed", 0.8)
	assert_float(Engine.time_scale).is_equal(1.0)


func _enemy(at: Vector2, dead: bool = false) -> Node2D:
	var e: Node2D = Node2D.new()
	e.add_to_group(&"enemies")
	e.set_meta(&"dead_flag", dead)
	get_tree().root.add_child(e)
	e.global_position = at
	_nodes.append(e)
	return e


func test_e_aim_help_bends_the_aim_a_little_toward_the_nearest_enemy_in_front() -> void:
	var origin: Vector2 = Vector2(100.0, 100.0)
	var level: Vector2 = Vector2.RIGHT
	assert_vector(R35Assist.bend(level, origin, get_tree())).is_equal(level)  # nothing there: unchanged
	var near: Node2D = _enemy(origin + Vector2(200.0, 0.0).rotated(deg_to_rad(20.0)) + Vector2(0.0, 16.0))  # ~20 degrees below the line, inside the cone
	var bent: Vector2 = R35Assist.bend(level, origin, get_tree())
	var turn: float = rad_to_deg(level.angle_to(bent))
	assert_float(turn).override_failure_message("turned %.1f degrees" % turn).is_between(9.0, 10.5)  # the pull cap (10), toward the enemy (below = positive y)
	near.global_position = origin + Vector2(200.0, 0.0).rotated(deg_to_rad(50.0)) + Vector2(0.0, 16.0)  # outside the 25 degree cone
	assert_vector(R35Assist.bend(level, origin, get_tree())).is_equal(level)
	near.global_position = origin + Vector2(600.0, 10.0)  # out of range
	assert_vector(R35Assist.bend(level, origin, get_tree())).is_equal(level)
	near.global_position = origin + Vector2(-200.0, 0.0)  # behind
	assert_vector(R35Assist.bend(level, origin, get_tree())).is_equal(level)


func test_f_the_sampler_bends_only_with_the_row_on() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.input.enabled = true
	var o: Vector2 = _hero.global_position + InputSampler.CHEST
	_enemy(o + Vector2(220.0, 70.0))  # about 17 degrees below level
	_hero.input.mouse_override = o + Vector2(200.0, 0.0)
	_hero.input.sample()  # the sampler learns the pointer
	_hero.input.mouse_override = o + Vector2(201.0, 0.0)  # and sees it MOVE: now the mouse aims
	_hero.input.sample()
	assert_bool(_hero.input.aim_analog).is_true()
	assert_float(_hero.input.aim.y).override_failure_message("aim bent with the row OFF: %s" % _hero.input.aim).is_equal_approx(0.0, 0.001)
	GameSettings.set_value(&"aim_help", true)
	_hero.input.mouse_override = o + Vector2(202.0, 0.0)
	_hero.input.sample()
	assert_float(_hero.input.aim.y).override_failure_message("aim not bent with the row ON: %s" % _hero.input.aim).is_greater(0.05)
