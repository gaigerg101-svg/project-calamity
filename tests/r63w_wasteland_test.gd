extends GdUnitTestSuite
## Run 63 W (W4, WORLD > R63 WASTELAND; GG 1 Dec: "wastleland needs more enimies ... force up those walls and do mini gaughtlents"):
##   three sealed arenas on place44 (data/wasteland/r63_gauntlets.json) on SnowLock's rules; their walls stand on the walk line; 17 -> 31 foes;
##   an arena with nothing left to fight opens (he can always get out); OFF adds nothing. Every case pins R63 WASTELAND on its own side.

var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	R63Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, false)
	F2Tunables.set_value(CheatsPage.GOD, false)
	R63Gauntlet.on_override = -1
	R63Gauntlet.path_override = ""


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R63Gauntlet.on_override = -1
	R63Gauntlet.path_override = ""
	F2Tunables.end_test()


func _ground_top(x: float) -> float:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/wasteland/place44.json")) as Dictionary
	var best: float = INF
	for poly: Variant in d.get("ground", []) as Array:
		var pts: Array = poly as Array
		for i: int in pts.size() - 1:
			var a: Array = pts[i] as Array
			var b: Array = pts[i + 1] as Array
			if float(a[0]) != float(b[0]) and x >= minf(float(a[0]), float(b[0])) and x <= maxf(float(a[0]), float(b[0])):
				var y: float = float(a[1]) + (float(b[1]) - float(a[1])) * (x - float(a[0])) / (float(b[0]) - float(a[0]))
				best = minf(best, y)
	return best


func test_row_both_sides() -> void:
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, true)
	assert_bool(R63Gauntlet.on()).is_true()
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, false)
	assert_bool(R63Gauntlet.on()).is_false()


func test_three_arenas_on_the_walk_line() -> void:
	var list: Array = R63Gauntlet.read("place44")
	assert_int(list.size()).is_equal(3)
	var foes: int = 0
	for v: Variant in list:
		var G: Dictionary = v as Dictionary
		assert_float(float(G["x_in"])).is_less(float(G["trigger_x"]))
		assert_float(float(G["trigger_x"])).is_less(float(G["x_out"]) - 40.0)
		var cp: Array = G["cp"] as Array
		assert_float(float(cp[0])).is_greater(float(G["trigger_x"]))  # the checkpoint is INSIDE (a death never puts him outside)
		assert_float(float(cp[0])).is_less(float(G["x_out"]))
		for x: float in [float(G["x_in"]), float(G["x_out"])]:  # each wall stands on the ground (within 6 px of the floor the arena names)
			assert_float(absf(_ground_top(x) - float(G["floor_y"]))).override_failure_message("%s wall at %d off the ground" % [G["id"], int(x)]).is_less_equal(6.0)
		var waves: Array = G["waves"] as Array
		assert_int(waves.size()).is_between(2, 5)  # Run 64 W: 4-5 short waves (one or two foes each) read 30-37 s on K's meter; 2-3 read 11-26 s
		for w: Variant in waves:
			for s: Variant in w as Array:
				assert_bool(ResourceLoader.exists(WastelandItems.scene_path(String((s as Dictionary)["kind"])))).is_true()
				foes += 1
	var spawns: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/wasteland/spawns44.json")) as Dictionary)["spawns"] as Array
	assert_int(spawns.size() + foes + R63Gauntlet.read_adds("place44").size()).is_equal(36)  # 17 -> 36 on his line (Run 64 W: picket 2/2/1/1, lorry 1/1/1/1/1, valve 1/2/1/1/1, read 09:45 on K's meter at 30-37 s each) (the lorry's second wave one trooper: the no-god walk died twice there with a kite in it, 04:20)


class _Room extends Node2D:
	var rd: Dictionary = {"id": "t63"}
	var hero: Node2D = null
	var cam: PixelCamera = null
	var cps: Array[Vector2] = []

	func set_checkpoint(at: Vector2, _id: String) -> void:
		cps.append(at)


func _fake_room() -> _Room:
	var r: _Room = _Room.new()
	var h: Node2D = Node2D.new()
	h.name = "Hero"
	r.add_child(h)
	r.hero = h
	add_child(r)
	_room = r
	return r


func test_off_adds_nothing() -> void:
	var r: _Room = _fake_room()
	r.rd = {"id": "place44"}
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, false)
	assert_object(R63Gauntlet.attach(r)).is_null()


func test_an_arena_with_nothing_to_fight_opens() -> void:
	var p: String = "user://tests/r63w_g.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify({"t63": [{"id": "g", "x_in": 100, "trigger_x": 160, "x_out": 500, "floor_y": 320, "cp": [200, 320], "waves": [[{"kind": "no_such_kind", "x": 300}]]}]}))
	f.close()
	R63Gauntlet.path_override = p
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, true)
	var r: _Room = _fake_room()
	var g: R63Gauntlet = R63Gauntlet.attach(r)
	assert_object(g).is_not_null()
	r.hero.global_position = Vector2(40.0, 318.0)
	for i: int in 3:
		g._physics_process(1.0 / 60.0)
	r.hero.global_position = Vector2(200.0, 318.0)  # past the trigger: the walls close, a checkpoint inside
	for i: int in 400:
		g._physics_process(1.0 / 60.0)
	assert_array(g.log).contains(["close:g"])
	assert_bool(bool((g.gauntlets[0] as Dictionary)["done"])).is_true()
	assert_bool(r.cps.size() >= 1 and r.cps[0].x > 160.0).is_true()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
