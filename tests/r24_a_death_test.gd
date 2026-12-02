extends GdUnitTestSuite
## Run 24 lane A, item 2: a death in a chain room reads well. He falls where he died (his death drawing), stays down (no respawn at the last
## safe ground, no control), the screen goes to ink by ordered dither inside 1.1 s (alpha 0 / 255 only), holds until lane B's restart
## brings the room back (Chain.restart_after_s, 1.5 s), then opens in a few whole steps. Outside the chain nothing changes (the respawn).

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	DeathFall.plays = 0
	DeathFall.blinks = 0
	Trials.active = false
	Trials.chain = false


func after_test() -> void:
	if DeathFall.current != null and is_instance_valid(DeathFall.current):
		DeathFall.current.queue_free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Trials.active = false
	Trials.chain = false
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _kill(h: Hero) -> void:
	h.hp = 1
	h._hurt_safe_until = 0
	h.hurt_iframes = false
	assert_bool(h.take_hit(5, h.global_position + Vector2(-20.0, -10.0))).is_true()


func test_a_chain_death_falls_fades_and_waits_for_the_room() -> void:
	Trials.active = true
	Trials.chain = true
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 40.0), "crisp")  # in the air: he must come down
	var h: Hero = _hero
	for _i: int in 4:
		await get_tree().physics_frame
	var died: Array[int] = [0]
	var cb: Callable = func(_p: Vector2) -> void: died[0] += 1
	Events.hero_died.connect(cb)
	_kill(h)
	Events.hero_died.disconnect(cb)
	var x0: float = h.global_position.x
	var states: Dictionary = {}
	for _i: int in 80:
		await get_tree().physics_frame
		states[String(h.state)] = int(states.get(String(h.state), 0)) + 1
	var d: DeathFall = DeathFall.current
	print("R24A death: died %d, plays %d, black at %d, states %s, x %.1f -> %.1f, on floor %s, level %d, mode %s" % [died[0], DeathFall.plays, DeathFall.black_at_f, str(states), x0, h.global_position.x, str(h.is_on_floor()), d.level if d != null else -1, d.mode if d != null else &"-"])
	assert_int(died[0]).is_equal(1)
	assert_int(DeathFall.plays).is_equal(1)
	assert_bool(h.death_hold).is_true()
	assert_dict(states).override_failure_message("he got up or respawned: %s" % str(states)).is_equal({"hurt": 80})
	assert_bool(h.is_on_floor()).override_failure_message("he died in the air and did not come down").is_true()
	assert_float(absf(h.global_position.x - x0)).is_less_equal(8.0)
	assert_int(DeathFall.black_at_f).is_between(1, 66)
	assert_object(d).is_not_null()
	assert_int(d.level).is_equal(16)
	# lane B's restart: the room scene goes, a new one with a new hero comes in
	MoveKit.drop(h)
	await get_tree().physics_frame
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var levels: Array[int] = []
	for _i: int in 30:
		await get_tree().physics_frame
		if is_instance_valid(d):
			levels.append(d.level)
	print("R24A death: open levels %s, opened at %d" % [str(levels), DeathFall.opened_at_f])
	assert_bool(is_instance_valid(d)).override_failure_message("the ink never went").is_false()
	assert_int(DeathFall.opened_at_f).is_greater(0)
	assert_bool(_hero.death_hold).is_false()


func test_a_second_death_in_the_window_does_not_stack() -> void:
	Trials.active = true
	Trials.chain = true
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	_kill(_hero)
	await get_tree().physics_frame
	_hero.state = &"idle"  # whatever puts him on his feet, a second blow in the window
	_kill(_hero)
	assert_int(DeathFall.plays).is_equal(1)


## Run 24 A3 fix 1 (the playthrough probe: the room never came back, he lay there 8001 ticks): at most DEATH_HOLD_MAX_F ticks down, then the
## old respawn, and the ink opens by itself.
func test_he_is_never_stuck_down_when_no_restart_comes() -> void:
	Trials.active = true
	Trials.chain = true
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for _i: int in 4:
		await get_tree().physics_frame
	_kill(_hero)
	var down: int = 0
	for _i: int in 330:
		await get_tree().physics_frame
		down += int(_hero.state == &"hurt")
	print("R24A death: no restart: down %d ticks, state %s, ink %s" % [down, String(_hero.state), str(DeathFall.current != null and is_instance_valid(DeathFall.current))])
	assert_int(down).is_less_equal(Hero.DEATH_HOLD_MAX_F + 2)
	assert_str(String(_hero.state)).is_not_equal("hurt")
	assert_bool(_hero.death_hold).is_false()
	assert_bool(DeathFall.current != null and is_instance_valid(DeathFall.current)).override_failure_message("the ink never opened").is_false()


func test_the_dither_is_whole_pixels() -> void:
	for k: int in 17:
		var img: Image = DeathFall.tile(k).get_image()
		var ink: int = 0
		for y: int in 4:
			for x: int in 4:
				var a: float = img.get_pixel(x, y).a
				assert_bool(a == 0.0 or a == 1.0).is_true()
				ink += int(a == 1.0)
		assert_int(ink).is_equal(k)


func test_outside_the_chain_he_respawns_as_before() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for _i: int in 4:
		await get_tree().physics_frame
	_kill(_hero)
	for _i: int in 30:
		await get_tree().physics_frame
	assert_int(DeathFall.plays).is_equal(0)
	assert_bool(_hero.death_hold).is_false()
	assert_str(String(_hero.state)).is_not_equal("hurt")


## Run 24 A3 fix 3 (the probe: 41 pit respawns in the Cistern, each a 200-260 px jump in plain sight): a pit in a room inks the screen
## just before the respawn moves him (black 2 ticks before the freeze ends) and opens once he is back; the respawn time is unchanged.
func test_a_pit_respawn_happens_under_ink() -> void:
	Trials.active = true
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for _i: int in 6:
		await get_tree().physics_frame
	var safe: Vector2 = _hero.last_safe_pos
	_hero.global_position = Vector2(220.0, MoveKit.FLOOR_Y + 400.0)  # down a pit, past kill_y
	_hero.kill_y = MoveKit.FLOOR_Y + 200.0
	var moved_at: int = -1
	var level_at_move: int = -1
	var levels: Array[int] = []
	for t: int in 60:
		await get_tree().physics_frame
		var d: DeathFall = DeathFall.current
		levels.append(d.level if d != null and is_instance_valid(d) else 0)
		if moved_at < 0 and _hero.global_position.distance_to(safe) < 4.0:
			moved_at = t
			level_at_move = levels[-1]
	print("R24A blink: blinks %d, moved back at %d under level %d, levels %s" % [DeathFall.blinks, moved_at, level_at_move, str(levels)])
	assert_int(DeathFall.blinks).is_equal(1)
	assert_int(moved_at).is_greater(0)
	assert_int(level_at_move).override_failure_message("the jump back was seen").is_equal(16)
	assert_int(levels[-1]).override_failure_message("the ink never opened").is_equal(0)
	assert_bool(DeathFall.current != null and is_instance_valid(DeathFall.current)).is_false()


func test_no_blink_outside_the_rooms() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for _i: int in 6:
		await get_tree().physics_frame
	_hero.kill_y = MoveKit.FLOOR_Y + 200.0
	_hero.global_position = Vector2(220.0, MoveKit.FLOOR_Y + 400.0)
	for _i: int in 30:
		await get_tree().physics_frame
	assert_int(DeathFall.blinks).is_equal(0)
