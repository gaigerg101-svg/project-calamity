extends GdUnitTestSuite
## Run 53 lane F (J-09, ANSWERS 2 / 4): WORLD > R53 FLOW in the Snow scope: the view's y moves at most 8 px a tick beyond his own step, then
## eases out (8, 6, 4, 3, 2); a fall it follows at his speed is never held back; a beat or a boss focus is never touched; row OFF or outside the
## Snow scope: the follow's y exactly (Run 52). The cap is fed the y the follow produced, tick by tick (a camera outside the tree: nothing ticks it).

var _cams: Array[PixelCamera] = []
var _force0: int = -1


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r53()
	_force0 = R53Scope.force
	R53Scope.force = 1  # the Snow


func after_test() -> void:
	for c: PixelCamera in _cams:
		if is_instance_valid(c):
			c.free()
	_cams = []
	R53Scope.force = _force0
	F2Tunables.end_test()


func _cam() -> PixelCamera:
	var c: PixelCamera = PixelCamera.new()
	_cams.append(c)
	return c


## Feeds per tick from y0: the first tick's y is `first` (Run 20's carry), the later ones the eased follow toward `goal` (PixelCamera._follow,
## follow_y 0.12, max 12) from where the view is; `hero` = his y per tick (the first entry only teaches the cap his last y). Returns the view's y.
func _feed(c: PixelCamera, y0: int, first: int, ticks: int, hero: Array[float], goal: float) -> Array[int]:
	var out: Array[int] = []
	var y: int = y0
	c.r53_cap_y(y, hero[0], goal)
	for i: int in ticks:
		c._y = first if i == 0 else c._follow(y, goal, 0.12, 12)
		y = c.r53_cap_y(y, hero[mini(i + 1, hero.size() - 1)], goal)
		c._y = y
		out.append(y)
	return out


func test_landing_rebaseline_is_capped_then_eases_out() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	# the observer's J-09 (snow_s1 t 1999): he lands (+5 px, then still), the anchor re-baselines 24 px up and Run 20's carry rode it in ONE tick
	var out: Array[int] = _feed(c, 100, 76, 7, [95.0, 100.0], 76.0)
	assert_array(out).is_equal([92, 86, 82, 79, 77, 76, 76])
	assert_int(c.r53_capped).is_equal(1)


func test_a_fall_is_followed_at_his_speed() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	# he falls 11 px a tick and the carry moves the view 11: never held back (the cap is his step + 1)
	var out: Array[int] = []
	var y: int = 0
	c.r53_cap_y(y, 0.0, 60.0)
	for i: int in 3:
		c._y = y + 11
		y = c.r53_cap_y(y, float(11 * (i + 1)), 60.0)
		c._y = y
		out.append(y)
	assert_array(out).is_equal([11, 22, 33])
	assert_int(c.r53_capped).is_equal(0)


func test_row_off_or_outside_the_snow_is_run_52_exactly() -> void:
	var run52: Array[int] = [76, 76, 76]  # the carry's one-tick -24, then the follow sits on the goal
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	assert_array(_feed(_cam(), 100, 76, 3, [95.0, 100.0], 76.0)).is_equal(run52)
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	R53Scope.force = 0  # the Hall, the Forest, anywhere else
	assert_array(_feed(_cam(), 100, 76, 3, [95.0, 100.0], 76.0)).is_equal(run52)
	F2Tunables.set_value(F2Tunables.R53_FLOW_BEGIN, false)  # R58: ON by default since Run 58; this case proves its OFF side (pinned)
	R53Scope.force = 2  # the BEGIN route reads R53 FLOW BEGIN (OFF)
	assert_array(_feed(_cam(), 100, 76, 3, [95.0, 100.0], 76.0)).is_equal(run52)


func test_a_beat_or_a_boss_focus_is_never_touched() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var run52: Array[int] = [76, 76]
	var c: PixelCamera = _cam()
	c._beat_on = true
	assert_array(_feed(c, 100, 76, 2, [95.0, 100.0], 76.0)).is_equal(run52)
	var d: PixelCamera = _cam()
	var boss: Node2D = Node2D.new()
	d.focus = boss
	assert_array(_feed(d, 100, 76, 2, [95.0, 100.0], 76.0)).is_equal(run52)
	boss.free()


func test_a_far_goal_catches_up_8_px_a_tick() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	# a respawn or a warp (the goal 300 px off, his own step a warp): 8 px a tick (the lead's rule), eased out after
	var out: Array[int] = _feed(_cam(), 400, 388, 2, [395.0, 100.0], 100.0)
	assert_int(out[0]).is_equal(392)


func test_a_hurt_shakes_only_where_flow_acts() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	get_tree().root.add_child(c)
	Events.hero_hurt.emit(Vector2.ZERO, 1)
	assert_int(c.r53_hurt_shakes).is_equal(1)
	assert_int(c.shake_amp()).is_equal(2)
	R53Scope.force = 0
	Events.hero_hurt.emit(Vector2.ZERO, 1)
	assert_int(c.r53_hurt_shakes).is_equal(1)
	R53Scope.force = 1
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	Events.hero_hurt.emit(Vector2.ZERO, 1)
	assert_int(c.r53_hurt_shakes).is_equal(1)


func test_climbs_and_drops_frame_ahead() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	c.r53_frame_shift(300.0, true)  # stands on a floor at y 300
	c.r53_frame_shift(260.0, false)  # jumps
	var shift: float = c.r53_frame_shift(250.0, true)  # lands 50 px higher: climbing
	assert_float(shift).is_equal(-1.0)
	for i: int in 60:
		c.r53_frame_shift(250.0, true)
	assert_int(c.r53_frame_off).is_equal(-PixelCamera.R53_CLIMB_PX)  # the view frames R53_CLIMB_PX above, eased 1 px a tick
	c.r53_frame_shift(290.0, false)
	c.r53_frame_shift(320.0, true)  # lands 70 px lower: dropping
	for i: int in 100:
		c.r53_frame_shift(320.0, true)
	assert_int(c.r53_frame_off).is_equal(PixelCamera.R53_CLIMB_PX)
	for i: int in PixelCamera.R53_LEVEL_F + 60:
		c.r53_frame_shift(320.0, true)  # level ground: back to the middle
	assert_int(c.r53_frame_off).is_equal(0)


func test_framing_is_zero_off_or_outside_the_snow() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	var c: PixelCamera = _cam()
	c.r53_frame_shift(300.0, true)
	c.r53_frame_shift(260.0, false)
	for i: int in 30:
		assert_float(c.r53_frame_shift(250.0, true)).is_equal(0.0)
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	R53Scope.force = 0
	for i: int in 30:
		assert_float(c.r53_frame_shift(200.0, true)).is_equal(0.0)
	assert_int(c.r53_frame_off).is_equal(0)


func test_a_beat_letting_go_glides_instead_of_snapping() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	c._beat_on = true
	c._beat_pos = Vector2i(6680, 180)
	c.r53_glide()  # the death beat holds the view at the pit
	c._beat_on = false  # the respawn lets go: the follow is 109 px on
	c._x = 6789
	c._y = 180
	var seen: Array[int] = []
	for i: int in 14:
		c.offset = Vector2.ZERO  # snap_now's own offset (no shake)
		c.r53_glide()
		seen.append(int(c.offset.x) + 6789)
	assert_int(c.r53_glides).is_equal(1)
	assert_int(seen[0]).is_equal(6680)  # the first drawn tick is where the view was
	for i: int in range(1, seen.size()):
		assert_int(absi(seen[i] - seen[i - 1])).is_less_equal(20)  # never a one-tick jump
	assert_int(seen[seen.size() - 1]).is_equal(6789)


func test_no_glide_off_or_outside_the_snow() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	var c: PixelCamera = _cam()
	c._beat_on = true
	c._beat_pos = Vector2i(6680, 180)
	c.r53_glide()
	c._beat_on = false
	c._x = 6789
	c._y = 180
	c.offset = Vector2.ZERO
	c.r53_glide()
	assert_float(c.offset.x).is_equal(0.0)
	assert_int(c.r53_glides).is_equal(0)


func test_a_far_jump_stays_a_cut() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	c._x = 1000
	c._y = 180
	c.r53_glide()
	c._x = 2400  # a far checkpoint: a cut, as in Run 52
	c.offset = Vector2.ZERO
	c.r53_glide()
	assert_float(c.offset.x).is_equal(0.0)
	assert_int(c.r53_glides).is_equal(0)


func test_a_beat_letting_go_glides_from_8_px() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	c._beat_on = true
	c._beat_pos = Vector2i(958, 192)
	c.r53_glide()
	c._beat_on = false  # the beat's snap back: 12 px
	c._x = 958
	c._y = 180
	c.offset = Vector2.ZERO
	c.r53_glide()
	assert_int(c.r53_glides).is_equal(1)
	assert_float(c.offset.y).is_equal(12.0)
	c._y = 168  # the follow's own 12 px step later: never glided
	c.offset = Vector2.ZERO
	for i: int in 6:
		c.r53_glide()
	assert_int(c.r53_glides).is_equal(1)


func test_a_far_catch_up_never_outruns_the_follow() -> void:
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	var c: PixelCamera = _cam()
	# the lead's Build 1 look (trail t 10336): the goal 250 px above after the hook, he rises 6 px a tick, the carry + follow asked 18
	var y: int = 400
	c.r53_cap_y(y, 160.0, 150.0)
	var steps: Array[int] = []
	for i: int in 4:
		c._y = y - 18
		var ny: int = c.r53_cap_y(y, 160.0 - 6.0 * float(i + 1), 150.0)
		steps.append(y - ny)
		y = ny
	assert_array(steps).is_equal([14, 14, 14, 14])  # his 6 + 8: never more than 8 px a tick beyond his own step
