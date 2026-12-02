extends GdUnitTestSuite
## Run 36 lane B item 2 (rule D6): a projectile shows where it will go before it can hit, and carries its own light.
##   * a WarnedShot does not move for `warn_f` ticks (>= WARN_MIN), predicts its landing point on the floor, and has a light source on itself and on the impact point;
##   * every shot type of the serpent's data has a warn >= the minimum;
##   * after the warn it flies and bursts on the floor.

var _parent: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	_parent = Node2D.new()
	_parent.name = "WarnedShotTestRoot"
	get_tree().root.add_child(_parent)


func after_test() -> void:
	if is_instance_valid(_parent):
		_parent.free()
	_parent = null
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func test_a_shot_warns_before_it_moves_and_shows_its_landing() -> void:
	var s: WarnedShot = WarnedShot.spawn(_parent, Vector2(100.0, 200.0), Vector2(1.5, -1.0), 0.034, 16, 1, null, 320.0, Rect2(-100, -200, 800, 700))
	await _wait(1)
	assert_bool(s.is_warning()).is_true()
	assert_vector(s.impact).is_not_equal(Vector2.ZERO)
	assert_float(s.impact.y).is_equal(320.0)
	assert_float(s.impact.x).is_greater(100.0)
	var at: Vector2 = s.global_position
	await _wait(s.warn_f - 2)
	assert_vector(s.global_position).is_equal(at)  # it has not moved: the flash is all there is
	var lights: int = 0
	for c: Node in s.get_children():
		if c.is_in_group(&"light_sources"):
			lights += 1
	assert_int(lights).override_failure_message("the shot and its impact point each carry a light").is_equal(2)
	await _wait(8)
	assert_vector(s.global_position).is_not_equal(at)  # now it flies


func test_a_shot_lands_where_it_showed() -> void:
	var s: WarnedShot = WarnedShot.spawn(_parent, Vector2(100.0, 250.0), Vector2(1.0, -0.6), 0.04, 14, 1, null, 320.0, Rect2(-100, -200, 800, 700))
	var want: float = s.impact.x
	var last_x: float = 0.0
	for _i: int in 400:
		await get_tree().physics_frame
		if not is_instance_valid(s) or s.is_queued_for_deletion():
			break
		last_x = s.global_position.x
	assert_float(absf(last_x - want)).override_failure_message("landed %.1f px from the shown glow" % absf(last_x - want)).is_less(6.0)


func test_every_shot_in_the_serpents_data_has_a_warn() -> void:
	RotSerpent._d36 = {}
	var d: Dictionary = RotSerpent.cfg()
	for id: String in ["burst", "burst_small"]:
		var j: Dictionary = (d.get("moves", {}) as Dictionary).get(id, d.get(id, {})) as Dictionary
		assert_int(int(j.get("warn_f", 0))).override_failure_message("%s warn_f" % id).is_greater_equal(WarnedShot.WARN_MIN)
	RotSerpent._d36 = {}
