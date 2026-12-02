extends GdUnitTestSuite
## Run 19 lane C: the world's new touches. Lightning shows the dead god in the storm; the dawn rises with the fall's depth; shots light the
## floor; hits throw dust and sparks; Desire wears the space's rim light; the Hall's floor picture is no longer under the stone shell;
## the BEGIN music is in the room (BeginRun); the opening's blocks are masonry art.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	Music.reset_for_test()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	Music.reset_for_test()
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _open(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(6)


func _touches() -> WorldTouches:
	return _room.get_node(^"WorldTouches") as WorldTouches


func test_lightning_shows_the_dead_god_in_the_storm_then_hides_it() -> void:
	await _open(2)
	var far: Node = _room.arena_ledge.layers[&"far"]
	if not bool(far.get(&"shared")):
		return  # ARENA ART off in this run: nothing painted to swap
	var before: Texture2D = (far.get(&"cur") as Node).get(&"tex") as Texture2D
	_room.arena_ledge.strike(8)
	assert_int(int(far.get(&"god_flashes"))).is_equal(1)
	assert_object((far.get(&"cur") as Node).get(&"tex")).is_not_same(before)
	await _wait(12)
	assert_object((far.get(&"cur") as Node).get(&"tex")).is_same(before)


func test_the_dawn_rises_with_the_fall() -> void:
	await _open(3)
	F2Tunables.set_value(&"desire_ai", false)
	var w: WorldTouches = _touches()
	await _wait(3)
	assert_int(w.dawn_h).is_less_equal(8)  # the top of the fall: no dawn yet
	# the depth counter follows Desire's health down (6 m a tick): at half health the dawn is half up
	_room.desire.health.hp = int(float(_room.desire.health.max_hp) * 0.5)
	await _wait(300)
	var half: int = w.dawn_h
	# Run 20 triage: Run 19 B3 moved the dawn up on purpose (full by 1500 m; RETIRE_LIST R20-3): at half health it is well up
	assert_int(half).override_failure_message("depth %d dawn %d" % [_room.depth_m, half]).is_greater_equal(60)
	assert_int(half % 4).is_equal(0)


func test_a_shot_near_the_floor_lights_it_and_a_hit_throws_dust() -> void:
	await _open(1)
	var w: WorldTouches = _touches()
	var shot: Node2D = Node2D.new()
	shot.add_to_group(&"desire_shots")
	_room.add_child(shot)
	shot.global_position = Vector2(_room.hero.global_position.x + 40.0, FinaleRoom.FLOOR_Y - 20.0)
	await _wait(3)
	assert_int(w.shot_pools_drawn).is_greater_equal(1)
	shot.global_position.y = FinaleRoom.FLOOR_Y - 200.0  # too high: no pool
	await _wait(3)
	assert_int(w.shot_pools_drawn).is_equal(0)
	shot.queue_free()
	Events.hit_landed.emit(_room.hero, _room.desire, _room.hero.global_position, 1)
	assert_int(w.impacts.size()).is_equal(8)
	await _wait(30)
	assert_int(w.impacts.size()).is_equal(0)


func test_desire_wears_the_rim_light_and_the_hall_floor_shows() -> void:
	await _open(1)
	var rim: FighterRim = _room.get_node_or_null(^"FighterRim") as FighterRim
	assert_object(rim).is_not_null()
	await _wait(2)
	assert_object(_room.desire.visual.body.material).is_same(rim.mat)
	if HallSet.painted():
		assert_bool(_room.stone.skip.has_area()).override_failure_message("the stone shell covers the Hall's floor picture").is_true()


func test_the_opening_blocks_are_masonry_art() -> void:
	for k: int in 4:
		assert_bool(ResourceLoader.exists(FallDebris.BLOCK_ART % k)).is_true()
		var t: Texture2D = load(FallDebris.BLOCK_ART % k) as Texture2D
		assert_int(t.get_width()).is_less_equal(48)
		assert_int(t.get_height()).is_less_equal(48)


func test_the_cloisters_storm_strikes_on_its_own_and_gaps_keep_the_arcade() -> void:
	# the lead's B3 item 3: far strokes in the Cloister's storm (before 66%) show the god; the joins pass: a crumbled stretch's RopeBridge
	# draws the broken arcade under it (its gap showed the backdrop's pale piers)
	await _open(2)
	_room.cam.global_position = Vector2(2300.0, float(FinaleRoom.LEDGE_Y) - 60.0)
	_room.hero.global_position = Vector2(2300.0, float(FinaleRoom.LEDGE_Y))
	_room.cam.reset()
	await _wait(int(WorldTouches.num(&"clo_lightning", "max_gap_f", 600)) + 160)
	assert_int(_touches().clo_strikes).is_greater(0)
	_room.sections[0].crack(2)
	await _wait(8)
	assert_int(_room.bridges.size()).is_greater(0)
	assert_bool(_room.bridges[0].has_method(&"_draw")).is_true()
