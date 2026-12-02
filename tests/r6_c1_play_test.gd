extends GdUnitTestSuite
## Run 06 C1: the dash modes (Dash / Blink / Hook / Ram) and the six accessories, measured on the real hero with injected input.
## Everything runs with the old effects (the umbra blink sheets, the hook latch spark, path_storm, relic_ram_shock): lane B's sheets come later.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r10b_warp", false)  # Run 10 B: WARP NEW OFF: this suite pins the Run 06 blink (hold still at the end); the new look: tests/r10_b_test.gd
	HeroHud.enabled = false
	Finisher.log.clear()


func after_test() -> void:
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"attack_a", &"attack_b"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	return _hero


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _press_dash() -> void:
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	await _wait(1)
	Input.action_release(&"dash")


# ------------------------------------------------------------------ dash modes
func test_the_plain_dash_is_unchanged() -> void:
	_arena()
	await _wait(3)
	await _press_dash()
	assert_str(String(_hero.dash_modes.mode)).is_equal("dash")
	await _wait(12)
	assert_float(_hero.global_position.x).is_between(90.0, 135.0)  # about 2 bodies; Run 32: pins the 8-frame dash (14f99fc8a, GG 18 Nov)


func test_blink_jumps_through_an_enemy_and_holds_still() -> void:
	_arena()
	Loadout.set_value("dash_mode", &"blink")
	var enemy: StaticBody2D = MoveKit.box(_hero.get_parent(), Rect2(40, FLOOR_Y - 48, 16, 48), Actor.L_ENEMY)
	await _wait(3)
	await _press_dash()
	var dm: DashModes = _hero.dash_modes
	assert_str(String(dm.mode)).is_equal("blink")
	assert_float(dm.blinked_px).override_failure_message("jumped %.0f px" % dm.blinked_px).is_equal(DashModes.BLINK_PX)
	assert_float(_hero.global_position.x).override_failure_message("x %.1f, an enemy at 40-56 stood in the way" % _hero.global_position.x).is_greater(enemy.position.x + 56.0)
	assert_float(_hero.global_position.x).is_between(90.0, 100.0)
	assert_str(String(_hero.state)).is_equal("dash")
	assert_bool(_hero.invulnerable).override_failure_message("a blink has the dash's i-frames").is_true()
	var x_after: float = _hero.global_position.x
	await _wait(3)
	assert_float(absf(_hero.global_position.x - x_after)).override_failure_message("he slid %.1f px after the jump" % absf(_hero.global_position.x - x_after)).is_less(1.0)
	await _wait(8)
	assert_str(String(_hero.state)).override_failure_message("the blink ends fast, state %s" % _hero.state).is_not_equal("dash")


func test_blink_stops_short_of_a_wall() -> void:
	_arena()
	Loadout.set_value("dash_mode", &"blink")
	MoveKit.box(_hero.get_parent(), Rect2(60, FLOOR_Y - 200, 20, 200))
	await _wait(3)
	await _press_dash()
	assert_float(_hero.dash_modes.blinked_px).override_failure_message("jumped %.0f px into a wall at 60" % _hero.dash_modes.blinked_px).is_between(30.0, 56.0)
	assert_float(_hero.global_position.x).is_less(60.0)


func test_veil_of_the_hollow_gives_the_blink_with_no_mode_chosen() -> void:
	_arena()
	Loadout.set_value("accessory:0", &"veil_hollow")
	await _wait(3)
	await _press_dash()
	assert_str(String(_hero.dash_modes.mode)).is_equal("blink")
	assert_float(_hero.dash_modes.blinked_px).is_greater(60.0)


func test_a_locked_mode_is_a_plain_dash_and_test_mode_opens_it() -> void:
	_arena()
	Loadout.set_value("dash_mode", &"hook")
	var ring: Node2D = Node2D.new()
	ring.add_to_group(Grapple.RING_GROUP)
	ring.position = Vector2(150.0, FLOOR_Y - 28.0)
	_hero.get_parent().add_child(ring)
	await _wait(3)
	await _press_dash()
	assert_str(String(_hero.dash_modes.mode)).override_failure_message("Hook without the Leviathan Line").is_equal("dash")


func test_hook_yanks_him_to_the_nearest_ring_in_front() -> void:
	_arena()
	Loadout.set_value("test_mode", true)
	Loadout.set_value("dash_mode", &"hook")
	var far: Node2D = Node2D.new()
	far.add_to_group(Grapple.RING_GROUP)
	far.position = Vector2(210.0, FLOOR_Y - 28.0)
	var near: Node2D = Node2D.new()
	near.add_to_group(Grapple.RING_GROUP)
	near.position = Vector2(140.0, FLOOR_Y - 60.0)
	var behind: Node2D = Node2D.new()
	behind.add_to_group(Grapple.RING_GROUP)
	behind.position = Vector2(-70.0, FLOOR_Y - 28.0)
	for r: Node2D in [far, near, behind]:
		_hero.get_parent().add_child(r)
	await _wait(3)
	await _press_dash()
	var dm: DashModes = _hero.dash_modes
	assert_str(String(dm.mode)).is_equal("hook")
	assert_object(dm.hook_target).override_failure_message("no target picked").is_same(near)
	assert_str(String(dm.hook_kind)).is_equal("ring")
	var worst: float = 0.0
	var arrived: float = -1.0
	var trace: PackedStringArray = []
	for i: int in 24:
		await _wait(1)
		worst = maxf(worst, _hero.velocity.length())
		trace.append("%s%s(%.0f,%.0f)" % [String(_hero.state).substr(0, 1), "d" if dm._done_f >= 0 else "", _hero.global_position.x, _hero.global_position.y])
		if arrived < 0.0 and dm._done_f >= 0:
			arrived = (_hero.global_position + DashModes.CHEST).distance_to(near.global_position)
	assert_float(arrived).override_failure_message("never arrived: %s" % " ".join(trace)).is_greater_equal(0.0)
	assert_float(arrived).override_failure_message("arrived %.1f px from the ring: %s" % [arrived, " ".join(trace)]).is_less(14.0)
	assert_float(worst).override_failure_message("the yank peaked at %.0f px/s" % worst).is_between(600.0, 900.0)
	assert_str(String(_hero.state)).is_not_equal("dash")


func test_hook_stops_next_to_an_enemy_not_inside_it() -> void:
	_arena()
	Loadout.set_value("test_mode", true)
	Loadout.set_value("dash_mode", &"hook")
	var dummy: StrawDummy = StrawDummy.new()
	dummy.position = Vector2(150.0, FLOOR_Y)
	_hero.get_parent().add_child(dummy)
	await _wait(3)
	await _press_dash()
	assert_str(String(_hero.dash_modes.hook_kind)).is_equal("body")
	await _wait(26)
	assert_float(absf(_hero.global_position.x - dummy.global_position.x)).override_failure_message("ended %.1f px from the dummy" % absf(_hero.global_position.x - dummy.global_position.x)).is_between(14.0, 60.0)


func test_hook_with_no_target_is_a_plain_dash() -> void:
	_arena()
	Loadout.set_value("test_mode", true)
	Loadout.set_value("dash_mode", &"hook")
	await _wait(3)
	await _press_dash()
	assert_str(String(_hero.dash_modes.mode)).is_equal("dash")
	await _wait(12)
	assert_float(_hero.global_position.x).is_greater(100.0)


func test_ram_mode_rams_without_the_relic() -> void:
	_arena()
	assert_bool(_hero.rampart.enabled()).is_false()
	Loadout.set_value("test_mode", true)
	Loadout.set_value("dash_mode", &"ram")
	assert_bool(_hero.rampart.enabled()).is_true()
	await _wait(3)
	await _press_dash()
	await _wait(2)
	assert_bool(_hero.ram_iframes).override_failure_message("a Ram dash is invulnerable for the whole dash").is_true()
	# locked: no test mode, no relic
	Loadout.set_value("test_mode", false)
	assert_bool(_hero.rampart.enabled()).is_false()


# ------------------------------------------------------------------ accessories
func _run_speed(with_greaves: bool) -> float:
	_arena()
	if with_greaves:
		Loadout.set_value("accessory:0", &"ember_greaves")
	await _wait(4)
	Input.action_press(&"move_right")
	var top: float = 0.0
	for i: int in 50:
		await _wait(1)
		top = maxf(top, _hero.velocity.x)
	Input.action_release(&"move_right")
	MoveKit.drop(_hero)
	_hero = null
	Loadout.set_value("accessory:0", &"")
	return top


func test_ember_greaves_add_12_percent_to_the_run() -> void:
	AccessoryFx.register_f2()
	F2Tunables.set_value(&"r9b_greaves", false)  # Run 09 B3: the new greaves are +20% (r9_b3_greaves_test); this pins the Run 06 row OFF
	var base: float = await _run_speed(false)
	var fast: float = await _run_speed(true)
	assert_float(fast / base).override_failure_message("run %.1f -> %.1f px/s" % [base, fast]).is_between(1.11, 1.13)


func test_seraph_wings_give_the_double_jump_and_the_glide() -> void:
	_arena()
	assert_bool(_hero.has_double_jump).is_false()
	assert_bool(_hero.relics.has(&"wings")).is_false()
	Loadout.set_value("accessory:1", &"seraph_wings")
	assert_bool(_hero.has_double_jump).is_true()
	assert_bool(_hero.relics.has(&"wings")).is_true()
	_hero.refresh_air_dash()
	await _wait(3)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(20)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_int(_hero.double_jumps_total).override_failure_message("no wing flap in the air").is_equal(1)
	Loadout.set_value("accessory:1", &"")
	assert_bool(_hero.has_double_jump).is_false()


func test_storm_choker_a_perfect_parry_releases_a_clap_that_hurts_near_bodies() -> void:
	_arena()
	Loadout.set_value("accessory:1", &"storm_choker")
	var near: StrawDummy = StrawDummy.new()
	near.position = Vector2(50.0, FLOOR_Y)
	var far: StrawDummy = StrawDummy.new()
	far.position = Vector2(400.0, FLOOR_Y)
	_hero.get_parent().add_child(near)
	_hero.get_parent().add_child(far)
	await _wait(3)
	var fx: AccessoryEffects = _hero.get_node("AccessoryEffects") as AccessoryEffects
	var hp_near: int = near.health.hp
	var hp_far: int = far.health.hp
	Events.parried.emit(null, null, false)
	assert_int(fx.claps).override_failure_message("a late parry must not clap").is_equal(0)
	Events.parried.emit(null, null, true)
	assert_int(fx.claps).is_equal(1)
	assert_int(near.health.hp).override_failure_message("the near body took nothing").is_less(hp_near)
	assert_int(far.health.hp).is_equal(hp_far)
	Loadout.set_value("accessory:1", &"")
	Events.parried.emit(null, null, true)
	assert_int(fx.claps).override_failure_message("without the choker there is no clap").is_equal(1)


func test_grave_lantern_a_hard_landing_is_a_shock_a_soft_one_is_not() -> void:
	_arena()
	Loadout.set_value("accessory:0", &"grave_lantern")
	var near: StrawDummy = StrawDummy.new()
	near.position = Vector2(40.0, FLOOR_Y)
	_hero.get_parent().add_child(near)
	await _wait(3)
	var fx: AccessoryEffects = _hero.get_node("AccessoryEffects") as AccessoryEffects
	var hp: int = near.health.hp
	Events.hero_landed.emit(_hero.global_position, 300.0)
	assert_int(fx.quakes).is_equal(0)
	Events.hero_landed.emit(_hero.global_position, 620.0)
	assert_int(fx.quakes).is_equal(1)
	assert_int(near.health.hp).is_less(hp)
	Loadout.set_value("accessory:0", &"")
	Events.hero_landed.emit(_hero.global_position, 620.0)
	assert_int(fx.quakes).is_equal(1)


func test_hook_tells_the_dash_look_the_real_latch_point() -> void:
	_arena()
	Loadout.set_value("test_mode", true)
	Loadout.set_value("dash_mode", &"hook")
	var ring: Node2D = Node2D.new()
	ring.add_to_group(Grapple.RING_GROUP)
	ring.position = Vector2(140.0, FLOOR_Y - 60.0)
	_hero.get_parent().add_child(ring)
	await _wait(3)
	assert_bool(_hero.trail.look.hook_target.is_finite()).override_failure_message("the look has a latch point before any dash").is_false()
	await _press_dash()
	assert_str(String(_hero.dash_modes.mode)).is_equal("hook")
	assert_vector(_hero.trail.look.hook_target).override_failure_message("the look latches somewhere else than the ring").is_equal_approx(ring.global_position, Vector2(0.5, 0.5))


func test_hook_tells_the_dash_look_the_chest_of_an_enemy() -> void:
	_arena()
	Loadout.set_value("test_mode", true)
	Loadout.set_value("dash_mode", &"hook")
	var dummy: StrawDummy = StrawDummy.new()
	dummy.position = Vector2(150.0, FLOOR_Y)
	_hero.get_parent().add_child(dummy)
	await _wait(3)
	await _press_dash()
	assert_str(String(_hero.dash_modes.hook_kind)).is_equal("body")
	assert_vector(_hero.trail.look.hook_target).is_equal_approx(dummy.global_position + DashModes.BODY_CHEST, Vector2(0.5, 0.5))


func test_a_dash_without_a_target_gives_the_look_its_default_back() -> void:
	_arena()
	Loadout.set_value("test_mode", true)
	Loadout.set_value("dash_mode", &"hook")
	var ring: Node2D = Node2D.new()
	ring.add_to_group(Grapple.RING_GROUP)
	ring.position = Vector2(140.0, FLOOR_Y - 60.0)
	_hero.get_parent().add_child(ring)
	await _wait(3)
	await _press_dash()
	assert_bool(_hero.trail.look.hook_target.is_finite()).is_true()
	ring.queue_free()
	Input.action_release(&"move_right")
	await _wait(60)
	await _press_dash()
	assert_str(String(_hero.dash_modes.mode)).is_equal("dash")  # no target: a plain dash
	assert_bool(_hero.trail.look.hook_target.is_finite()).override_failure_message("the old latch point stayed").is_false()
