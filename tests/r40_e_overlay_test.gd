extends GdUnitTestSuite
## Run 40 lane E (lead 18:12): the spawn overlay in data/snow/enemies.json ("_overlay": "spawns" by id {dx, dy, wake, kind, off}, "add" [{piece, id, kind, x, y, wake}]):
##   * an overlay with no entries gives back every layout item as it was (the same Dictionary) and adds nothing: the layouts' spawns exactly;
##   * an entry moves a spawn by its id (dx/dy from the layout's own spot), sets its wake, re-kinds it or empties it ("off"); "add" puts a new one in the chunk under its world x, y;
##   * in a real room (the R38 trail) the moved Warden stands where the overlay says, asleep until he comes near, and the added one stands in its chunk;
##   * the shipped overlay names only spawn ids that exist in a layout, only pieces that exist and only kinds that have a scene (a renamed id in lanes A/B's layouts fails here).

const PIECES: Array[String] = ["trail", "falls", "ridge", "mountain", "join"]

var _room: SnowRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	SnowEnemies.reset_overlay_for_test()
	SnowEnemies.busy_until = 0
	_drop_room()


func after_test() -> void:
	_drop_room()
	SnowRoom.reset_for_test()
	SnowEnemies.reset_overlay_for_test()
	SnowEnemies.busy_until = 0
	HeroHud.enabled = true
	F2Tunables.end_test()


func _drop_room() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	SnowRoom.data_override = {}


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _layout(piece: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s_r38.json" % piece)) as Dictionary


func _spawn_of(d: Dictionary, id: String) -> Dictionary:
	for it: Variant in (d.get("items", []) as Array):
		var item: Dictionary = it as Dictionary
		if String(item.get("k", "")) == "spawn" and String(item.get("id", "")) == id:
			return item
	return {}


func test_no_entries_gives_every_item_back_as_it_was_and_adds_nothing() -> void:
	SnowEnemies.overlay_override = {"spawns": {}, "add": []}
	for piece: String in PIECES:
		for it: Variant in (_layout(piece).get("items", []) as Array):
			var item: Dictionary = it as Dictionary
			assert_bool(is_same(SnowEnemies.placed(item), item)).override_failure_message("%s %s changed with no overlay entries" % [piece, str(item)]).is_true()
	var probe: Node2D = Node2D.new()
	assert_int(SnowEnemies.added(probe, null, 640.0).size()).is_equal(0)
	probe.free()


func test_an_entry_moves_wakes_rekinds_and_empties_a_spawn_by_id() -> void:
	SnowEnemies.overlay_override = {"spawns": {"a": {"dx": 70, "dy": -8, "wake": 90}, "b": {"kind": "bell"}, "c": {"off": true}}, "add": []}
	var a: Dictionary = SnowEnemies.placed({"k": "spawn", "kind": "pilgrim", "id": "a", "x": 100.0, "y": 40.0})
	assert_float(float(a["x"])).is_equal(170.0)
	assert_float(float(a["y"])).is_equal(32.0)
	assert_float(float(a["wake"])).is_equal(90.0)
	assert_str(String(a["kind"])).is_equal("pilgrim")
	assert_str(String(SnowEnemies.placed({"k": "spawn", "kind": "warden", "id": "b", "x": 0.0, "y": 0.0})["kind"])).is_equal("bell")
	assert_bool(SnowEnemies.placed({"k": "spawn", "kind": "cub", "id": "c", "x": 0.0, "y": 0.0}).is_empty()).is_true()
	var ring: Dictionary = {"k": "ring", "id": "a", "x": 5.0, "y": 5.0}
	assert_bool(is_same(SnowEnemies.placed(ring), ring)).override_failure_message("only spawns move").is_true()


func test_in_the_real_trail_the_overlay_moves_and_adds() -> void:
	var d: Dictionary = _layout("trail")
	var s: Dictionary = _spawn_of(d, "s2_b")
	assert_bool(s.is_empty()).override_failure_message("the trail has no s2_b Warden").is_false()
	var sx: float = float(s["x"])
	var sy: float = float(s["y"])
	SnowEnemies.overlay_override = {"spawns": {"s2_b": {"dx": 60, "wake": 90}}, "add": [{"piece": "trail", "id": "r40e_t", "kind": "warden", "x": sx + 160.0, "y": sy}]}
	d["start_x"] = 200.0  # far from the subject: its chunk is built below and read before any physics frame (gravity, a slope, a push) moves what stands in it
	d["start_y"] = 320.0
	SnowRoom.data_override = d
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate() as SnowRoom
	_room.name = "R40EOverlayRoom"
	get_tree().root.add_child(_room)
	await _wait(2)
	for n0: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e0: IchorEnemy = n0 as IchorEnemy
		if e0 != null and _room.is_ancestor_of(e0):
			assert_bool(String(e0.get_meta(&"snow_key", "")).ends_with(":s2_b")).override_failure_message("s2_b's chunk was built before the test asked for it").is_false()
	_room.stream.warm(sx)  # builds the chunks round sx now, in this call: each spawn stands exactly where SnowItems.make() put it
	var moved: IchorEnemy = null
	var added: IchorEnemy = null
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or not _room.is_ancestor_of(e):
			continue
		var key: String = String(e.get_meta(&"snow_key", ""))
		if key.ends_with(":s2_b"):
			moved = e
		elif key.ends_with(":r40e_t"):
			added = e
	assert_object(moved).override_failure_message("the moved s2_b Warden is not in the room").is_not_null()
	assert_object(added).override_failure_message("the added Warden is not in the room").is_not_null()
	if moved == null or added == null:
		return
	assert_vector(moved.global_position).override_failure_message("moved: %s, the overlay says (%.0f, %.0f)" % [str(moved.global_position), sx + 60.0, sy]).is_equal_approx(Vector2(sx + 60.0, sy), Vector2(0.5, 0.5))
	assert_float(moved.wake_px).override_failure_message("the moved Warden carries the overlay's wake").is_equal(90.0)
	assert_vector(added.global_position).override_failure_message("added: %s, the overlay says (%.0f, %.0f)" % [str(added.global_position), sx + 160.0, sy]).is_equal_approx(Vector2(sx + 160.0, sy), Vector2(0.5, 0.5))


func test_the_shipped_overlay_names_only_real_ids_pieces_and_kinds() -> void:
	var whole: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SnowEnemies.OVERLAY_PATH)) as Dictionary
	var ov: Dictionary = whole.get("_overlay", {}) as Dictionary
	var ids: Dictionary = {}
	for piece: String in PIECES:
		for it: Variant in (_layout(piece).get("items", []) as Array):
			var item: Dictionary = it as Dictionary
			if String(item.get("k", "")) == "spawn":
				ids[String(item.get("id", ""))] = piece
	for id: Variant in (ov.get("spawns", {}) as Dictionary).keys():
		assert_bool(ids.has(String(id))).override_failure_message("the overlay moves '%s', which no R38 layout has (renamed?)" % String(id)).is_true()
		var ch: Dictionary = (ov["spawns"] as Dictionary)[id] as Dictionary
		if ch.has("kind"):
			assert_str(SnowRoom.enemy_scene_path(String(ch["kind"]))).is_not_equal("")
	for a: Variant in (ov.get("add", []) as Array):
		var ad: Dictionary = a as Dictionary
		assert_bool(String(ad.get("piece", "")) in PIECES).override_failure_message("add %s: no piece '%s'" % [str(ad), String(ad.get("piece", ""))]).is_true()
		assert_str(SnowRoom.enemy_scene_path(String(ad.get("kind", "")))).override_failure_message("add %s: no scene for its kind" % str(ad)).is_not_equal("")
		assert_bool(ids.has(String(ad.get("id", "")))).override_failure_message("add %s: its id is a layout's (ids must be new)" % str(ad)).is_false()
