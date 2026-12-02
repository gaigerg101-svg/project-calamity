extends GdUnitTestSuite
## Run 52 W (docs/goal52/ROOM_AUDIT.md J-05, J-06, J-07): the first instance of an enemy kind built its drawings on the main thread (a Snow chunk-in froze the trail 178-465 ms, the Forest's
## first 20 ticks 90-365 ms a frame). With F2 WORLD > R52 SNOW ROOMS / R52 FOREST ROOMS ON, RoomWarm asks EnemyArt.warm_async for EVERY kind of the place when its first room starts, and a
## Snow room asks the loader for the next room while the hero is still 1600 px from the door. OFF: nothing is asked (Run 51 exactly).

var _room: SnowRoom = null
var _forest: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, false)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, false)
	HeroHud.enabled = false
	RoomWarm.log.clear()
	JoinInk.forget()
	SnowRoom.reset_for_test()
	ForestRoute.scene_handler = func(_p: String) -> void: pass  # Run 57 lead (BUGS L10, found by lane S): the mountain case's exit ran ForestRoute.go and changed the REAL scene to the den, so every later suite in the process read the Snow from R54Scope.where(); after_test resets the handler


func after_test() -> void:
	if _room != null and is_instance_valid(_room):
		_room.free()
	_room = null
	if _forest != null and is_instance_valid(_forest):
		_forest.free()
	_forest = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	JoinInk.forget()
	SnowRoom.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_every_kind_has_an_art_id_with_data() -> void:
	# the constant lists equal the scenes' own enemy_ids (a new enemy scene without an entry here is the failure)
	var snow_scene_ids: Array[StringName] = []
	for p: String in RoomWarm.SNOW_SCENES:
		snow_scene_ids.append(RoomWarm.id_of(p))
	for id: StringName in snow_scene_ids:
		assert_bool(RoomWarm.SNOW_IDS.has(id)).override_failure_message("%s is not in RoomWarm.SNOW_IDS" % id).is_true()
	assert_int(RoomWarm.SNOW_IDS.size()).is_equal(snow_scene_ids.size())
	var forest_scene_ids: Array[StringName] = []
	for p: String in ForestRoom.ENEMY_SCENES + RoomWarm.FOREST_EXTRA:
		if ResourceLoader.exists(p):  # ForestRoom.ENEMY_SCENES names rootcaller.tscn, which does not exist (the room skips it)
			forest_scene_ids.append(RoomWarm.id_of(p))
	for id: StringName in forest_scene_ids:
		assert_bool(RoomWarm.FOREST_IDS.has(id)).override_failure_message("%s is not in RoomWarm.FOREST_IDS" % id).is_true()
	assert_int(RoomWarm.FOREST_IDS.size()).is_equal(forest_scene_ids.size())
	for id: StringName in RoomWarm.ids("snow"):
		assert_bool(FileAccess.file_exists("res://data/enemies/%s.json" % String(id)) or ResourceLoader.exists("res://assets/enemies/%s/%s.json" % [String(id), String(id)])).override_failure_message("no data / sheet for %s" % id).is_true()


func test_off_asks_for_nothing() -> void:
	assert_int(RoomWarm.warm("snow")).is_equal(0)
	assert_int(RoomWarm.warm("forest")).is_equal(0)
	assert_array(RoomWarm.log).is_empty()


func test_on_asks_for_every_kind_of_its_own_place_only() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
	assert_int(RoomWarm.warm("snow")).is_equal(RoomWarm.SNOW_SCENES.size())
	assert_int(RoomWarm.warm("forest")).override_failure_message("the Forest warmed with only R52 SNOW ROOMS on").is_equal(0)
	assert_bool(RoomWarm.log.has("snow_tortoise") or RoomWarm.log.has("snow_tort")).is_true()


func test_a_snow_room_asks_for_the_next_room_near_its_door() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate() as SnowRoom
	add_child(_room)
	for i: int in 3:
		await get_tree().physics_frame
	var next: String = String(_room.rd.get("next", ""))
	assert_str(next).is_not_empty()
	_room.hero.set_physics_process(false)  # he stays where the test puts him
	_room.hero.global_position = Vector2(200.0, _room.hero.global_position.y)  # a whole room away from the door: not asked
	for i: int in 31:
		await get_tree().physics_frame
	assert_bool(JoinInk.asked(next)).override_failure_message("the next room was asked for 14000 px before the door").is_false()
	_room.hero.global_position = Vector2(_room.room_w - 800.0, _room.hero.global_position.y)
	for i: int in 31:
		await get_tree().physics_frame
	assert_bool(JoinInk.asked(next)).override_failure_message("the next room (%s) was not asked for 800 px from the door with R52 SNOW ROOMS ON" % next).is_true()


func test_the_mountain_also_asks_for_the_rib_gate_behind_the_den() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
	_room = (load("res://rooms/snow/mountain.tscn") as PackedScene).instantiate() as SnowRoom
	add_child(_room)
	_room.hero.set_physics_process(false)
	var r: Array = _room.rd["exit_rect"] as Array
	_room.hero.global_position = Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
	for i: int in 31:
		await get_tree().physics_frame
	assert_bool(JoinInk.asked(SnowPass.boss_scene())).override_failure_message("the den was not asked for at the mountain's door").is_true()
	assert_bool(JoinInk.asked(SnowPass.JOIN)).override_failure_message("the Rib Gate was not asked for at the mountain's door: the den -> Rib Gate join waits for its load in the black (634 ms)").is_true()


func test_the_rib_gate_asks_for_the_wasteland() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
	WastelandPass.register_f2()
	F2Tunables.set_value(WastelandPass.ROW, true)
	_room = (load("res://rooms/snow/join.tscn") as PackedScene).instantiate() as SnowRoom
	add_child(_room)
	_room.hero.set_physics_process(false)
	_room.hero.global_position = Vector2(_room.room_w - 400.0, _room.hero.global_position.y)
	for i: int in 31:
		await get_tree().physics_frame
	assert_bool(JoinInk.asked(WastelandRoom.place_scene())).override_failure_message("the Wasteland was not asked for at the Rib Gate's door: its join waits for the load in the black (386-416 ms)").is_true()


func test_off_a_snow_room_never_asks_for_the_next_room() -> void:
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate() as SnowRoom
	add_child(_room)
	_room.hero.set_physics_process(false)
	_room.hero.global_position = Vector2(_room.room_w - 800.0, _room.hero.global_position.y)
	for i: int in 62:
		await get_tree().physics_frame
	assert_bool(JoinInk.asked(String(_room.rd.get("next", "")))).is_false()


func test_a_forest_room_asks_for_the_deep_forest_near_its_edge() -> void:
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, true)
	ForestRoom.register_f2()
	F2Tunables.set_value(DeepForest.ROW, true)
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	ForestRoom.killed.clear()
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	Kit.force_active = 1
	Kit.reset_story()
	_forest = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate() as ForestRoom
	add_child(_forest)
	_forest.hero.set_physics_process(false)
	_forest.hero.global_position = Vector2(300.0, 280.0)
	for i: int in 31:
		await get_tree().physics_frame
	assert_bool(JoinInk.asked(DeepForest.SCENE)).override_failure_message("the Deep Forest was asked for at the Forest's start").is_false()
	_forest.hero.global_position = Vector2(_forest.room_w - 800.0, 280.0)
	for i: int in 31:
		await get_tree().physics_frame
	assert_bool(JoinInk.asked(DeepForest.SCENE)).override_failure_message("the Deep Forest was not asked for 800 px from the Forest's edge with R52 FOREST ROOMS ON").is_true()
