extends GdUnitTestSuite
## Run 31 A: LightShaft (game/fx/light_shaft.gd) builds one wedge from its position along `dir`, reaching `length_px`, and follows
## F2 WORLD > R30 WINDOW LIGHT (OFF: hidden).

var _root: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	WindowShafts.register_f2()


func after_test() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	F2Tunables.clear_for_test()


func test_one_wedge_reaching_its_length() -> void:
	var s: LightShaft = LightShaft.new()
	s.position = Vector2(120, -40)
	s.dir = Vector2(0, 1)
	s.length_px = 300.0
	_root = s
	add_child(s)
	assert_object(s.beam).is_not_null()
	var lowest: float = -1.0e9
	for v: Vector2 in s.beam.polygon:
		lowest = maxf(lowest, v.y)
	assert_float(lowest).is_equal_approx(300.0, 0.5)
	F2Tunables.set_value(WindowShafts.ROW, false)
	s._physics_process(1.0 / 60.0)
	assert_bool(s.visible).is_false()
	F2Tunables.set_value(WindowShafts.ROW, true)
	s._physics_process(1.0 / 60.0)
	assert_bool(s.visible).is_true()
