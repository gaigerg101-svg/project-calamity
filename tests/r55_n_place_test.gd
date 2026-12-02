extends GdUnitTestSuite
## Run 55 lane N: the new types' room placements (data/enemies/r55/placements.json -> R55Overlay.apply -> R55Spawn.apply; the lead approved the
## Rime Fencer's spot at 01:09: the trail, S2, x 7790 y -40).
##   * row OFF: the trail holds no pending spawn and no Fencer (Run 54);
##   * row ON: one pending spawn; it puts the Fencer in only when he comes within R55Spawn.ARM_PX, standing on the floor at its spot;
##   * never on the showcase route (place 3) or in the finale (place 4), whatever the entries.

var _room: Node = null
var _saved: Array = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()
	R55Scope.force = -1
	HeroHud.enabled = false
	_saved = [SnowRoom.killed.duplicate(), SnowRoom.entry, R55Overlay.placements_path, R55Spawn.log.duplicate()]
	SnowRoom.killed.clear()
	SnowRoom.entry = Vector2.INF
	SnowRoom.reset_for_test()
	R55Overlay.placements_path = "res://data/enemies/r55/placements.json"
	R55Spawn.log.clear()


func after_test() -> void:
	if _room != null and is_instance_valid(_room):
		_room.free()
	_room = null
	if not _saved.is_empty():
		SnowRoom.killed = _saved[0]
		SnowRoom.entry = _saved[1]
		R55Overlay.placements_path = _saved[2]
		R55Spawn.log = _saved[3]
	R55Scope.force = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _pending(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c: Node in root.get_children():
		if c is R55Spawn.Pending:
			out.append(c)
	return out


func _fencers(root: Node) -> Array[RimeFencer]:
	var out: Array[RimeFencer] = []
	for c: Node in root.get_children():
		if c is RimeFencer:
			out.append(c as RimeFencer)
	return out


func _build_trail() -> SnowRoom:
	SnowRoom.entry = Vector2(7250.0, -240.0)
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate()
	add_child(_room)
	await _wait(3)
	return _room as SnowRoom


func test_row_off_the_trail_holds_no_fencer() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, false)
	var room: SnowRoom = await _build_trail()
	assert_int(_pending(room).size()).override_failure_message("OFF: no pending spawn").is_equal(0)
	assert_int(_fencers(room).size()).is_equal(0)
	assert_int(R55Spawn.log.size()).is_equal(0)


func test_row_on_the_fencer_comes_in_at_its_spot_when_he_is_near() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var room: SnowRoom = await _build_trail()
	assert_int(_pending(room).size()).override_failure_message("ON: one pending spawn in the trail").is_equal(1)
	assert_bool(R55Spawn.log.has("snow/trail:fencer_r54")).is_true()
	room.hero.global_position = Vector2(7240.0, -250.0)
	room.hero.velocity = Vector2.ZERO
	await _wait(30)
	assert_int(_fencers(room).size()).override_failure_message("far (> ARM_PX): not in yet").is_equal(0)
	room.hero.global_position = Vector2(7430.0, -200.0)  # inside ARM_PX (420) of the spot, outside its wake (240): it comes in and stands
	room.hero.velocity = Vector2.ZERO
	for _i: int in 90:
		room.hero.global_position.x = 7430.0
		await _wait(1)
	var fs: Array[RimeFencer] = _fencers(room)
	assert_int(fs.size()).override_failure_message("near: the Fencer is in").is_equal(1)
	if fs.size() == 1:
		assert_float(absf(fs[0].global_position.x - 7790.0)).override_failure_message("at its spot").is_less(40.0)
		assert_float(absf(fs[0].global_position.y - (-40.0))).override_failure_message("on the floor at y -40, not fallen").is_less(6.0)


func test_never_on_the_showcase_route_or_in_the_finale() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var host: Node2D = Node2D.new()
	add_child(host)
	for place: int in [3, 4]:
		R55Scope.force = place
		R55Spawn.apply(host, "snow", "trail", [{"kind": "fencer_r54", "x": 10, "y": 0}])
		R55Overlay.apply(host, "snow", "trail")
	assert_int(_pending(host).size()).override_failure_message("places 3 and 4: nothing").is_equal(0)
	host.free()


func _build(path: String, entry: Vector2) -> Node:
	SnowRoom.entry = entry
	_room = (load(path) as PackedScene).instantiate()
	add_child(_room)
	await _wait(3)
	return _room


func _kinds_pending(root: Node) -> Array[String]:
	var out: Array[String] = []
	for c: Node in _pending(root):
		out.append(String((c as R55Spawn.Pending).kind))
	return out


func test_the_ridge_holds_the_cantor_only_with_the_row_on() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, false)
	var off: Node = await _build("res://rooms/snow/ridge.tscn", Vector2(100.0, 320.0))
	assert_int(_pending(off).size()).override_failure_message("OFF: nothing in the ridge").is_equal(0)
	_room.free()
	_room = null
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var on: Node = await _build("res://rooms/snow/ridge.tscn", Vector2(100.0, 320.0))
	assert_array(_kinds_pending(on)).override_failure_message("ON: the Cantor's pending spawn").contains_exactly(["cantor_r55"])


func test_the_wasteland_holds_the_sapper_only_with_the_row_on() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, false)
	var off: Node = await _build("res://rooms/wasteland/place44.tscn", Vector2(3150.0, 320.0))
	assert_int(_pending(off).size()).override_failure_message("OFF: nothing in place44").is_equal(0)
	_room.free()
	_room = null
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var on: Node = await _build("res://rooms/wasteland/place44.tscn", Vector2(3150.0, 320.0))
	assert_array(_kinds_pending(on)).override_failure_message("ON: the Sapper's pending spawn").contains_exactly(["sapper_r55"])
