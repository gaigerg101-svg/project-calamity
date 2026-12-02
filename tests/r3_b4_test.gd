extends GdUnitTestSuite
## Run 03 B4 (lane B): the Veinwyrm. Hand-stepped like the Golem tests (the worm and the hero have their own physics off, the test steps the
## worm tick by tick). What is tested (brief section 4 B4):
##   the segments follow the head within the spacing, the burrow enters and leaves the floor tiles (segments above ground change), the spit makes a pool that expires, in phase 2 only
##   the head takes damage, the plea kill and the plea spare both set GameState, every telegraph is at least 22 frames, the director never picks
##   one move three times in a row, the leap arcs through the air, the door in the lab loads the arena (with four grapple rings).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _worm: Veinwyrm


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()


func after_test() -> void:
	for a: StringName in [&"attack_a", &"dash", &"jump", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_worm = null
	GameState.reset()
	F2Tunables.clear_for_test()


func _setup(wx: float = 300.0, hero_x: float = 0.0, with_tiles: bool = false) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(hero_x, FLOOR_Y))
	_hero.set_physics_process(false)
	_worm = Veinwyrm.new()
	_worm.position = Vector2(wx, FLOOR_Y)
	_worm.floor_y = FLOOR_Y
	_worm.bounds = Vector2(-200.0, 800.0)
	_worm.intro_f = 0
	_hero.get_parent().add_child(_worm)
	_worm.set_physics_process(false)
	if with_tiles:
		var rows: PackedStringArray = PackedStringArray()
		var top: int = int(FLOOR_Y) / 16
		for y: int in top + 8:
			rows.append(("#".repeat(60)) if y >= top else ".".repeat(60))
		var built: Dictionary = RoomKit.build(_hero.get_parent(), rows, _hero)
		var layer: TileMapLayer = built["solid"]
		layer.position = Vector2(-200.0, 0.0)
		_worm.solid = layer


func _step(n: int = 1) -> void:
	for i: int in n:
		_hero.input.sample()
		_worm._tick()


func _ready_worm() -> void:
	_step(2)
	_worm.gap_f = 0


func _hit(i: int, dmg: int = 5) -> bool:
	_worm._frame_n += 12  # a new swing (plain blows count once per swing, Run 04B)
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.team = &"hero"
	info.contact = _worm.pts[i]
	info.knockback = Vector2(100.0, 0.0)
	return _worm.segs[i].receive(info)


# ------------------------------------------------------------------ the chain
func test_the_segments_follow_the_head_within_the_spacing() -> void:
	_setup()
	assert_int(_worm.segment_count()).is_equal(12)
	assert_int(_worm.pts.size()).is_equal(14)
	# drag the head along a wide arc: every node must stay within the spacing of the one in front (plus the slither, 5 px), and the tail must end up behind the path
	for t: int in 240:
		var a: float = float(t) * 0.05
		_worm._set_head(Vector2(300.0 + 120.0 * cos(a), FLOOR_Y - 60.0 + 70.0 * sin(a * 1.7)))
		_worm._update_body()
		for i: int in range(1, _worm.pts.size()):
			var d: float = _worm.pts[i].distance_to(_worm.pts[i - 1])
			assert_float(d).override_failure_message("node %d is %f from the one in front at t=%d" % [i, d, t]).is_less_equal(_worm.spacing + 5.0)
	var total: float = 0.0
	for i: int in range(1, _worm.pts.size()):
		total += _worm.pts[i].distance_to(_worm.pts[i - 1])
	assert_float(total).is_greater(_worm.spacing * 10.0)  # a chain, not a clump
	# whole-pixel drawing: the visual rounds, the hurtboxes sit on whole pixels
	for hb: Hurtbox in _worm.segs:
		assert_float(hb.global_position.x).is_equal(roundf(hb.global_position.x))
		assert_float(hb.global_position.y).is_equal(roundf(hb.global_position.y))


func test_the_segment_count_is_an_f2_row() -> void:
	F2Tunables.add_number("WORM", &"worm_segments", "SEGMENTS", "t", 6.0, 14.0, 1.0, 11.0)
	F2Tunables.set_value(&"worm_segments", 8.0)
	_setup()
	assert_int(_worm.segment_count()).is_equal(8)


# ------------------------------------------------------------------ burrowing through the tiles
func test_the_burrow_enters_and_leaves_the_floor_tiles() -> void:
	_setup(300.0, 0.0, true)
	_ready_worm()
	# the whole worm lies in the floor: nothing above ground
	assert_int(_worm.above_count()).is_equal(0)
	# the head rises out of the floor, straight up: the nodes come out one after another
	var out_counts: Array[int] = []
	for t: int in 150:
		_worm._set_head(Vector2(300.0, FLOOR_Y + 26.0 - float(t) * 0.7))
		_worm._update_body()
		out_counts.append(_worm.above_count())
	assert_int(out_counts[out_counts.size() - 1]).is_greater(4)
	assert_bool(_worm.hidden(0)).is_false()
	assert_bool(_worm.hidden(_worm.pts.size() - 1)).is_true()  # the tail is still in the hole
	for k: int in range(1, out_counts.size()):
		assert_int(out_counts[k]).is_greater_equal(out_counts[k - 1])
	# and dives back: they leave the air again, the hurtboxes of the buried ones are off
	for t: int in 300:
		_worm._set_head(Vector2(300.0, FLOOR_Y - 80.0 + float(t) * 0.7))
		_worm._update_body()
	assert_int(_worm.above_count()).is_less(3)
	for i: int in _worm.pts.size():
		assert_bool(_worm.segs[i].enabled).is_equal(not _worm.hidden(i))
	# a wall tile hides a segment as well: a point inside the first tile column
	assert_bool(_worm.in_solid(Vector2(-190.0, FLOOR_Y + 40.0))).is_true()
	assert_bool(_worm.in_solid(Vector2(-190.0, FLOOR_Y - 40.0))).is_false()


func test_the_leap_arcs_through_the_air_and_dives_again() -> void:
	_setup(300.0, 100.0, true)
	_ready_worm()
	_worm.forced_next = &"arch"
	_worm.choose_attack()
	var top: float = FLOOR_Y
	var air_frames: int = 0
	var landed_x: float = 0.0
	for i: int in 320:
		_step()
		top = minf(top, _worm.pts[0].y)
		if not _worm.hidden(0):
			air_frames += 1
		landed_x = maxf(landed_x, absf(_worm.pts[0].x - _worm._ex))
	assert_float(FLOOR_Y - top).override_failure_message("the head peaked %f px above the floor" % (FLOOR_Y - top)).is_greater(90.0)
	assert_int(air_frames).is_greater(30)
	assert_bool(_worm.hidden(0)).is_true()  # under the floor again
	assert_float(landed_x).is_greater(100.0)  # it crossed the arena
	assert_int(_worm.max_above).is_greater(5)  # most of the body was in the air at once


# (the lit / dark armour of Run 03 is gone: the four styles are tested in tests/r4b_c1_worm_test.gd)


func test_the_multipliers_are_f2_rows() -> void:
	_setup()
	for id: StringName in [&"worm_hp", &"worm_segments", &"worm_mult_pogo", &"worm_mult_blink", &"worm_mult_eye_ranged", &"worm_mult_ride", &"worm_crack_f", &"worm_phase2_pct", &"worm_plea_pct", &"worm_pool_s", &"worm_rear_h"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("no F2 row " + String(id)).is_true()
	assert_bool(F2Tunables.has(StringName("worm_w_root_wave"))).is_true()  # the director weights (Advanced)
	assert_bool(F2Tunables.is_advanced(StringName("worm_w_root_wave"))).is_true()
	assert_str(F2Tunables.section_of("WORM")).is_equal("BOSSES")
	F2Tunables.set_value(&"worm_mult_pogo", 5.0)
	assert_float(F2Tunables.get_f(&"worm_mult_pogo", 4.0)).is_equal(5.0)


# ------------------------------------------------------------------ the spit and its pool
func test_the_spit_leaves_a_pool_that_expires() -> void:
	F2Tunables.add_number("WORM", &"worm_pool_s", "POOL LIFE", "t", 2.0, 20.0, 1.0, 8.0)
	F2Tunables.set_value(&"worm_pool_s", 2.0)
	_setup(300.0, 100.0)
	_ready_worm()
	_worm._set_head(Vector2(300.0, FLOOR_Y - 100.0))
	_worm.spit()
	assert_int(WormHazards.count(get_tree(), "spit")).is_equal(1)
	# the gob flies 46 frames, lands and the pool appears
	for i: int in 70:
		await get_tree().physics_frame
	assert_int(WormHazards.count(get_tree(), "spit")).is_equal(0)
	assert_int(WormHazards.count(get_tree(), "pool")).is_equal(1)
	# the pool lives F2 POOL LIFE seconds (2 s = 120 frames) and then it is gone
	for i: int in 140:
		await get_tree().physics_frame
	assert_int(WormHazards.count(get_tree(), "pool")).is_equal(0)


func test_a_pool_hurts_a_hero_standing_in_it() -> void:
	_setup(300.0, 100.0)
	_hero.set_physics_process(true)
	WormHazards.Pool.make(get_tree(), Vector2(100.0, FLOOR_Y), 1, _worm)
	var hp0: int = _hero.health.hp if _hero.get("health") != null else -1
	for i: int in 20:
		await get_tree().physics_frame
	var pool: WormHazards.Pool = null
	for n: Node in get_tree().get_nodes_in_group(WormHazards.GROUP):
		if n is WormHazards.Pool:
			pool = n as WormHazards.Pool
	assert_object(pool).is_not_null()
	assert_int(pool.hits).is_greater(0)
	if hp0 >= 0:
		assert_int(_hero.health.hp).is_less(hp0)


# ------------------------------------------------------------------ phase 2
func test_in_phase_2_the_body_hardens() -> void:
	_setup(300.0, 100.0, true)
	_ready_worm()
	_worm.phase = 2
	_worm._set_head(Vector2(300.0, FLOOR_Y - 150.0))
	_worm._update_body()
	var hp0: int = _worm.health.hp
	var body: int = -1
	for i: int in range(1, _worm.pts.size() - 1):
		if not _worm.hidden(i):
			body = i
			break
	assert_int(body).is_greater(0)
	_hit(body, 7)
	assert_int(_worm.health.hp).is_equal(hp0 - ceili(7.0 * 0.6))  # plain body hits count x0.6 in phase 2
	var hp1: int = _worm.health.hp
	_hit(0, 7)
	assert_int(_worm.health.hp).is_equal(hp1 - ceili(7.0 * 0.6 * 1.25))


func test_phase_2_starts_at_its_health_share_with_a_break_out_beat() -> void:
	_setup(300.0, 100.0, true)
	_ready_worm()
	var share: int = _worm.phase2_hp
	_worm.health.hp = share + 2
	_worm._set_head(Vector2(300.0, FLOOR_Y - 100.0))
	_worm._update_body()
	_hit(0, 1)
	assert_bool(_worm.pending_phase2).is_true()
	_worm.gap_f = 0
	var seen: bool = false
	for i: int in 400:
		_step()
		if _worm.state == &"phase":
			seen = true
			if not _worm.hidden(0):  # out of the floor it is a clink; buried it cannot be hit at all
				var hp_beat: int = _worm.health.hp
				assert_bool(_hit(0, 3)).is_true()
				assert_int(_worm.health.hp).is_equal(hp_beat)
		if _worm.phase == 2 and _worm.state == &"idle":
			break
	assert_bool(seen).is_true()
	assert_int(_worm.phase).is_equal(2)
	assert_int(_worm.health.hp).is_equal(share)


# ------------------------------------------------------------------ the plea
func _to_plea() -> void:
	_setup(300.0, 100.0, true)
	_ready_worm()
	_worm.health.hp = _worm.plea_hp + 1
	_worm._set_head(Vector2(300.0, FLOOR_Y - 100.0))
	_worm._update_body()
	_hit(0, 3)
	assert_str(String(_worm.state)).is_equal("plea_in")
	for i: int in 200:
		_step()
		if _worm.state == &"plea":
			break
	assert_str(String(_worm.state)).is_equal("plea")
	# the head rests on the ledge point and every segment has dimmed
	for i: int in _worm.pts.size():
		assert_bool(_worm.is_dark(i)).is_true()
	# nothing hurts it any more
	var hp: int = _worm.health.hp
	_hit(0, 9)
	assert_int(_worm.health.hp).is_equal(hp)


func test_the_plea_kill_sets_the_result_and_the_hero_turns() -> void:
	_to_plea()
	_hero.global_position = Vector2(_worm.pts[0].x - 60.0, FLOOR_Y)
	Input.action_press(&"attack_a")
	for i: int in 60:
		_step()
		if _worm.state == &"kill":
			break
	assert_str(String(_worm.state)).is_equal("kill")
	_step(40)
	assert_str(String(GameState.worm_result)).is_equal("killed")
	assert_int(GameState.awakening).is_equal(1)
	assert_str(String(_worm.result)).is_equal("killed")


func test_the_plea_spare_sets_the_result_and_the_hero_does_not_turn() -> void:
	F2Tunables.add_number("WORM", &"worm_swats", "NUDGES", "t", 1.0, 6.0, 1.0, 3.0)
	F2Tunables.set_value(&"worm_swats", 1.0)
	_to_plea()
	_hero.global_position = Vector2(_worm.pts[0].x - 80.0, FLOOR_Y)
	var swats: int = 0
	for i: int in 700:
		_step()
		swats = maxi(swats, _worm.swats_done)
		if _worm.state == &"spare":
			break
	assert_int(swats).is_equal(1)
	assert_str(String(_worm.state)).is_equal("spare")
	assert_str(String(GameState.worm_result)).is_equal("spared")
	assert_int(GameState.awakening).is_equal(0)


# ------------------------------------------------------------------ the rules for every boss
func test_every_telegraph_is_at_least_22_frames() -> void:
	for id: StringName in WormMoves.ATTACKS:
		var a: AttackData = WormMoves.build(id)
		assert_int(a.startup_f).override_failure_message("%s telegraph is %d" % [String(id), a.startup_f]).is_greater_equal(22)
		assert_int(a.recovery_f).override_failure_message("%s has no recovery" % String(id)).is_greater_equal(24)
		assert_str(String(a.get_meta(&"kind", &""))).is_equal("red")


func test_the_director_never_picks_one_move_three_times_in_a_row() -> void:
	_setup()
	var d: BossDirector = BossDirector.new()
	d.register_f2("WORM", &"worm", WormMoves.director_table())
	d.rng.seed = 5
	var last: Array[StringName] = []
	for i: int in 600:
		var id: StringName = d.pick(1 + (i % 2), 150.0, 0.0, 999, true)
		last.append(id)
		if last.size() >= 3:
			assert_bool(last[last.size() - 1] == last[last.size() - 2] and last[last.size() - 2] == last[last.size() - 3]).is_false()
	assert_bool(d.picks.has(&"arch")).is_true()
	assert_bool(d.picks.has(&"burst")).is_true()  # phase 2 picks


func test_the_worm_follows_the_boss_contract() -> void:
	_setup()
	assert_bool(_worm.is_in_group(&"bosses")).is_true()
	assert_bool(_worm.hp_ratio() >= 0.99).is_true()
	assert_str(String(GameState.worm_result)).is_equal("")


# ------------------------------------------------------------------ the arena and the door
func test_the_lab_door_loads_the_arena_with_four_grapple_rings() -> void:
	var lab: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	await get_tree().physics_frame
	var doors: Dictionary = lab.get("doors")
	assert_bool(doors.has(&"worm")).is_true()
	var d: RoomDoor = doors[&"worm"]
	assert_str(d.target_scene).is_equal("res://rooms/boss/worm_arena.tscn")
	assert_str(d.plate_text()).is_equal("WORM")
	assert_bool(d.is_open()).is_true()
	lab.queue_free()
	Bridge.call("stop")
	GameState.reset()
	var arena: Node = (load(d.target_scene) as PackedScene).instantiate()
	add_child(arena)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var w: Veinwyrm = arena.get("worm")
	assert_object(w).is_not_null()
	assert_int(arena.get("rings").size()).is_equal(4)
	assert_int(get_tree().get_nodes_in_group(&"grapple_ring").size()).is_greater_equal(4)
	# tall: scaffold planks on three tiers, the worm starts under the floor in the middle
	assert_float((arena.get("rect") as Rect2).size.y).is_greater(500.0)
	assert_bool(w.hidden(0)).is_true()
	assert_int(w.segment_count()).is_equal(12)
	# the floor is whole: row 26 is stone from wall to wall, row 25 is open air (no pit)
	var solid: TileMapLayer = arena.get("built")["solid"]
	for cx: int in range(2, 46):
		assert_int(solid.get_cell_source_id(Vector2i(cx, 26))).override_failure_message("no floor tile at col %d" % cx).is_not_equal(-1)
		if cx < 40:
			assert_int(solid.get_cell_source_id(Vector2i(cx, 25))).override_failure_message("a tile in the air at col %d" % cx).is_equal(-1)
	# the hero walks the whole floor on one level (no pit, no step): left from the start point, then right
	var h: Hero = arena.get("hero")
	h.global_position = Vector2(380.0, 416.0)
	var lo: float = 9999.0
	var hi: float = -9999.0
	Input.action_press(&"move_left")
	for i: int in 70:
		await get_tree().physics_frame
		lo = minf(lo, h.global_position.y)
		hi = maxf(hi, h.global_position.y)
	Input.action_release(&"move_left")
	assert_float(h.global_position.x).is_less(330.0)
	assert_float(hi - lo).override_failure_message("the floor is not level: y from %f to %f" % [lo, hi]).is_less(1.0)
	arena.queue_free()
	Bridge.call("stop")
	GameState.reset()
