extends GdUnitTestSuite
## Run 30 A: the ground fog (game/fx/ground_fog.gd) follows the hero (its newest wake point sits over his feet, the older ones fade) and
## F2 WORLD > R30 GROUND FOG OFF hides it (OFF = Run 29: no fog). The training ground carries one.

var _root: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GroundFog.register_f2()


func after_test() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	F2Tunables.clear_for_test()


func _fog_with_hero(at: Vector2) -> Array:
	_root = Node2D.new()
	add_child(_root)
	var h: Node2D = Node2D.new()
	h.add_to_group(&"hero")
	h.global_position = at
	_root.add_child(h)
	var fog: GroundFog = GroundFog.new()
	_root.add_child(fog)
	return [fog, h]


func test_the_wake_follows_the_hero_and_fades() -> void:
	var pair: Array = _fog_with_hero(Vector2(200, 320))
	var fog: GroundFog = pair[0] as GroundFog
	var h: Node2D = pair[1] as Node2D
	for i: int in 30:
		fog._physics_process(1.0 / 60.0)
		h.global_position.x += 2.0
	var newest: Vector4 = fog._ring[fog._head]
	assert_float(newest.x).is_equal_approx(h.global_position.x - 2.0, 0.01)
	assert_float(newest.y).is_equal_approx(300.0, 0.01)
	assert_float(newest.z).is_equal(1.0)
	var older: Vector4 = fog._ring[(fog._head + GroundFog.RING - 1) % GroundFog.RING]
	assert_float(older.z).override_failure_message("an older wake point fades").is_less(1.0)
	assert_float(older.x).is_less(newest.x)


func test_f2_off_hides_the_fog() -> void:
	var fog: GroundFog = _fog_with_hero(Vector2(100, 320))[0] as GroundFog
	fog._physics_process(1.0 / 60.0)
	assert_bool(fog.visible).is_true()
	F2Tunables.set_value(GroundFog.ROW, false)
	fog._physics_process(1.0 / 60.0)
	assert_bool(fog.visible).is_false()


func test_the_training_ground_has_fog() -> void:
	_root = (load("res://rooms/story/spaces/training.tscn") as PackedScene).instantiate() as Node2D
	add_child(_root)
	assert_object(_root.get_node_or_null(^"GroundFog")).is_not_null()
