extends GdUnitTestSuite
## Run 27 lane W: the story spaces (rooms/story/spaces/<home|street|cliff>.tscn, StorySpace) give S's spar room and T's scenes what they
## read: the markers by name, a floor at the walk line with walls at the ends (the cliff: the floor ends at the Edge, open beyond), the
## pictures, and the far layer's parallax on the camera's left edge (the Trials rule).

const SPACES: Array[String] = ["home", "street", "cliff"]
const MARKS: Dictionary = {"home": ["HeroSpot", "SerenSpot", "CorvinSpot", "Door", "LampLight", "CamLeft", "CamRight", "FloorY"],
	"street": ["HeroSpot", "SerenSpot", "Door", "CamLeft", "CamRight", "FloorY"],
	"cliff": ["HeroSpot", "SerenSpot", "Edge", "CamLeft", "CamRight", "CamDrop", "FloorY"]}

var _world: Node2D


func before_test() -> void:
	for n: Node in get_tree().root.get_children():
		if String(n.name).begins_with("R27WSpace"):
			get_tree().root.remove_child(n)
			n.free()


func after_test() -> void:
	if is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _load(id: String) -> StorySpace:
	_world = Node2D.new()
	_world.name = "R27WSpace_" + id
	get_tree().root.add_child(_world)
	var sp: StorySpace = (load("res://rooms/story/spaces/%s.tscn" % id) as PackedScene).instantiate() as StorySpace
	_world.add_child(sp)
	return sp


func _solid_at(p: Vector2) -> bool:
	var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = Actor.L_WORLD
	return not _world.get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


func test_markers_floor_and_art() -> void:
	for id: String in SPACES:
		var sp: StorySpace = _load(id)
		for m: String in MARKS[id] as Array:
			assert_object(sp.get_node_or_null(NodePath(m))).override_failure_message("%s lacks %s" % [id, m]).is_not_null()
		assert_int(int(sp.spot(&"FloorY").y)).is_equal(sp.floor_y)
		assert_bool(sp.layers.has(&"play")).override_failure_message(id + ": no play picture").is_true()
		assert_object(sp.get_node_or_null(^"Floor")).is_not_null()
		await get_tree().physics_frame
		await get_tree().physics_frame
		var hx: float = sp.spot(&"HeroSpot").x
		assert_bool(_solid_at(Vector2(hx, float(sp.floor_y) + 4.0))).override_failure_message(id + ": no floor under HeroSpot").is_true()
		assert_bool(_solid_at(Vector2(hx, float(sp.floor_y) - 4.0))).override_failure_message(id + ": solid above the walk line").is_false()
		assert_bool(_solid_at(Vector2(-8.0, 200.0))).override_failure_message(id + ": no left wall").is_true()
		if id == "cliff":
			var ex: float = sp.spot(&"Edge").x
			assert_bool(_solid_at(Vector2(ex + 20.0, float(sp.floor_y) + 4.0))).override_failure_message("cliff: floor past the Edge").is_false()
			assert_bool(sp.has_node(^"SkyLayer")).is_true()
		else:
			assert_bool(_solid_at(Vector2(float(sp.room_w) + 8.0, 200.0))).override_failure_message(id + ": no right wall").is_true()
		after_test()


func test_street_far_parallax_follows_the_camera() -> void:
	var sp: StorySpace = _load("street")
	var cam: Camera2D = Camera2D.new()
	_world.add_child(cam)
	cam.make_current()
	cam.global_position = Vector2(320.0, 180.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var x0: float = sp.layers[&"far"].position.x
	cam.global_position = Vector2(480.0, 180.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var x1: float = sp.layers[&"far"].position.x
	var pw: float = float(sp.plates[&"far"])
	var want: float = roundf(160.0 * (1.0 - (pw - 640.0) / (float(sp.room_w) - 640.0)))
	assert_float(x1 - x0).is_equal(want)
	assert_float(sp.layers[&"play"].position.x).is_equal(0.0)
