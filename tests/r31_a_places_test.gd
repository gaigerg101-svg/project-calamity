extends GdUnitTestSuite
## Run 31 A (GG notes 3-4): F2 WORLD > R31 FIRST ACT PLACES ON swaps home28 -> home31 and training -> training31; OFF = Run 30's ids. The
## yard course's geometry is the contract agreed with lane S: every marker S reads exists, each step's solid sits under its marker, and the
## two pits are real holes in the floor (a body dropped in them falls below the floor line).

const S_MARKERS: Array[String] = ["Door", "HeroSpot", "SerenSpot", "FloorY", "CamLeft", "CamRight", "RiverSpot", "StepA", "StepB", "StepC",
	"StepD", "DummyPivot", "PostSpot", "StepF", "SackSpot", "SparSpot", "RetryB", "RetryD", "LoreSpot_yard1", "LoreSpot_yard2"]
const HOME_MARKERS: Array[String] = ["FloorY", "HeroSpot", "CorvinSpot", "Door", "DoorYard", "HomeCot", "HomeWindow", "HomeChest",
	"HomePortrait", "LoreSpot_home", "CamLeft", "CamRight"]

var _root: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R31Places.register_f2()


func after_test() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	F2Tunables.clear_for_test()


func _space(id: String) -> Node2D:
	_root = (load("res://rooms/story/spaces/%s.tscn" % id) as PackedScene).instantiate() as Node2D
	add_child(_root)
	return _root


func _m(n: String) -> Vector2:
	var m: Node2D = _root.get_node_or_null(NodePath(n)) as Node2D
	assert_object(m).override_failure_message("missing marker " + n).is_not_null()
	return m.position if m != null else Vector2.ZERO


func _solid_at(p: Vector2) -> bool:
	var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = Actor.L_WORLD
	return not _root.get_world_2d().direct_space_state.intersect_point(q, 4).is_empty()


func test_the_row_swaps_the_spaces() -> void:
	F2Tunables.set_value(R31Places.ROW, true)
	assert_str(R31Places.space_id("home28")).is_equal("home31")
	assert_str(R31Places.space_id("training")).is_equal("training31")
	assert_str(R31Places.space_id("town")).is_equal("town")
	F2Tunables.set_value(R31Places.ROW, false)
	assert_str(R31Places.space_id("home28")).is_equal("home28")
	assert_str(R31Places.space_path("training")).is_equal("res://rooms/story/spaces/training.tscn")


func test_the_yard_course_matches_the_contract() -> void:
	_space("training31")
	for n: String in S_MARKERS:
		_m(n)
	assert_object(_root.get_node_or_null(^"DummyPivot/Dummy")).is_not_null()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fy: float = _m("FloorY").y
	# each step's top: solid just under its marker, open just above it
	for n: String in ["StepA", "StepC", "StepD", "StepF"]:
		var p: Vector2 = _m(n)
		assert_bool(_solid_at(p + Vector2(0, 2))).override_failure_message(n + " has no solid under it").is_true()
		assert_bool(_solid_at(p + Vector2(0, -2))).override_failure_message(n + " is buried").is_false()
	# the heights the lessons need: a low step (<= 24), a held-jump ledge (>= 56: a tap's ~40 px can't, the held 80 can)
	assert_float(fy - _m("StepA").y).is_less_equal(24.0)
	assert_float(fy - _m("StepC").y).is_between(56.0, 72.0)
	# the pits: floor before and after, a hole inside (the ditch at StepB, the dummy's pit under the pivot)
	assert_bool(_solid_at(Vector2(_m("StepB").x - 6, fy + 4))).is_true()
	assert_bool(_solid_at(Vector2(_m("StepB").x + 30, fy + 4))).is_false()
	assert_bool(_solid_at(Vector2(_m("DummyPivot").x, fy + 4))).is_false()
	assert_bool(_solid_at(Vector2(_m("DummyPivot").x, fy + 130))).override_failure_message("no catch floor under the pit").is_true()
	assert_bool(_solid_at(Vector2(_m("SparSpot").x, fy + 4))).is_true()


func test_the_home_is_one_cottage_with_both_doors() -> void:
	_space("home31")
	for n: String in HOME_MARKERS:
		_m(n)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fy: float = _m("FloorY").y
	assert_float(_m("DoorYard").x).is_less(_m("HomeCot").x)
	assert_float(_m("Door").x).is_greater(_m("CorvinSpot").x)
	var chest: Vector2 = _m("HomeChest")
	assert_bool(_solid_at(chest + Vector2(0, 2))).override_failure_message("the chest is not solid").is_true()
	assert_float(fy - chest.y).is_between(16.0, 32.0)
	# nothing solid on the walk between the doors except the chest
	for x: int in range(int(_m("DoorYard").x), int(_m("Door").x), 8):
		if absf(float(x) - chest.x) > 24.0:
			assert_bool(_solid_at(Vector2(x, fy - 8))).override_failure_message("solid at x %d" % x).is_false()
