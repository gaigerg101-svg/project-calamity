extends GdUnitTestSuite
## Run 56 lane A: the Mill Yard's pieces answer a blow (REBUILD 16:50; game/world/r56/r56_anim.gd). A bare room with lane T's names (each piece a
## Node2D with a ColorRect "Grey") and a stand-in "R56Yard" that emits T's two signals:
##   * father's post knocks 2 px away from him and settles back to rest within 10 ticks (whole pixels);
##   * the rotten barrier steps to its cracked state on the first blow and to its broken state when the gate opens;
##   * the wolf sack swings away from his kick (its bag's position only, whole pixels), its rope is drawn from the pivot to the bag, and it
##     comes back to rest;
##   * a room with none of the names gets no driver (nothing is added).


class _Room extends Node2D:
	var hero: Node2D = null


class _Yard extends Node:
	signal piece_struck(piece: String, count: int)
	signal gate_opened(gate: String)


var _room: _Room = null


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R56Anim.last_driver = null


func _piece(name_: String, at: Vector2, size: Vector2) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = name_
	n.position = at
	var g: ColorRect = ColorRect.new()
	g.name = "Grey"
	g.size = size
	g.position = Vector2(-size.x * 0.5, -size.y)
	n.add_child(g)
	_room.add_child(n)
	return n


func _build() -> _Yard:
	_room = _Room.new()
	_room.name = "YardRoom"
	add_child(_room)
	var h: Node2D = Node2D.new()
	h.name = "Hero"
	h.position = Vector2(100.0, 320.0)
	_room.add_child(h)
	_room.hero = h
	_piece("FatherPost", Vector2(160.0, 320.0), Vector2(10.0, 60.0))
	_piece("RottenBarrier", Vector2(240.0, 320.0), Vector2(16.0, 96.0))
	var wolf: Node2D = _piece("WolfSack", Vector2(320.0, 200.0), Vector2(40.0, 120.0))
	var bag: Node2D = Node2D.new()
	bag.name = "Bag"
	bag.position = Vector2(0.0, 56.0)
	var bg: ColorRect = ColorRect.new()
	bg.name = "Grey"
	bg.size = Vector2(18.0, 30.0)
	bg.position = Vector2(-9.0, 0.0)
	bag.add_child(bg)
	wolf.add_child(bag)
	var y: _Yard = _Yard.new()
	y.name = "R56Yard"
	_room.add_child(y)
	return y


func _tick(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func test_the_post_knocks_away_from_him_and_settles() -> void:
	var y: _Yard = _build()
	var drv: Node = R56Anim.yard(_room)
	assert_object(drv).is_not_null()
	y.piece_struck.emit("FatherPost", 1)
	var most: float = 0.0
	for _i: int in 12:
		await _tick(1)
		var o: Vector2 = drv.call(&"offset_of", "FatherPost")
		most = maxf(most, o.x)
		assert_float(o.x).override_failure_message("whole pixels").is_equal(roundf(o.x))
	assert_float(most).override_failure_message("it jumps 2 px away from him (he is on its left)").is_equal(2.0)
	var o2: Vector2 = drv.call(&"offset_of", "FatherPost")
	assert_float(o2.length()).override_failure_message("settled back to rest").is_equal(0.0)


func test_the_rotten_barrier_cracks_then_breaks_when_the_gate_opens() -> void:
	var y: _Yard = _build()
	var drv: Node = R56Anim.yard(_room)
	assert_int(int(drv.call(&"state_of", "RottenBarrier"))).is_equal(0)
	y.piece_struck.emit("RottenBarrier", 1)
	assert_int(int(drv.call(&"state_of", "RottenBarrier"))).override_failure_message("cracked after the first blow").is_equal(1)
	y.gate_opened.emit("RottenBarrier")
	await _tick(2)
	assert_int(int(drv.call(&"state_of", "RottenBarrier"))).override_failure_message("it falls over first (two baked in-betweens)").is_equal(1)
	await _tick(8)
	assert_int(int(drv.call(&"state_of", "RottenBarrier"))).override_failure_message("then lies broken").is_equal(2)


func test_the_wolf_sack_swings_away_from_a_kick_on_its_rope_and_comes_back() -> void:
	var y: _Yard = _build()
	var drv: Node = R56Anim.yard(_room)
	var bag: Node2D = _room.find_child("Bag", true, false) as Node2D
	var rope: Node2D = _room.find_child("R56Rope", true, false) as Node2D
	assert_object(rope).override_failure_message("a rope is drawn from the gantry's pivot to the bag").is_not_null()
	y.piece_struck.emit("WolfSack", 1)
	var far: float = 0.0
	for _i: int in 40:
		await _tick(1)
		far = maxf(far, bag.position.x)
		assert_float(bag.position.x).override_failure_message("whole pixels").is_equal(roundf(bag.position.x))
	assert_float(far).override_failure_message("it swings away from him (to the right)").is_greater_equal(6.0)
	assert_float((rope.get(&"b") as Vector2).y).override_failure_message("the rope reaches the bag's top").is_greater(40.0)
	await _tick(900)
	assert_float(absf(bag.position.x)).override_failure_message("it comes back to hang still").is_less_equal(1.0)


func test_a_room_without_the_yards_names_gets_nothing() -> void:
	_room = _Room.new()
	add_child(_room)
	var before: int = _room.get_child_count()
	assert_object(R56Anim.yard(_room)).is_null()
	assert_int(_room.get_child_count()).is_equal(before)
