extends GdUnitTestSuite
## Run 28 W: the Forest's first screen and its route. The scene has a LandSpot; he lands on the walk line there; the stream brings the
## chunk under him in; walking to the far edge leads to the Cairnspire card; the card leads on (the title outside a chain). AreaStream keeps
## a window of chunks (the current +-1) and frees the ones > 2 away. Scene changes go through ForestRoute.scene_handler: nothing loads for real.

const SCENE: String = "res://rooms/forest/forest.tscn"

var _room: ForestRoom = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R57S begin
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, false)  # Run 57 S: this suite pins the drop onto LandSpot (r57_s_nofall_test holds the ON side: the floor start)
	# R57S end
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	_seen.clear()
	ForestRoute.scene_handler = func(p: String) -> void: _seen.append(p)
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	if is_instance_valid(_room):
		_room.free()
	_room = null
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
	_room.name = "ForestTest"
	get_tree().root.add_child(_room)
	await _wait(2)


func test_he_lands_on_the_land_spot() -> void:
	await _load()
	var spot: Marker2D = _room.get_node_or_null(^"LandSpot") as Marker2D
	assert_object(spot).override_failure_message("the LandSpot Marker2D (lane O's contract)").is_not_null()
	assert_bool(_room.stream.live.has(0)).override_failure_message("the first screen is in on the first frame").is_true()
	await _wait(150)
	var h: Hero = _room.hero
	assert_bool(h.is_on_floor()).override_failure_message("he stands after the drop").is_true()
	assert_float(absf(h.global_position.y - spot.global_position.y)).override_failure_message("on the walk line: y %s" % h.global_position.y).is_less_equal(1.0)
	assert_float(absf(h.global_position.x - spot.global_position.x)).is_less_equal(4.0)


func test_the_far_edge_leads_to_the_card_then_on() -> void:
	F2Tunables.set_value(&"r31_deep_forest", false)  # Run 31 lead (gate): R31 DEEP FOREST (ON) puts the Deep after the far edge; this case is the road straight to the card
	F2Tunables.set_value(&"r28_forest_boss", false)  # Run 28 F (the final gate): this case is the road without the boss (R28 FOREST BOSS is ON by default now)
	await _load()
	await _wait(60)
	_room.hero.global_position = Vector2(_room.room_w - 60.0, 300.0)
	for i: int in 240:
		_room.bot_tick()
		await get_tree().physics_frame
		if _room.left:
			break
	assert_bool(_room.left).override_failure_message("he reached the far edge (x %s of %s)" % [_room.hero.global_position.x, _room.room_w]).is_true()
	assert_array(_seen).contains([ForestRoute.CARD_SCENE])
	ForestRoute.after_card(get_tree())
	assert_array(_seen).override_failure_message("outside a chain the card leads to the title").contains([ForestRoute.TITLE_SCENE])
	assert_array(ForestRoute.log).is_equal(["card", "rooms"])


func test_the_stream_keeps_a_window() -> void:
	var host: Node2D = Node2D.new()
	get_tree().root.add_child(host)
	var s: AreaStream = AreaStream.new()
	host.add_child(s)
	s.host = host
	for i: int in 6:
		s.chunks.append({"path": "res://rooms/forest/chunks/s0.tscn", "x0": i * 640, "x1": (i + 1) * 640})
	s.warm(320.0)
	assert_array(s.live.keys()).contains_exactly_in_any_order([0, 1])
	for x: float in [700.0, 1400.0, 2000.0, 2700.0, 3300.0]:
		for t: int in 600:
			s.step(x)
			if s.pending.is_empty():
				break
			await get_tree().process_frame
	assert_int(s.current).is_equal(5)
	assert_array(s.live.keys()).override_failure_message("the current one and its neighbour; far ones freed: %s" % str(s.live.keys())).contains_exactly_in_any_order([3, 4, 5])
	assert_bool(s.log.has("out 0")).is_true()
	host.free()


func test_the_art_switch() -> void:
	ForestRoom.register_f2()
	F2Tunables.set_value(ForestRoom.ART_ROW, true)
	await _load()
	assert_bool(_room.far_layers.size() >= 4).override_failure_message("ON: the resident strips (%d; take 3: 2 painted bands + brush + front)" % _room.far_layers.size()).is_true()
	var c0: Node = _room.stream.live.get(0, null) as Node
	assert_object(c0).is_not_null()
	assert_bool((c0.get_node(^"Play") as Sprite2D).visible).override_failure_message("ON: the painted slice shows").is_true()
	_room.free()
	_room = null
	F2Tunables.set_value(ForestRoom.ART_ROW, false)
	await _load()
	var c1: Node = _room.stream.live.get(0, null) as Node
	assert_bool((c1.get_node(^"Play") as Sprite2D).visible).override_failure_message("OFF: greybox plates, no painted slice").is_false()
	assert_int(_room.far_layers.size()).is_equal(2)


func test_the_grade_warms_by_camera_x_and_walks_back() -> void:
	await _load()
	_room.rd["grade"] = [[100.0, 1.0, 1.0, 1.0], [700.0, 1.08, 0.86, 0.74]]
	_room._grade(50.0)
	assert_float(_room.grade_now.b).is_equal_approx(1.0, 0.001)
	_room._grade(700.0)
	assert_float(_room.grade_now.b).is_equal_approx(0.74, 0.001)
	_room._grade(400.0)
	assert_float(_room.grade_now.b).is_between(0.75, 0.99)
	_room._grade(50.0)
	assert_float(_room.grade_now.b).override_failure_message("no trigger: walking back undoes it").is_equal_approx(1.0, 0.001)


func test_the_far_edge_without_the_boss_goes_to_the_card() -> void:
	F2Tunables.set_value(&"r31_deep_forest", false)  # Run 31 lead (gate): R31 DEEP FOREST (ON) puts the Deep after the far edge; this case is the road straight to the card
	F2Tunables.set_value(&"r28_forest_boss", false)  # Run 28 F (the final gate): this case is the road without the boss (R28 FOREST BOSS is ON by default now)
	assert_bool(ForestRoute.boss_on()).override_failure_message("B's Sapheart is off by default (or not merged)").is_false()
	ForestRoute.leave(null)
	assert_array(ForestRoute.log).contains(["card"])
	assert_array(ForestRoute.log).not_contains(["boss"])


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r59_final_boss"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false
