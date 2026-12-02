extends GdUnitTestSuite
## Run 53 lane F (FLOW_AUDIT F-01, F-03): data/flow_r53/snow/<id>.json read by R53Flow only where R53 FLOW acts. The shipped files: a rest lantern
## on the trail's high road (x 11262). F-03's ridge checkpoint was withdrawn (the shipped layout already has cp_s5_yard at the yard post). The spawns
## and checkpoints keys by override. Row OFF or outside the Snow scope: every item as it was, nothing added (Run 52).

var _nodes: Array[Node] = []
var _force0: int = -1


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r53()
	_force0 = R53Scope.force
	R53Scope.force = 1
	R53Flow.reset_for_test()


func after_test() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	R53Scope.force = _force0
	R53Flow.reset_for_test()
	F2Tunables.end_test()


func _room(id: String) -> SnowRoom:
	var r: SnowRoom = SnowRoom.new()
	r.rd = {"id": id}
	_nodes.append(r)
	return r


func _chunk(x0: float) -> Node2D:
	var c: Node2D = Node2D.new()
	c.position = Vector2(x0, 0.0)
	_nodes.append(c)
	return c


func test_trail_overlay_on() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var r: SnowRoom = _room("trail")
	var ram2: Dictionary = {"k": "spawn", "kind": "ram", "id": "s2_ram2", "x": 160.0, "y": -40.0}
	assert_dict(R53Flow.placed(ram2, r)).is_equal(ram2)  # the Tortoise swap was dropped on the balance (01:10): the shipped file keeps the Ram
	var adds: Array[Dictionary] = R53Flow.added(_chunk(11200.0), r, 640.0)
	assert_int(adds.size()).is_equal(1)
	assert_str(String(adds[0]["k"])).is_equal("lantern")
	assert_float(float(adds[0]["x"])).is_equal(62.0)
	assert_int(R53Flow.added(_chunk(10560.0), r, 640.0).size()).is_equal(0)


func test_spawns_key_moves_rekinds_and_switches_off() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	R53Flow.override["snow/trail"] = {"spawns": {"s2_ram2": {"kind": "tort", "wake": 260, "dx": 40}, "s2_b": {"off": true}}}
	var r: SnowRoom = _room("trail")
	var out: Dictionary = R53Flow.placed({"k": "spawn", "kind": "ram", "id": "s2_ram2", "x": 160.0, "y": -40.0}, r)
	assert_str(String(out.get("kind", ""))).is_equal("tort")
	assert_float(float(out.get("x", 0.0))).is_equal(200.0)
	assert_float(float(out.get("wake", 0.0))).is_equal(260.0)
	assert_dict(R53Flow.placed({"k": "spawn", "kind": "warden", "id": "s2_b", "x": 1.0, "y": 1.0}, r)).is_empty()


func test_off_or_outside_the_snow_is_the_layout() -> void:
	var ram2: Dictionary = {"k": "spawn", "kind": "ram", "id": "s2_ram2", "x": 160.0, "y": -40.0}
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	assert_dict(R53Flow.placed(ram2, _room("trail"))).is_equal(ram2)
	assert_int(R53Flow.added(_chunk(11200.0), _room("trail"), 640.0).size()).is_equal(0)
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	R53Scope.force = 0
	assert_dict(R53Flow.placed(ram2, _room("trail"))).is_equal(ram2)
	assert_int(R53Flow.added(_chunk(11200.0), _room("trail"), 640.0).size()).is_equal(0)


func test_checkpoints_key_appends_to_the_room() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var r: SnowRoom = _room("ridge")
	R53Flow.apply(r, "snow", "ridge", {"checkpoints": [{"id": "cp_test", "x": 100.0, "y": 130.0}]})
	var ids: Array[String] = []
	for c: Dictionary in r._cp_list:
		ids.append(String(c.get("id", "")))
	assert_array(ids).contains(["cp_test"])
	assert_bool(FileAccess.file_exists("res://data/flow_r53/snow/ridge.json")).is_false()  # F-03 withdrawn (02:44): the layout already has cp_s5_yard
