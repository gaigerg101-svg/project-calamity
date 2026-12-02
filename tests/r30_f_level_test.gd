extends GdUnitTestSuite
## Run 30 F item 2: the Forest as a first level (game/world/forest/forest_level.gd, F2 WORLD > R30 FOREST LEVEL). Kit forced active (a
## story run with nothing): the first Mawroot sleeps until the wake, which locks his input, pans, raises it and gives control back; parry
## is not his before its first gold tell and is after; the first Ichor drop gives the counter; the shrine gives Tab only once Ichor is his;
## the dash is earned on the climb's crossing; the pit (s4) and the secret's ledge (s3) exist only with the row ON.

const SCENE: String = "res://rooms/forest/forest.tscn"

var _room: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45 M: the redone attacks are ON by default now; this suite pins Run 44's kind (the new ones have tests/r45_m_*)
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	Mawroot.parry_taught = false
	ForestLevel.said.clear()
	Kit.force_active = 1
	Kit.reset_story()
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as ForestRoom
	_room.name = "ForestLevelTest"
	get_tree().root.add_child(_room)
	await _wait(2)


func _put(p: Vector2) -> void:
	_room.hero.global_position = p
	_room.hero.velocity = Vector2.ZERO
	_room.cam.snap_now()


func test_the_level_is_there_with_the_row_on() -> void:
	await _load()
	assert_object(_room.level).is_not_null()
	F2Tunables.set_value(ForestLevel.ROW, false)
	var c: ForestChunk = (load("res://rooms/forest/chunks/s4.tscn") as PackedScene).instantiate() as ForestChunk
	add_child(c)
	assert_int(c.gaps.size()).override_failure_message("OFF: Run 29's unbroken floor").is_equal(0)
	c.free()
	F2Tunables.set_value(ForestLevel.ROW, true)
	c = (load("res://rooms/forest/chunks/s4.tscn") as PackedScene).instantiate() as ForestChunk
	add_child(c)
	assert_int(c.gaps.size()).override_failure_message("ON: the dash pit").is_equal(1)
	c.free()
	F2Tunables.set_value(ForestLevel.TREE_ROW, false)  # Run 31 F: Run 30's shelves are the R31 CLIMB TREE OFF side (ON: r31_f_trees_test)
	var c3: ForestChunk = (load("res://rooms/forest/chunks/s3.tscn") as PackedScene).instantiate() as ForestChunk
	add_child(c3)
	assert_bool(c3.platform_rects.has(Rect2(564, 44, 52, 8))).override_failure_message("ON: the secret's ledge").is_true()
	assert_bool(c3.platform_rects.has(Rect2(161, 263, 57, 8))).override_failure_message("ON: the drawn tree's lowest shelf").is_true()
	assert_bool(c3.platform_rects.has(Rect2(90, 266, 82, 8))).override_failure_message("ON: Run 29's lowest slab gone").is_false()
	c3.free()


func test_the_wake_locks_pans_raises_and_gives_back() -> void:
	await _load()
	_put(Vector2(860.0, 320.0))
	await _wait(30)
	var lv: ForestLevel = _room.level
	assert_object(lv._maw).override_failure_message("the first Mawroot found (Chunk1:0)").is_not_null()
	assert_bool(lv._maw.dormant).is_true()
	_put(Vector2(905.0, 320.0))
	await _wait(3)
	assert_array(lv.log).contains(["wake"])
	assert_bool(_room.hero.input.enabled).override_failure_message("his input held while the camera shows it").is_false()
	await _wait(170)
	assert_array(lv.log).contains(["risen"])
	assert_bool(_room.hero.input.enabled).override_failure_message("control back after the pan home").is_true()
	assert_bool(lv._maw.dormant).is_false()
	assert_float(lv._maw.visual.position.y).is_equal(0.0)


func test_parry_is_earned_on_the_first_gold_tell() -> void:
	await _load()
	assert_bool(Kit.has(&"parry")).override_failure_message("not his before the Mawroot").is_false()
	_put(Vector2(905.0, 320.0))
	await _wait(180)  # the wake ends
	var m: Mawroot = _room.level._maw
	_put(Vector2(m.global_position.x - 50.0, 320.0))
	var t: int = 0
	while not m.gold_now() and t < 240:
		await _wait(1)
		t += 1
	assert_bool(m.gold_now()).override_failure_message("it rears into the gold window").is_true()
	await _wait(2)  # its tell clock reaches the gold frame on the next tick (gold_now reads the clock after its step)
	assert_bool(Kit.has(&"parry")).override_failure_message("earned on the first gold").is_true()
	var held: int = 0
	while m.gold_now() and held < 200:
		await _wait(1)
		held += 1
	assert_int(held).override_failure_message("the first gold is held for the lesson (%d ticks)" % held).is_greater_equal(ForestLevel.LESSON_HOLD_F)


func test_ichor_then_the_shrine_gives_tab() -> void:
	await _load()
	var lv: ForestLevel = _room.level
	_put(Vector2(ForestLevel.SHRINE_X - 100.0, 320.0))
	await _wait(6)
	assert_bool(Kit.has(&"tab")).override_failure_message("no Tab before he touches it").is_false()
	Events.enemy_died.emit(null, Vector2(1000.0, 300.0), 3)
	assert_bool(Kit.has(&"ichor")).override_failure_message("the first drop gives the counter").is_true()
	_put(Vector2(ForestLevel.SHRINE_X, 320.0))
	await _wait(4)
	assert_bool(Kit.has(&"tab")).override_failure_message("touched with Ichor: Tab").is_true()
	assert_bool(lv.shrine_glow.visible).override_failure_message("the shrine's veins lit").is_true()


func test_the_dash_is_found_on_the_crossing() -> void:
	await _load()
	assert_bool(Kit.has(&"dash")).is_false()
	_put(ForestLevel.DASH_SPOT)
	await _wait(4)
	assert_bool(Kit.has(&"dash")).is_true()
	assert_array(_room.level.log).contains(["dash"])
	await _wait(2)
	assert_array(ForestLevel.said).override_failure_message("S's dash line said at the unlock").contains(["forest_dash"])


func test_the_shrine_weeps_the_first_ichor_for_a_hero_who_killed_nothing() -> void:
	await _load()
	_put(Vector2(ForestLevel.SHRINE_X - 120.0, 320.0))
	await _wait(4)
	assert_bool(Kit.has(&"ichor")).is_false()
	for i: int in 16:
		_put(Vector2(ForestLevel.SHRINE_X - 120.0 + float(i) * 8.0, 320.0))
		await _wait(2)
	assert_bool(Kit.has(&"ichor")).override_failure_message("the shrine's first drop").is_true()
	assert_bool(Kit.has(&"tab")).override_failure_message("walking past it with Ichor: Tab").is_true()
	await _wait(4)
	assert_array(ForestLevel.said).contains(["forest_ichor"])
