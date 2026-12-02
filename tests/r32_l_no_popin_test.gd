extends GdUnitTestSuite
## Run 32 L item 2 (GG: "in this more glowy night area things just spawn in, it's so forced"; LEVEL_DESIGN.md rules 3-4):
## over the BEGIN rooms L owns (the Forest, the Deep Forest) no enemy becomes visible on screen without an entrance. Every enemy made
## while he walks the room is either made off screen, or carries an entrance ("burrow": its drawing under the floor; "drop": made above
## the top of the screen). More waves only behind a gate; the entry gate closes behind him; a standing enemy waits until he is near.

var _room: ForestRoom = null
var _bad: Array[String] = []
var _seen: int = 0
var _entered: int = 0
var _loading: bool = false  ## the room's own setup (its first frame): what is made here is there when he arrives


func before_test() -> void:
	F2Tunables.clear_for_test()
	ForestRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	ForestRoom.killed.clear()
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	Mawroot.parry_taught = false
	Kit.force_active = 1
	Kit.reset_story()
	_bad.clear()
	_seen = 0
	_entered = 0
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()


func after_test() -> void:
	if Events.enemy_spawned.is_connected(_on_spawned):
		Events.enemy_spawned.disconnect(_on_spawned)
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


func _view() -> Rect2:
	var c: Vector2 = _room.cam.get_screen_center_position()
	return Rect2(c - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


func _on_spawned(e: Node) -> void:
	var n: Node2D = e as Node2D
	if n == null or _room == null:
		return
	_seen += 1
	var how: StringName = StringName(String(n.get_meta(&"entrance", "")))
	var on_screen: bool = _view().grow(-2.0).has_point(n.global_position)
	if how == &"drop":
		_entered += 1
		if n.global_position.y >= _view().position.y:
			_bad.append("%s dropped from inside the screen at %s" % [n.name, n.global_position])
	elif how == &"burrow":
		_entered += 1
	elif _loading:
		pass  # placed before the room's first frame: there when he arrives
	elif on_screen:
		_bad.append("%s appeared on screen at %s (view %s, room tick %d, standing %s) with no entrance" % [n.name, n.global_position, _view(), _room.ticks, n.has_meta(&"standing")])


func _walk(path: String) -> void:
	_room = (load(path) as PackedScene).instantiate() as ForestRoom
	Events.enemy_spawned.connect(_on_spawned)
	_loading = true
	get_tree().root.add_child(_room)
	_loading = false
	for i: int in 2:
		await get_tree().physics_frame
	var x: float = _room.hero.global_position.x
	var guard: int = 0
	while x < _room.room_w - 40.0 and guard < 6000:
		guard += 1
		x += 5.0
		_room.hero.global_position = Vector2(x, 280.0)
		_room.hero.velocity = Vector2.ZERO
		await get_tree().physics_frame
		if guard % 3 == 0:  # he wins every fight at once (the waves come in through their entrances)
			for v: Node in get_tree().get_nodes_in_group(&"enemies"):
				var en: IchorEnemy = v as IchorEnemy
				if en != null and not en.dead and en.state != &"spawn" and absf(en.global_position.x - x) < 300.0:
					en.die()
		if _room.encounters != null:  # a locked arena: he waits in it until its waves are in and down
			for e: Dictionary in _room.encounters.encs:
				if int(e["wave"]) >= 0 and not bool(e["done"]) and x > float(e["x0"]) + float(e.get("gate_x", 1.0e9)) - 30.0:
					x -= 5.0


func test_the_deep_forest_has_no_pop_in() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	await _walk(DeepForest.SCENE)
	assert_array(_bad).override_failure_message("\n".join(_bad)).is_empty()
	assert_int(_entered).override_failure_message("no wave entered through an entrance").is_greater(0)
	var log: Array[String] = _room.encounters.log
	assert_bool(log.has("close:d0_moths") and log.has("open:d0_moths")).override_failure_message(str(log)).is_true()
	assert_bool(log.has("close:d2_thrall") and log.has("open:d2_thrall")).override_failure_message(str(log)).is_true()


func test_the_forest_has_no_pop_in() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	await _walk("res://rooms/forest/forest.tscn")
	assert_array(_bad).override_failure_message("\n".join(_bad)).is_empty()
	assert_int(_seen).is_greater(0)


func test_an_encounter_without_a_gate_has_one_wave() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DeepEncounters.PATH)) as Dictionary
	for v: Variant in (d.get("encounters", []) as Array):
		var e: Dictionary = v as Dictionary
		if float(e.get("gate_x", -1.0)) < 0.0:
			assert_int((e.get("waves", []) as Array).size()).override_failure_message(String(e.get("id", ""))).is_equal(1)


func test_a_standing_enemy_waits_until_he_is_near() -> void:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(100.0, MoveKit.FLOOR_Y))
	var t: IchorEnemy = (load("res://game/enemies/forest/root_thrall.tscn") as PackedScene).instantiate() as IchorEnemy
	t.wake_px = 260.0
	hero.get_parent().add_child(t)
	t.global_position = Vector2(500.0, MoveKit.FLOOR_Y)
	for i: int in 90:
		await get_tree().physics_frame
	assert_float(absf(t.global_position.x - 500.0)).override_failure_message("it walked before he came near").is_less(2.0)
	hero.global_position = Vector2(300.0, MoveKit.FLOOR_Y)
	for i: int in 60:
		await get_tree().physics_frame
	assert_float(t.wake_px).is_equal(0.0)
	t.free()
	MoveKit.drop(hero)
