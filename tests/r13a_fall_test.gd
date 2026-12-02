extends GdUnitTestSuite
## Run 13 lane A: the fall system in its real test room (rooms/finale/fall_lab.tscn): the real hero, real physics, real input through the input seam.
## GG's rule: grapple, parry and shooting stay in the fall. Each verb is pressed and must do its job.

const LAB: String = "res://rooms/finale/fall_lab.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FallLab
var _hero: Hero
var _frame: FallFrame


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_frame = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The room with the hero placed in open air and nothing scrolling unless asked.
func _load(at: Vector2 = Vector2(320.0, 150.0), scroll: bool = false) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	_room = (load(LAB) as PackedScene).instantiate() as FallLab
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_frame = _room.frame
	_hero.global_position = at
	_hero.set_state(&"air")
	_room.turret.enabled = false
	_room.field.paused = not scroll
	await _wait(2)


func _tap(a: StringName, n: int = 2) -> void:
	Input.action_press(a)
	await _wait(n)
	Input.action_release(a)


func test_sink_and_dive_caps() -> void:
	await _load()
	F2Tunables.set_value(FallFrame.REST_ROW, false)  # Run 16 E: the rest line is the new default (tests/r16_e_fall_move_test.gd); this pins the plain sink under it
	await _wait(70)
	assert_float(_hero.velocity.y).is_equal_approx(110.0, 0.6)
	_hero.global_position = Vector2(320.0, 80.0)
	Input.action_press(&"move_down")
	await _wait(30)
	assert_float(_hero.velocity.y).is_equal_approx(280.0, 1.0)
	assert_int(_frame.count(&"dive")).is_equal(1)


func test_drift_has_weight() -> void:
	await _load()
	F2Tunables.set_value(&"fall_accel_f", 12.0)  # Run 16 E: the default is 8 now (steering answers sooner); this pins that the row still gives weight
	Input.action_press(&"move_right")
	await _wait(4)
	var early: float = _hero.velocity.x
	await _wait(14)
	assert_float(early).is_less(110.0)
	assert_float(_hero.velocity.x).is_equal_approx(220.0, 1.0)


func test_flare_rises_and_runs_out_and_refills() -> void:
	await _load(Vector2(320.0, 230.0))
	F2Tunables.set_value(FallFrame.REST_ROW, false)  # Run 16 E: "no rise without a flare" is measured against the plain sink, not the drift back to the rest line
	await _wait(20)
	assert_int(_frame.flares_left).is_equal(2)
	await _tap(&"jump")
	assert_float(_hero.velocity.y).is_less(-200.0)
	assert_int(_frame.flares_left).is_equal(1)
	await _wait(10)
	await _tap(&"jump")
	assert_int(_frame.flares_left).is_equal(0)
	await _wait(40)
	var v0: float = _hero.velocity.y
	await _tap(&"jump")
	assert_float(_hero.velocity.y).override_failure_message("no flare left: no rise").is_greater_equal(v0 - 1.0)
	await _wait(25)
	Events.hit_landed.emit(_hero, _room.turret, Vector2.ZERO, 1)
	assert_int(_frame.flares_left).is_equal(1)
	await _wait(25)
	Events.hero_pogo.emit(Vector2.ZERO)
	assert_int(_frame.flares_left).is_equal(2)


func test_wings_cannot_rise() -> void:
	await _load()
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	Inventory.equip(&"seraph_wings")
	await _wait(30)
	_hero.global_position = Vector2(320.0, 200.0)
	Input.action_press(&"jump")
	await _wait(1)
	var y0: float = _hero.global_position.y
	for i: int in 120:
		await _wait(1)
		assert_bool(_hero.flying).override_failure_message("the wings lifted him in a fall").is_false()
	assert_float(_hero.global_position.y).is_greater(y0 - 80.0)
	for slot: StringName in [&"acc1", &"acc2", &"acc3"]:
		if Inventory.equipped_in(slot) == &"seraph_wings":
			Inventory.unequip(slot)
	assert_bool(Inventory.wears(&"seraph_wings")).override_failure_message("the wings must come off, or every later suite flies").is_false()
	Loadout.test_mode = false


func test_dash_in_eight_directions() -> void:
	var cases: Array[Array] = [[&"move_right", &"", 1, 0], [&"move_left", &"", -1, 0], [&"", &"move_up", 0, -1], [&"", &"move_down", 0, 1],
		[&"move_right", &"move_up", 1, -1], [&"move_left", &"move_up", -1, -1], [&"move_right", &"move_down", 1, 1], [&"move_left", &"move_down", -1, 1]]
	for c: Array in cases:
		await _load(Vector2(320.0, 170.0))
		await _wait(6)
		_hero.air_dashes_left = 1
		_hero.combat.mana = 100.0
		for a: StringName in [c[0] as StringName, c[1] as StringName]:
			if a != &"":
				Input.action_press(a)
		await _wait(1)
		var p0: Vector2 = _hero.global_position
		await _tap(&"dash", 2)
		await _wait(5)
		var d: Vector2 = _hero.global_position - p0
		for a: StringName in [c[0] as StringName, c[1] as StringName]:
			if a != &"":
				Input.action_release(a)
		assert_str(String(_hero.state)).override_failure_message("case %s state %s" % [str(c), _hero.state]).is_equal("dash")
		if int(c[2]) != 0:
			assert_float(signf(d.x)).override_failure_message("case %s moved %s" % [str(c), str(d)]).is_equal(float(c[2]))
		if int(c[3]) != 0:
			assert_float(signf(d.y)).override_failure_message("case %s moved %s" % [str(c), str(d)]).is_equal(float(c[3]))
			assert_float(absf(d.y)).override_failure_message("case %s moved %s" % [str(c), str(d)]).is_greater(20.0)
		await _wait(1)
		_room.get_parent().remove_child(_room)
		_room.queue_free()
		_room = null


func test_a_foothold_carries_him_up_and_leaves() -> void:
	await _load(Vector2(320.0, 240.0), true)
	var p: FallDebris = _room.field.add_piece(&"slab", Vector2(280.0, 250.0), 96)
	await _wait(30)
	assert_bool(_hero.is_on_floor()).override_failure_message("he should stand on the slab").is_true()
	var y0: float = _hero.global_position.y
	await _wait(10)
	assert_float(_hero.global_position.y).is_less(y0 - 10.0)
	assert_int(_frame.count(&"refill_foothold") + _frame.flares_left).is_greater(0)
	await _wait(70)
	assert_bool(is_instance_valid(p) and p.gone).override_failure_message("the piece never retired at the top").is_true()
	await _wait(6)
	assert_bool(_hero.is_on_floor()).override_failure_message("a retired piece should drop him").is_false()
	assert_float(_hero.global_position.y).is_greater_equal(FallFrame.CEIL_PX)


func test_grapple_rides_a_moving_ring() -> void:
	await _load(Vector2(320.0, 300.0), true)
	_hero.relics.set_on(&"line", true)
	var p: FallDebris = _room.field.add_piece(&"arch", Vector2(280.0, 200.0), 96)
	await _wait(2)
	_hero.grapple.aim_point = p.ring.global_position
	_hero.input.mouse_override = p.ring.global_position
	await _tap(&"grapple")
	var latched: bool = false
	for i: int in 40:
		_hero.grapple.aim_point = p.ring.global_position
		if _hero.grapple.phase == Grapple.PHASE_HOLD:
			latched = true
			break
		await _wait(1)
	assert_bool(latched).override_failure_message("the hook never arrived, phase %s throws %d latches %d" % [_hero.grapple.phase, _hero.grapple.throws, _hero.grapple.latches]).is_true()
	assert_str(String(_hero.grapple.anchor_kind)).is_equal("ring")
	var off: Vector2 = _hero.grapple.pull_point() - p.ring.global_position
	await _wait(12)
	var off2: Vector2 = _hero.grapple.pull_point() - p.ring.global_position
	assert_float(off.distance_to(off2)).override_failure_message("he slid on the moving ring: %s -> %s" % [str(off), str(off2)]).is_less(1.5)


func test_grapple_keeps_momentum_on_release() -> void:
	await _load(Vector2(320.0, 260.0), false)
	_hero.relics.set_on(&"line", true)
	var p: FallDebris = _room.field.add_piece(&"arch", Vector2(380.0, 90.0), 96)
	await _wait(2)
	_hero.grapple.aim_point = p.ring.global_position
	_hero.input.mouse_override = p.ring.global_position
	await _tap(&"grapple")
	for i: int in 16:
		if _hero.grapple.phase == Grapple.PHASE_PULL:
			break
		await _wait(1)
	await _wait(4)
	assert_str(String(_hero.grapple.phase)).is_equal("pull")
	await _tap(&"jump")
	await _wait(1)
	assert_float(_hero.velocity.length()).override_failure_message("speed %s" % str(_hero.velocity)).is_greater(250.0)


func test_parry_stops_a_gold_shot() -> void:
	await _load(Vector2(500.0, 200.0))
	_room.turret.enabled = true
	_room.turret.period_f = 60
	var parried: bool = false
	for i: int in 200:
		await _wait(1)
		_hero.global_position = Vector2(500.0, 200.0)
		_hero.velocity = Vector2.ZERO
		var shot: Projectile = _room.turret.last_shot
		if shot != null and is_instance_valid(shot) and shot.active and shot.global_position.x - 500.0 < 58.0 and not Input.is_action_pressed(&"parry"):
			await _tap(&"parry", 2)
		if _hero.combat.parries > 0:
			parried = true
			break
	assert_bool(parried).override_failure_message("no parry in the fall").is_true()
	assert_int(_hero.hp).is_equal(_hero.max_hp)


func test_shooting_works_in_a_fall() -> void:
	await _load(Vector2(420.0, 150.0))
	_hero.combat.select_weapon(&"arcanum")
	await _wait(2)
	_hero.input.mouse_override = _room.turret.global_position + Vector2(0.0, -20.0)
	await _tap(&"attack_a", 3)
	await _wait(14)
	assert_int(get_tree().get_nodes_in_group(&"projectiles").size()).override_failure_message("no shot left the hero").is_greater(0)


func test_sword_hits_while_falling() -> void:
	await _load(Vector2(360.0, 170.0))
	F2Tunables.set_value(FallFrame.REST_ROW, false)  # Run 16 E: measured against the plain sink (on the rest line there is no fall to stop)
	_room.turret.position = Vector2(400.0, 190.0)
	_hero.combat.select_weapon(&"ferrum")
	_hero.input.mouse_override = _room.turret.global_position + Vector2(0.0, -20.0)
	await _wait(1)
	await _tap(&"attack_a", 2)
	await _wait(14)
	assert_int(_room.turret.hits_taken).override_failure_message("the sword did not land").is_greater(0)
	assert_float(_hero.velocity.y).override_failure_message("a normal attack must not stop his fall").is_greater(20.0)


func test_a_hit_tumbles_then_control_comes_back() -> void:
	await _load()
	await _wait(10)
	var hp0: int = _hero.hp
	assert_bool(_hero.take_hit(1, _hero.global_position + Vector2(20.0, 0.0))).is_true()
	assert_int(_hero.hp).is_equal(hp0 - 1)
	await _wait(2)
	assert_str(String(_hero.state)).is_equal("stagger")
	assert_str(String(_hero.move_state)).is_equal("fall_tumble")
	await _wait(26)
	assert_str(String(_hero.state)).is_equal("air")
	assert_bool(_hero.invulnerable).override_failure_message("a short safe time after the tumble").is_true()
	await _wait(30)
	assert_bool(_hero.invulnerable).is_false()


func test_soft_edges_keep_him_in_the_box() -> void:
	await _load(Vector2(40.0, 100.0))
	Input.action_press(&"move_left")
	for i: int in 90:
		await _wait(1)
		assert_float(_hero.global_position.x).is_greater_equal(FallFrame.EDGE_PX - 4.0)
	Input.action_release(&"move_left")
	_hero.global_position = Vector2(600.0, 100.0)
	Input.action_press(&"move_right")
	for i: int in 90:
		await _wait(1)
		assert_float(_hero.global_position.x).is_less_equal(640.0 - FallFrame.EDGE_PX + 4.0)


func test_below_the_box_the_updraft_lifts_him_no_death() -> void:
	await _load(Vector2(320.0, 300.0))
	var hp0: int = _hero.hp
	Input.action_press(&"move_down")
	for i: int in 240:
		await _wait(1)
		assert_float(_hero.global_position.y).is_less_equal(360.0)
	Input.action_release(&"move_down")
	assert_int(_hero.hp).is_equal(hp0)
	assert_int(_frame.count(&"updraft")).is_greater(0)
	await _wait(120)
	assert_float(_hero.global_position.y).override_failure_message("the updraft should have lifted him").is_less(350.0)


func test_a_block_is_a_wall_to_kick() -> void:
	await _load(Vector2(300.0, 150.0))
	var b: FallDebris = _room.field.add_piece(&"block", Vector2(324.0, 120.0))
	await _wait(1)
	Input.action_press(&"move_right")
	await _wait(14)
	assert_str(String(_hero.move_state)).override_failure_message("state %s %s at %s" % [_hero.state, _hero.move_state, str(_hero.global_position)]).is_equal("wall_slide")
	await _tap(&"jump")
	Input.action_release(&"move_right")
	await _wait(1)
	assert_float(_hero.velocity.x).is_less(-50.0)
	assert_object(b).is_not_null()


func test_detach_puts_the_old_hero_back() -> void:
	await _load()
	_frame.detach()
	assert_object(_hero.fall_frame).is_null()
	assert_int(_hero.platform_on_leave).is_equal(CharacterBody2D.PLATFORM_ON_LEAVE_ADD_VELOCITY)
