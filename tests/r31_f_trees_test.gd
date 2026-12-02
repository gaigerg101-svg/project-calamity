extends GdUnitTestSuite
## Run 31 F item 2 (GG notes 11, 15): F2 WORLD > R31 CLIMB TREE puts s3's (and the climb out's j0) Run 31 picture in, OFF keeps Run 30's;
## the gate trunk's collider is where its drawn body is (solid from the crossing to the floor). And S's ask (screenshot 17): F2 WORLD >
## R31 DASH CAP AT THE GAP holds the DASH cap until he stands facing a dash gap near its lip; OFF = Run 30 (the cap right after the line).

const SCENE: String = "res://rooms/forest/forest.tscn"

var _room: ForestRoom = null
var _chunks: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	ForestRoom.register_f2()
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
	for c: Node in _chunks:
		if is_instance_valid(c):
			c.free()
	_chunks.clear()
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


func _chunk(id: String) -> ForestChunk:
	var c: ForestChunk = (load("res://rooms/forest/chunks/%s.tscn" % id) as PackedScene).instantiate() as ForestChunk
	ForestChunk.spawn_on = false
	get_tree().root.add_child(c)
	ForestChunk.spawn_on = true
	_chunks.append(c)
	return c


## Pins him at p while the screens there stream in (a far put falls through an unstreamed screen otherwise), then lets him settle.
func _put(p: Vector2) -> void:
	for i: int in 30:
		_room.hero.global_position = p
		_room.hero.velocity = Vector2.ZERO
		_room.cam.snap_now()
		await get_tree().physics_frame
	await _wait(10)


func _play_path(c: ForestChunk) -> String:
	return (c.get_node(^"Play") as Sprite2D).texture.resource_path


func test_the_r31_tree_on_and_run_30_off_in_s3_and_j0() -> void:
	for id: String in ["s3", "j0"]:
		F2Tunables.set_value(ForestLevel.TREE_ROW, true)
		assert_str(_play_path(_chunk(id))).override_failure_message("%s ON" % id).ends_with("s3_play_r31.png")
		F2Tunables.set_value(ForestLevel.TREE_ROW, false)
		assert_str(_play_path(_chunk(id))).override_failure_message("%s OFF" % id).ends_with("s3_play_r30.png")


## The gate trunk: its collider (local x 316-380, y 40-320) is covered by the drawn trunk on >= 90 % of its rows (no air under a solid).
func test_the_gate_trunk_is_drawn_where_it_is_solid() -> void:
	var img: Image = (load("res://art/arenas/forest/s3_play_r31.png") as Texture2D).get_image()
	img.decompress()
	var drawn_rows: int = 0
	for y: int in range(40, 318):
		var n: int = 0
		for x: int in range(316, 380):
			if img.get_pixel(x, y + 360).a > 0.5:
				n += 1
		if n >= 40:
			drawn_rows += 1
	assert_int(drawn_rows).is_greater_equal(int(0.9 * float(318 - 40)))


func test_the_dash_cap_waits_for_the_gap() -> void:
	F2Tunables.set_value(ForestLevel.DASH_CAP_ROW, true)
	_room = (load(SCENE) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	await _wait(2)
	_room.hero.global_position = ForestLevel.DASH_SPOT
	await _wait(4)
	assert_bool(Kit.has(&"dash")).is_true()
	_room.level._lines.clear()
	_room.level._line_f = 0
	await _put(Vector2(1700.0, 316.0))  # flat ground, nothing to dash over
	assert_object(_room.level._keys).override_failure_message("the DASH cap showed on flat ground").is_null()
	_room.hero.facing = 1
	await _put(Vector2(ForestLevel.DASH_GAPS[1].x - 50.0, 316.0))  # facing the pit, 50 px from its lip
	assert_object(_room.level._keys).override_failure_message("no DASH cap at the pit's lip").is_not_null()


func test_dash_cap_off_is_run_30() -> void:
	F2Tunables.set_value(ForestLevel.DASH_CAP_ROW, false)
	_room = (load(SCENE) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	await _wait(2)
	_room.hero.global_position = ForestLevel.DASH_SPOT
	await _wait(4)
	_room.level._lines.clear()
	_room.level._line_f = 0
	_room.hero.global_position = Vector2(1700.0, 320.0)
	await _wait(10)
	assert_object(_room.level._keys).is_not_null()
