extends GdUnitTestSuite
## Run 61 lane B (GG live 13:36: "the ring should be bigger where even if your a little off it might snap to that area"): FEEL > R61 FEEL's ring snap.
## A press 40 px off a ring hooks it; 120 px off does not; no ring = the free hook along the aim. OFF: the aim as is (the 40 px press misses it).
## Pins: R61 FEEL on both sides; the ring and the hero are this suite's own nodes, freed in after_test.

var _host: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	R61BFeel.register_f2()
	R61BFeel.snaps = 0


func after_test() -> void:
	if is_instance_valid(_host):
		_host.free()
	_host = null
	F2Tunables.end_test()


func _ring_at(p: Vector2) -> SnowHook:
	_host = Node2D.new()
	get_tree().root.add_child(_host)
	var r: SnowHook = SnowHook.new()
	r.position = p
	_host.add_child(r)
	return r


## The throw's direction from (0, 0) toward a cursor `off` px to the right of a ring 200 px up.
func _dir(feel: bool, off: float, with_ring: bool) -> Vector2:
	F2Tunables.set_value(R61Scope.ROW_FEEL, feel)
	if with_ring:
		_ring_at(Vector2(0.0, -200.0))
	var cursor: Vector2 = Vector2(off, -200.0)
	return R61BFeel.ring_snap(get_tree(), Vector2.ZERO, cursor.normalized(), cursor, 300.0, null)


func test_40_px_off_hooks_the_ring() -> void:
	var d: Vector2 = _dir(true, 40.0, true)
	assert_float(d.x).is_equal_approx(0.0, 0.001)  # straight at the ring
	assert_int(R61BFeel.snaps).is_equal(1)


func test_120_px_off_does_not() -> void:
	var d: Vector2 = _dir(true, 120.0, true)
	assert_float(d.x).is_greater(0.4)  # the aim as he gave it (31 degrees off: past 18)
	assert_int(R61BFeel.snaps).is_equal(0)


func test_no_ring_is_the_free_hook() -> void:
	var d: Vector2 = _dir(true, 40.0, false)
	assert_float(d.x).is_greater(0.15)
	assert_int(R61BFeel.snaps).is_equal(0)


func test_row_off_the_aim_is_unchanged() -> void:
	var d: Vector2 = _dir(false, 40.0, true)
	assert_float(d.x).is_greater(0.15)
	assert_int(R61BFeel.snaps).is_equal(0)
