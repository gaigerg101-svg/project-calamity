extends GdUnitTestSuite
## Run 56 lane P (F2 WORLD > R56 ASSET POLISH, OFF): R56Polish reads data/world_r56/polish/<area>/<id>.json and acts on the room's drawn nodes,
## also on every streamed screen as it comes in. The Wasteland's place44: W5's earth (play_28 / 29 / 30) and the dark mast's band (mid_arr) are
## swapped for their r56p copies ON; OFF = Run 55's pictures and nothing done. The road's foreground swap by the selector on a bare room.

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r56()
	HeroHud.enabled = false
	R56Polish.log.clear()
	R56Polish.applied.clear()
	R56Places.log.clear()
	R55Scope.force = -1
	WastelandRoom.entry = Vector2.INF


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R56Polish.log.clear()
	R56Polish.applied.clear()
	R56Places.log.clear()
	R55Scope.force = -1
	WastelandRoom.entry = Vector2.INF
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load_w5(on: bool) -> WastelandRoom:
	F2Tunables.set_value(F2Tunables.R56_ASSETS, on)
	R55Scope.force = 2
	WastelandRoom.entry = Vector2(18600.0, 260.0)
	_room = (load("res://rooms/wasteland/place44.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	for _i: int in 6:
		await get_tree().physics_frame
	return _room as WastelandRoom


func _play_tex(r: Node, chunk: String) -> String:
	var pl: Sprite2D = r.get_node_or_null("Chunks/%s/Play" % chunk) as Sprite2D
	return pl.texture.resource_path if pl != null and pl.texture != null else ""


func _band_tex(r: Node, nm: String) -> String:
	var found: Array[Node] = r.find_children(nm, "Sprite2D", true, false)
	return (found[0] as Sprite2D).texture.resource_path if not found.is_empty() else ""


func test_off_w5_is_run_55() -> void:
	var r: WastelandRoom = await _load_w5(false)
	assert_str(_play_tex(r, "Chunk29")).override_failure_message("OFF: Run 55's w5 picture").is_equal("res://art/arenas/wasteland/r44/play_29.png")
	assert_str(_band_tex(r, "mid_1")).is_equal("res://art/arenas/wasteland/r42/mid_arr.png")
	assert_array(R56Polish.log).is_empty()


func test_on_w5_earth_and_the_mast_are_the_r56p_copies() -> void:
	var r: WastelandRoom = await _load_w5(true)
	assert_str(_play_tex(r, "Chunk29")).is_equal("res://art/arenas/wasteland/r56p/p44/play_29.png")
	assert_str(_play_tex(r, "Chunk28")).is_equal("res://art/arenas/wasteland/r56p/p44/play_28.png")
	assert_str(_band_tex(r, "mid_1")).is_equal("res://art/arenas/wasteland/r56p/mid_arr_r56p.png")
	assert_str(_band_tex(r, "mid_0")).override_failure_message("the fort wall's band, squeezed").is_equal("res://art/arenas/wasteland/r56p/mid_r56p.png")
	assert_str(_band_tex(r, "far_0")).override_failure_message("a picture the data does not name keeps its own").is_equal("res://art/arenas/wasteland/r41/far.png")


func test_the_selector_and_the_ops_on_a_bare_room() -> void:
	var room: Node2D = Node2D.new()
	_room = room
	get_tree().root.add_child(room)
	var fg: Sprite2D = Sprite2D.new()
	fg.name = "Art_fg"
	fg.centered = false
	fg.texture = load("res://art/arenas/road/fg_r36.png") as Texture2D
	room.add_child(fg)
	var other: Sprite2D = Sprite2D.new()
	other.name = "Other"
	other.centered = false
	other.position = Vector2(100.0, 50.0)
	other.texture = load("res://art/arenas/road/fg_r36.png") as Texture2D
	room.add_child(other)
	var ops: Array[Dictionary] = [
		{"op": "swap", "tex": "road/fg_r36.png", "name": "Art_fg", "path": "res://art/arenas/road/r56p/fg_r56p.png"},
		{"op": "move", "name": "Other", "x": 110.0, "y": 60.0, "dx": 3.4, "dy": -2.0}]
	R56Polish.run(room, ops, {}, "road", "road")
	assert_str(fg.texture.resource_path).is_equal("res://art/arenas/road/r56p/fg_r56p.png")
	assert_str(other.texture.resource_path).override_failure_message("the name selector keeps the swap off the other node").is_equal("res://art/arenas/road/fg_r36.png")
	assert_vector(other.position).override_failure_message("a move is whole pixels").is_equal(Vector2(103.0, 48.0))
	var done: Dictionary = {}
	R56Polish.run(room, ops, done, "road", "road")
	R56Polish.run(room, ops, done, "road", "road")
	assert_vector(other.position).override_failure_message("one piece acts once on one node").is_equal(Vector2(106.0, 46.0))


func test_a_late_piece_wins_over_the_rooms_own_deferred_swap() -> void:
	var room: Node2D = Node2D.new()
	_room = room
	get_tree().root.add_child(room)
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "Art_play"
	sp.texture = load("res://art/arenas/road/play.png") as Texture2D
	room.add_child(sp)
	var swap_like_r29: Callable = func() -> void: sp.texture = load("res://art/arenas/road/play_r29.png") as Texture2D
	swap_like_r29.call_deferred()  # the room's own swap, queued at its _ready (before the polish)
	var ops: Array[Dictionary] = [{"op": "swap", "tex": "road/play_r29.png", "late": true, "path": "res://art/arenas/road/r56p/play_r56p.png"}]
	R56Polish._late(room, ops, {}, "road", "road")
	for _i: int in 4:
		await get_tree().process_frame
	assert_str(sp.texture.resource_path).override_failure_message("the late swap lands after the room's own").is_equal("res://art/arenas/road/r56p/play_r56p.png")


func _card(on: bool) -> Node2D:
	F2Tunables.set_value(F2Tunables.R56_ASSETS, on)
	F2Tunables.set_value(PlaceLights.ROW, true)
	var card: Node2D = (load("res://rooms/forest/cairnspire_card.tscn") as PackedScene).instantiate() as Node2D
	_room = card
	get_tree().root.add_child(card)
	for _i: int in 3:
		await get_tree().process_frame
	return card


func test_the_cairnspire_card_sky_is_painted_on_and_three_bands_off() -> void:
	PlaceLights.register_f2()
	Kit.force_active = 1
	var handler_was: Callable = ForestRoute.scene_handler
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	R55Scope.force = 3
	var on_card: Node2D = await _card(true)
	var sky_on: bool = on_card.find_child("R56P_Sky", true, false) != null  # read before the card is freed
	on_card.free()
	_room = null
	var off_card: Node2D = await _card(false)
	var sky_off: bool = off_card.find_child("R56P_Sky", true, false) != null
	ForestRoute.scene_handler = handler_was
	Kit.force_active = -1
	Kit.reset_story()
	assert_bool(sky_on).override_failure_message("ON: the painted night behind the academy").is_true()
	assert_bool(sky_off).override_failure_message("OFF: Run 55's three flat bands, no painted sky").is_false()
