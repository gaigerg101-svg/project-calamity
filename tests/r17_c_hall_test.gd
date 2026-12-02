extends GdUnitTestSuite
## Run 17 lane C: the Hall to the bar (brief section 1, mock-ups 15, 02, 03).
##   - the painted layers show by default (F2 DESIRE > ARENA ART ON) and OFF gives the plain room back at once;
##   - the lower balcony tier is the Grasp's way out: a one-way platform with its top at y <= 256, reached with one jump from the floor;
##   - the chandeliers' hook rings are grapple points; at 33% the middle chandelier falls and the upper tier collapses;
##   - the east balcony goes with the wall when the breach opens; a pew breaks where Desire's body passes;
##   - nothing walls the floor: the walkthrough can cross the Hall at chest height from the door to the east wall.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom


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
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(3)


func _hold_desire(at: Vector2) -> void:
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	_room.desire.global_position = at


func test_arena_art_on_by_default_and_off_at_once() -> void:
	await _load(1)
	assert_bool(ArenaStack.art_on()).is_true()
	var far: ArenaStack.Layer = _room.arena.layers[&"far"]
	assert_bool(far.painted).is_true()
	assert_bool(far.showing).is_true()
	assert_bool(_room.dressing.art).is_true()  # the old stippled shaft, banners and props give way to the painting
	F2Tunables.set_value(ArenaStack.ART_ROW, false)
	await _wait(3)
	assert_bool(far.painted).is_false()
	assert_bool(far.showing).is_false()  # the blockout plates stay off by default: GG's plain room
	assert_bool(_room.dressing.art).is_false()


func test_the_lower_tier_is_the_grasps_way_out() -> void:
	await _load(1)
	var t1: Vector3 = _room.hall_set.walk_line(&"t1")
	assert_float(t1.z).is_less_equal(256.0)  # lane A: the claws stand 40 px tall; the tier's top is 48+ px over the floor
	var b: StaticBody2D = _room.hall_set.balconies[&"t1"]
	assert_int(b.collision_layer).is_equal(Actor.L_ONEWAY)
	assert_bool((b.get_child(0) as CollisionShape2D).one_way_collision).is_true()
	assert_bool(b.is_in_group(&"oneway")).is_true()
	# one full jump clears it (the hero's tuning: full hop height = body px x bodies)
	var hop: float = _room.hero.tuning.body_px * _room.hero.tuning.fh_height_bodies
	assert_float(hop).is_greater(FinaleRoom.FLOOR_Y - t1.z + 4.0)
	# and in play: under it, one held jump, he ends standing on it
	_hold_desire(Vector2(900.0, FinaleRoom.FLOOR_Y))
	_room.hero.global_position = Vector2((t1.x + t1.y) * 0.5, FinaleRoom.FLOOR_Y)
	await _wait(10)
	Input.action_press(&"jump")
	await _wait(24)
	Input.action_release(&"jump")
	await _wait(50)
	assert_float(_room.hero.global_position.y).is_equal_approx(t1.z, 1.5)
	assert_bool(_room.hero.is_on_floor()).is_true()


func test_the_upper_tier_is_one_jump_over_the_lower() -> void:
	await _load(1)
	var t1: Vector3 = _room.hall_set.walk_line(&"t1")
	var t2: Vector3 = _room.hall_set.walk_line(&"t2")
	var hop: float = _room.hero.tuning.body_px * _room.hero.tuning.fh_height_bodies
	assert_float(t1.z - t2.z).is_less(hop - 4.0)
	assert_float(t1.z - t2.z).is_greater(_room.hero.tuning.body_px + 10.0)  # head room: he stands on T1 under T2
	assert_float(t2.x).is_greater_equal(t1.x)
	assert_float(t2.y).is_less_equal(t1.y)


func test_chandeliers_are_grapple_points() -> void:
	await _load(1)
	assert_int(_room.hall_set.hooks.size()).is_equal(HallSet.CHANDELIER_X.size())
	for h: Node2D in _room.hall_set.hooks:
		assert_bool(h.is_in_group(&"grapple_ring")).is_true()
		assert_bool(h.visible).is_true()
		assert_float(float(h.get(&"anchor_radius"))).is_greater_equal(8.0)
		assert_float(FinaleRoom.FLOOR_Y - h.global_position.y).is_less(Grapple.TERRARIA_RANGE_PX)  # in the rope's reach from the floor


func test_at_33_percent_a_chandelier_falls_and_the_upper_tier_goes() -> void:
	await _load(1)
	_hold_desire(Vector2(900.0, FinaleRoom.FLOOR_Y))
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 1)
	await _wait(80)
	assert_int(_room.hall_set.papers.size()).is_equal(HallSet.PAPER_S1)
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 2)
	await _wait(120)
	var i: int = HallSet.FALLER
	assert_bool(_room.hall_set.hooks[i].visible).is_false()
	assert_float(_room.hall_set.chandeliers[i].position.y).is_greater(FinaleRoom.FLOOR_Y - 40.0)  # on the floor (the wreck is 34 px tall)
	assert_bool(_room.hall_set.falling.is_empty()).is_true()
	assert_that(_room.hall_set.walk_line(&"t2")).is_equal(Vector3.ZERO)
	assert_that(_room.hall_set.walk_line(&"t1")).is_not_equal(Vector3.ZERO)  # the Grasp's way out stays
	assert_int(_room.hall_set.papers.size()).is_equal(HallSet.PAPER_S1 + HallSet.PAPER_S2)
	var broken: int = 0
	for b: bool in _room.hall_set.pew_broken:
		broken += 1 if b else 0
	assert_int(broken).is_greater_equal(5)
	for h: int in _room.hall_set.hooks.size():
		if h != i:
			assert_bool(_room.hall_set.hooks[h].visible).is_true()


func test_the_breach_takes_the_east_balcony() -> void:
	await _load(2)  # a checkpoint on the Lip: the wall is open, the Hall is at its last stage
	assert_that(_room.hall_set.walk_line(&"r")).is_equal(Vector3.ZERO)
	assert_that(_room.hall_set.walk_line(&"t2")).is_equal(Vector3.ZERO)
	assert_that(_room.hall_set.walk_line(&"t1")).is_not_equal(Vector3.ZERO)


func test_a_pew_breaks_where_desire_passes() -> void:
	await _load(1)
	var k: int = 2
	assert_bool(_room.hall_set.pew_broken[k]).is_false()
	_hold_desire(Vector2(HallSet.PEW_X[k], FinaleRoom.FLOOR_Y))
	await _wait(3)
	assert_bool(_room.hall_set.pew_broken[k]).is_true()


func test_nothing_walls_the_hall_floor() -> void:
	await _load(1)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(24.0, 280.0), Vector2(1128.0, 280.0), Actor.L_WORLD | Actor.L_ONEWAY)
	assert_bool(_room.get_world_2d().direct_space_state.intersect_ray(q).is_empty()).is_true()
	var q2: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(24.0, 262.0), Vector2(1128.0, 262.0), Actor.L_WORLD)
	assert_bool(_room.get_world_2d().direct_space_state.intersect_ray(q2).is_empty()).is_true()


## Session 4 (the lead and GG's "visuals do not look good" over Run 16's steel 35% grade): the Hall's s0 grade is a pale lavender tint,
## lighter than before (it only multiplies, so it can only darken: keep it close to white).
func test_the_hall_grade_is_pale() -> void:
	var g: Color = ColourScript.colours_of(ColourScript.row(&"chamber", 0))[0]
	assert_float(minf(g.r, minf(g.g, g.b))).is_greater_equal(0.9)
	var g1: Color = ColourScript.colours_of(ColourScript.row(&"chamber", 1))[0]
	assert_that(g1).is_not_equal(g)


## Session 6: the won Hall (s3) is still: no rain blown in, the paper on the floor, dust hanging in the light.
func test_the_won_hall_is_still() -> void:
	await _load(1)
	_hold_desire(Vector2(900.0, FinaleRoom.FLOOR_Y))
	for st: int in [1, 2]:
		Events.boss_stage_changed.emit(_room.desire, &"chamber", st)
		await _wait(60)
	assert_int(_room.hall_set.rain.size()).is_greater(0)
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 3)
	await _wait(10)
	assert_int(_room.hall_set.rain.size()).is_equal(0)
	assert_int(_room.hall_set.dust.size()).is_equal(HallSet.DUST_N)
	for p: Vector4 in _room.hall_set.papers:
		assert_float(p.y).is_greater_equal(FinaleRoom.FLOOR_Y - 1.0)
