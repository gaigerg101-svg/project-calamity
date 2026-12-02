extends GdUnitTestSuite
## Run 15 lane B: the camera kit fires for real. Run 14's critic measured 0 px of shake: the shake moved the camera's position, and Camera2D's room limits
## clamp the position, so in a room the size of the screen (the Chamber, the kit's test room) every shake was clamped away. The shake now rides on
## Camera2D.offset, which may pass the limits. These tests measure the screen centre the renderer uses, not the camera's own bookkeeping.

var _cam: PixelCamera = null
var _host: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	_host = Node2D.new()
	get_tree().root.add_child(_host)
	_cam = PixelCamera.new()
	_cam.room_rect = Rect2(0, 0, 640, 360)  # exactly one screen: the case that measured 0 px
	_cam.limit_left = 0
	_cam.limit_top = 0
	_cam.limit_right = 640
	_cam.limit_bottom = 360
	_host.add_child(_cam)
	_cam.make_current()
	_cam.clear_trauma()


func after_test() -> void:
	if is_instance_valid(_host):
		_host.queue_free()
	F2Tunables.end_test()


## The screen centre after one camera tick, as the renderer sees it.
func _tick_center() -> Vector2:
	_cam.snap_now()
	_cam.force_update_scroll()
	return _cam.get_screen_center_position()


func test_trauma_moves_the_screen_in_a_screen_sized_room() -> void:
	var rest: Vector2 = _tick_center()
	assert_vector(rest).is_equal(Vector2(320, 180))
	_cam.add_trauma(&"heavy", Vector2.RIGHT)
	var moved: float = 0.0
	for i: int in 30:
		moved = maxf(moved, (_tick_center() - rest).length())
	assert_float(moved).is_greater_equal(3.0)


func test_old_px_shake_moves_the_screen_too() -> void:
	var rest: Vector2 = _tick_center()
	_cam.shake(5, 12)
	var moved: float = 0.0
	for i: int in 12:
		moved = maxf(moved, (_tick_center() - rest).length())
	assert_float(moved).is_greater_equal(2.0)


func test_a_blow_from_the_left_shakes_right_first() -> void:
	var rest: Vector2 = _tick_center()
	_cam.add_trauma(&"heavy", Vector2.RIGHT)  # the blow travels right: it came from the left
	var first: Vector2 = _tick_center() - rest
	assert_float(first.x).is_greater(0.0)
	_cam.clear_trauma()
	for i: int in 20:
		_tick_center()
	_cam.add_trauma(&"heavy", Vector2.LEFT)
	var first_l: Vector2 = _tick_center() - rest
	assert_float(first_l.x).is_less(0.0)


func test_shake_is_whole_pixels_capped_and_settles() -> void:
	var rest: Vector2 = _tick_center()
	for i: int in 5:
		_cam.add_trauma(&"heavy", Vector2.RIGHT)  # stacked blows never pass the cap
	for i: int in 120:
		var d: Vector2 = _tick_center() - rest
		assert_float(absf(d.x)).is_less_equal(10.0)
		assert_float(absf(d.y)).is_less_equal(10.0)
		assert_float(d.x).is_equal(roundf(d.x))
		assert_float(d.y).is_equal(roundf(d.y))
	assert_vector(_tick_center()).is_equal(rest)  # it dies out and the view is exactly home
