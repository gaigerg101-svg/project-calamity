extends GdUnitTestSuite
## Run 48 lane F: F2 CAMERA > R48 SETTLE (OFF until the lead's look). In the finale's room a 1 px y move that reverses the last move (or starts
## from rest) waits until it is asked 3 ticks in a row; a 2 px move or one continuing the last goes at once. Row OFF, or any other room: the
## view's y is Run 47's exactly. Here the filter is fed the y the follow step produced, tick by tick (feedback included: a held tick keeps _y).

var _cams: Array[PixelCamera] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()


func after_test() -> void:
	for c: PixelCamera in _cams:
		if is_instance_valid(c):
			c.free()
	_cams = []
	F2Tunables.end_test()


## A camera outside the tree (nothing ticks it); in_finale forces the room lookup's answer.
func _cam(in_finale: bool) -> PixelCamera:
	var c: PixelCamera = PixelCamera.new()
	c._r48_on_room = 1 if in_finale else 0
	_cams.append(c)
	return c


## Feed `asked` (the y the follow step left in _y each tick) and return the y the view keeps each tick.
func _feed(c: PixelCamera, start: int, asked: Array[int]) -> Array[int]:
	c._y = start
	c._r48_settle_y()  # the first tick starts the filter where the view is
	var out: Array[int] = []
	for a: int in asked:
		c._y = a
		c._r48_settle_y()
		out.append(c._y)
	return out


func test_a_one_pixel_shiver_is_held_in_the_finale_with_the_row_on() -> void:
	F2Tunables.set_value(F2Tunables.R48_SETTLE, true)
	var c: PixelCamera = _cam(true)
	# the Run 47 limit cycle: +1 -1 +1 -1 around 100
	var out: Array[int] = _feed(c, 100, [101, 100, 101, 100, 101, 100, 101, 100])
	assert_array(out).is_equal([100, 100, 100, 100, 100, 100, 100, 100])
	assert_int(c.r48_held).is_equal(4)


func test_a_real_move_follows_a_two_pixel_step_at_once_and_a_slow_pan_after_three_ticks() -> void:
	F2Tunables.set_value(F2Tunables.R48_SETTLE, true)
	var c: PixelCamera = _cam(true)
	assert_array(_feed(c, 100, [103])).is_equal([103])  # 2 px or more: at once
	var d: PixelCamera = _cam(true)
	# a slow pan from rest, 1 px asked each tick: held twice, then it moves and keeps moving every tick
	var out: Array[int] = _feed(d, 200, [201, 201, 201, 202, 203, 204])
	assert_array(out).is_equal([200, 200, 201, 202, 203, 204])
	# and a real reversal (asked three ticks in a row) is followed
	assert_array(_feed(d, 204, [203, 203, 203, 202])).is_equal([204, 204, 203, 202])


func test_row_off_or_another_room_is_run_47_exactly() -> void:
	var asked: Array[int] = [101, 100, 101, 100, 102, 101, 101, 100]
	F2Tunables.set_value(F2Tunables.R48_SETTLE, false)
	assert_array(_feed(_cam(true), 100, asked)).is_equal(asked)
	F2Tunables.set_value(F2Tunables.R48_SETTLE, true)
	assert_array(_feed(_cam(false), 100, asked)).is_equal(asked)


func test_a_beat_pan_is_never_held() -> void:
	F2Tunables.set_value(F2Tunables.R48_SETTLE, true)
	var c: PixelCamera = _cam(true)
	c._beat_on = true
	var asked: Array[int] = [101, 100, 101, 100]
	assert_array(_feed(c, 100, asked)).is_equal(asked)
