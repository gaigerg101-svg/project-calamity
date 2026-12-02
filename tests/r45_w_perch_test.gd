extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "a crow just floating on nothing", "why is there like a floating beehive"): a Perch is a drawn dead tree. It builds only for its own room key while F2 R45 PERCHES is ON, its top slab lies
## exactly on the bird's feet (the node's origin), the root flare stands on `to` (held when a surface is there, NOT held over nothing: the hive's anchor check reads that), and the real data file
## puts a perch under every crow and a stub at the hive.

var _host: Node2D = null
var _floor: StaticBody2D = null
const ROWS_PATH: String = "user://tests/r45_w_perch_rows.json"


func before_test() -> void:
	F2Tunables.clear_for_test()
	Perch.register_f2()
	_host = Node2D.new()
	add_child(_host)


func after_test() -> void:
	if _host != null and is_instance_valid(_host):
		_host.free()
	_host = null
	_floor = null
	F2Tunables.end_test()


func _floor_at(y: float) -> void:
	_floor = StaticBody2D.new()
	_floor.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(4000.0, 40.0)
	cs.shape = r
	cs.position = Vector2(500.0, y + 20.0)
	_floor.add_child(cs)
	_host.add_child(_floor)


func _rows(room: String) -> String:
	DirAccess.make_dir_recursive_absolute("user://tests")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Perch.DATA_PATH)) as Dictionary
	var f: FileAccess = FileAccess.open(ROWS_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"images": d["images"], "perches": [{"id": "t1", "room": room, "x": 200, "y": 220, "to": 320, "image": "pA", "flip": false},
		{"id": "t2", "room": "other", "x": 400, "y": 220, "to": 320, "image": "pA", "flip": true}]}))
	f.close()
	return ROWS_PATH


func test_a_perch_builds_for_its_own_room_only_and_only_while_the_row_is_on() -> void:
	var path: String = _rows("forest")
	assert_int(Perch.build(_host, "forest", path).size()).is_equal(1)
	assert_int(Perch.build(_host, "deep", path).size()).is_equal(0)
	F2Tunables.set_value(Perch.ROW, false)
	assert_int(Perch.build(_host, "forest", path).size()).is_equal(0)


func test_its_top_slab_lies_on_the_birds_feet_and_the_root_stands_on_the_floor() -> void:
	_floor_at(320.0)
	var made: Array[Perch] = Perch.build(_host, "forest", _rows("forest"))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var p: Perch = made[0]
	var top: float = p.top_slab.global_position.y + (p.top_slab.get_child(0) as CollisionShape2D).position.y - ((p.top_slab.get_child(0) as CollisionShape2D).shape as RectangleShape2D).size.y * 0.5
	assert_float(top).is_equal_approx(220.0, 0.5)  # the slab's top = the origin = where a crow's feet go
	assert_bool(p.float_anchor_supported()).is_true()  # the root flare is on the floor at y 320
	var rows: Dictionary = FloatProbe.rows(p.bottom_sprite)
	assert_float(float(rows["foot_y"])).is_equal_approx(320.0, 0.5)


func test_over_nothing_the_root_is_not_held() -> void:
	var made: Array[Perch] = Perch.build(_host, "forest", _rows("forest"))  # no floor made
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(made[0].float_anchor_supported()).is_false()


func test_the_real_data_has_a_perch_per_crow_and_one_for_the_hive() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Perch.DATA_PATH)) as Dictionary
	var ids: Array[String] = []
	for v: Variant in (d["perches"] as Array):
		ids.append(String((v as Dictionary)["id"]))
		var im: Dictionary = (d["images"] as Dictionary)[String((v as Dictionary)["image"])] as Dictionary
		assert_bool(FileAccess.file_exists(String(im["file"]))).is_true()
	for want: String in ["f_crow1", "f_crow2", "d_crow1", "d_crow2", "d_crow3", "d_crow4", "d_hive"]:
		assert_bool(ids.has(want)).is_true()
