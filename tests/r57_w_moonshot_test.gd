extends GdUnitTestSuite
## Run 57 lane W: the moonshot (WORLD > R57 MOONSHOT, R57Scope.moonshot(); docs/goal57/BOSS_DESIGN.md section 13): a broken turret falls off the machine and STAYS on
## the floor as a low solid piece; with the row OFF nothing is made. Pins: r57_boss ON in both cases, r57_moonshot ON / OFF per case (after F2Tunables.clear_for_test()).
## Seen red: not yet (written with the feature; ITER_W says so).

var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	HeroHud.enabled = false
	GameState.reset()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	F2Tunables.end_test()


func _break_turret(moon: bool) -> R57Arena:
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, moon)
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	b.gap_f = 9999
	for i: int in 400:
		if b.broken_parts().has(&"turret"):
			break
		var info: HitInfo = HitInfo.new()
		info.team = &"hero"
		info.damage = 3
		info.attacker = _room.hero
		b.turret_box.receive(info)
	for t: int in R57Arena.WRECK_FALL_F + 4:
		await get_tree().physics_frame
		b.gap_f = 9999
	return _room


func test_row_on_leaves_a_solid_wreck() -> void:
	var room: R57Arena = await _break_turret(true)
	assert_int(room.wrecks.size()).is_equal(1)
	var body: StaticBody2D = room.wrecks[0]["body"] as StaticBody2D
	assert_object(body).is_not_null()
	assert_int(body.collision_layer).is_equal(Actor.L_WORLD)


func test_row_off_makes_nothing() -> void:
	var room: R57Arena = await _break_turret(false)
	assert_int(room.wrecks.size()).is_equal(0)
	assert_object(room.find_child("Wreck_turret", true, false)).is_null()


func test_a_restart_clears_the_wreck() -> void:
	var room: R57Arena = await _break_turret(true)
	assert_int(room.wrecks.size()).is_equal(1)
	room.restart_fight()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(room.wrecks.size()).is_equal(0)
	assert_object(room.find_child("WreckBody_turret", true, false)).is_null()


## No perch the beast cannot reach: a hero standing on the wreck is under the mortar's ring (it lands on the wreck's top, not the floor beside it).
func test_a_hero_on_the_wreck_is_reached_by_the_rings() -> void:
	var room: R57Arena = await _break_turret(true)
	var body: StaticBody2D = room.wrecks[0]["body"] as StaticBody2D
	var cs: CollisionShape2D = body.get_child(0) as CollisionShape2D
	var top: float = cs.global_position.y - (cs.shape as RectangleShape2D).size.y * 0.5
	var x: float = cs.global_position.x
	assert_float(room.boss.surface_y(x)).is_equal_approx(top, 1.0)


## The solid piece is the drawing (the lead 04:33: D's X11 pieces): the turret's wreck collider is 63 x 31, the pod's 46 x 31.
func test_the_wreck_colliders_are_the_drawn_sizes() -> void:
	var room: R57Arena = await _break_turret(true)
	var cs: CollisionShape2D = (room.wrecks[0]["body"] as StaticBody2D).get_child(0) as CollisionShape2D
	assert_vector((cs.shape as RectangleShape2D).size).is_equal(Vector2(63.0, 31.0))
	assert_vector(R57Arena.WRECK_BOX[&"pod"] as Vector2).is_equal(Vector2(46.0, 31.0))


## The 04:30 leap trace (seed 13): a pod wreck clamped into the west end's pocket (x 252..292, between the seal and pile A) shut the floor escape from the
## leap's marked landing. A wreck never lies in an end pocket, on a pile, the tower's legs or the other wreck. Seen red: before wreck_land_x the pod lands at 272.
func test_a_wreck_never_lies_in_an_end_pocket_or_on_a_pile() -> void:
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, true)
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	b.gap_f = 9999
	for bx: float in [328.0, 1416.0]:
		for f: int in [1, -1]:
			_room.wrecks.clear()
			b.global_position.x = bx
			b.facing = f
			_room.r57_wreck(&"turret")
			_room.r57_wreck(&"pod")
			var boxes: Array[Vector2] = []
			for w: Dictionary in _room.wrecks:
				var half: float = (R57Arena.WRECK_BOX[w["id"]] as Vector2).x * 0.5
				var x: float = (w["to"] as Vector2).x
				var span: Vector2 = Vector2(x - half, x + half)
				assert_float(span.x).override_failure_message("%s wreck in the west pocket at %s (boss %s face %d)" % [w["id"], str(span), bx, f]).is_greater_equal(484.0)
				assert_float(span.y).override_failure_message("%s wreck in the east pocket at %s (boss %s face %d)" % [w["id"], str(span), bx, f]).is_less_equal(1260.0)
				for p: EyePile in _room.piles:
					assert_bool(span.y > p.x0 and span.x < p.x1).override_failure_message("%s wreck on pile %s at %s" % [w["id"], p.pile_id, str(span)]).is_false()
				for o: Vector2 in boxes:
					assert_bool(span.y > o.x and span.x < o.y).override_failure_message("two wrecks overlap at %s and %s" % [str(span), str(o)]).is_false()
				boxes.append(span)
			for w2: Dictionary in _room.wrecks:
				(w2["node"] as Node).free()
	_room.wrecks.clear()
