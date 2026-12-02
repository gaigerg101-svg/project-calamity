extends GdUnitTestSuite
## Run 16 lane E: the fall's movement rules (docs/design/FINALE_WORLD.md section 7: E2, E6, E7, E8, E11), in the real fall room with the real hero,
## real physics and real input. GG: "focus more time on the falling movement so the gameplay is fun and polished, not gimmicky and unfair."
##   E2   the rest line: left alone he settles part-way down the box with more room below him than above; the view leads the fall in a bigger box
##   E6   steering answers at once: full speed in 8 ticks, an opposite press stops him in 4, letting go stops him in 10
##   E7   the speeds stay readable: sink at most 110 px/s, a dive at most 280 px/s
##   E8   fast-fall is optional: without Down he still reaches a foothold (it comes to him)
##   E11  a foothold that reaches his feet takes him on that tick and carries him with no jitter

const LAB: String = "res://rooms/finale/fall_lab.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FallLab
var _hero: Hero
var _frame: FallFrame


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_frame = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## One tick, then the frame that draws it: what the picture shows (a slab's node is one step ahead of its body between a tick and its frame;
## proofs/r16/e/ride_sheet.png: his feet sit on the line in every drawn frame).
func _drawn() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame


func _top(p: FallDebris) -> float:
	return p.global_position.y


func _load(at: Vector2 = Vector2(320.0, 110.0), scroll: bool = false) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	_room = (load(LAB) as PackedScene).instantiate() as FallLab
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_frame = _room.frame
	_hero.global_position = at
	_hero.set_state(&"air")
	_room.turret.enabled = false
	_room.field.paused = not scroll
	await _wait(2)


# ------------------------------------------------------------------ E2: the rest line
func test_left_alone_he_settles_on_the_rest_line_with_more_room_below() -> void:
	await _load(Vector2(320.0, 100.0))
	var line: float = _frame.rest_line_y()
	assert_float(line).is_equal(151.0)  # 42% of 360
	var peak: float = 0.0
	for i: int in 150:
		await _wait(1)
		peak = maxf(peak, _hero.velocity.y)
		assert_float(_hero.global_position.y).override_failure_message("he sank past the rest line at tick %d: y %.1f" % [i, _hero.global_position.y]).is_less(line + 3.0)
	assert_float(peak).override_failure_message("E7: the sink went over its cap: %.1f" % peak).is_less_equal(110.5)
	assert_float(_hero.global_position.y).is_between(line - 2.0, line + 2.0)
	assert_float(absf(_hero.velocity.y)).is_less(13.0)
	var above: float = _hero.global_position.y - Hero.BODY_H - _frame.box.position.y  # px of screen over his head
	var below: float = _frame.box.end.y - _hero.global_position.y  # px of screen under his feet
	assert_float(below).override_failure_message("E2: more room below than above: above %.0f below %.0f" % [above, below]).is_greater(above * 1.5)


func test_he_holds_still_on_the_line_for_seconds() -> void:
	await _load(Vector2(320.0, 151.0))
	await _wait(30)
	var lo: float = 9999.0
	var hi: float = -9999.0
	for i: int in 180:
		await _wait(1)
		lo = minf(lo, _hero.global_position.y)
		hi = maxf(hi, _hero.global_position.y)
	assert_float(hi - lo).override_failure_message("he bobs on the rest line: %.2f px" % (hi - lo)).is_less(1.01)


func test_a_dive_still_reaches_the_updraft_and_he_drifts_back_up() -> void:
	await _load(Vector2(320.0, 151.0))
	Input.action_press(&"move_down")
	var top_speed: float = 0.0
	for i: int in 70:
		await _wait(1)
		top_speed = maxf(top_speed, _hero.velocity.y)
	Input.action_release(&"move_down")
	assert_float(top_speed).is_equal_approx(280.0, 1.0)  # E7
	assert_int(_frame.count(&"updraft")).override_failure_message("a dive must still reach the updraft at the bottom").is_greater(0)
	var y_low: float = _hero.global_position.y
	assert_float(y_low).is_greater(250.0)
	await _wait(300)
	assert_float(_hero.global_position.y).override_failure_message("he never drifted back to the rest line: y %.1f" % _hero.global_position.y).is_between(149.0, 153.0)


func test_rest_line_off_is_the_old_sink() -> void:
	await _load(Vector2(320.0, 150.0))
	F2Tunables.set_value(FallFrame.REST_ROW, false)
	await _wait(70)
	assert_float(_hero.velocity.y).is_equal_approx(110.0, 0.6)


func test_a_flare_and_a_jump_still_rise_from_below_the_line() -> void:
	await _load(Vector2(320.0, 260.0))
	await _wait(10)
	var y0: float = _hero.global_position.y
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_float(_hero.velocity.y).is_less(-200.0)
	await _wait(20)
	assert_float(_hero.global_position.y).override_failure_message("the flare must rise as high as before").is_less(y0 - 45.0)


# ------------------------------------------------------------------ E2: the view leads the fall
func test_the_view_goal_keeps_most_of_the_screen_below_him() -> void:
	await _load(Vector2(320.0, 151.0))
	var view: Vector2 = Vector2(640.0, 360.0)
	assert_vector(_frame.view_goal(view)).is_equal(Vector2(320.0, 180.0))  # a box the size of the screen: its middle, as ever
	_frame.box = Rect2(2736.0, 960.0, 960.0, 480.0)  # FINALE_WORLD.md: the fall box
	for y: float in [1000.0, 1100.0, 1162.0, 1200.0, 1300.0, 1420.0]:
		_hero.global_position = Vector2(3000.0, y)
		var g: Vector2 = _frame.view_goal(view)
		var top: float = g.y - 180.0
		assert_float(top).is_between(960.0, 1080.0)  # never outside the box
		if y - 144.0 >= 960.0 and y - 144.0 <= 1080.0:
			assert_float(y - top).override_failure_message("his feet sit 144 px under the top of the view (y %.0f)" % y).is_equal(144.0)
			assert_float(top + 360.0 - y).override_failure_message("E2: more room below").is_greater(y - top)
	_hero.global_position = Vector2(2750.0, 1200.0)
	assert_float(_frame.view_goal(view).x).is_equal(2736.0 + 320.0)  # clamped to the box's left
	_hero.global_position = Vector2(3300.0, 1200.0)
	assert_float(_frame.view_goal(view, 48.0).x).is_equal(3348.0)
	F2Tunables.set_value(FallFrame.LEAD_ROW, false)
	assert_vector(_frame.view_goal(view)).is_equal(_frame.box.get_center())
	_frame.box = Rect2(0.0, 0.0, 640.0, 360.0)


# ------------------------------------------------------------------ E6: steering
func test_steering_answers_at_once() -> void:
	await _load(Vector2(320.0, 151.0))
	await _wait(20)
	Input.action_press(&"move_right")
	await _wait(1)  # the press is sampled on the next tick
	await _wait(4)
	assert_float(_hero.velocity.x).override_failure_message("half speed by tick 4: %.0f" % _hero.velocity.x).is_greater_equal(105.0)
	await _wait(5)
	assert_float(_hero.velocity.x).override_failure_message("full drift speed within 8 ticks (+1 to sample): %.0f" % _hero.velocity.x).is_equal_approx(220.0, 1.0)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	await _wait(1)
	await _wait(4)
	assert_float(_hero.velocity.x).override_failure_message("an opposite press kills his speed in 4 ticks: %.0f" % _hero.velocity.x).is_less_equal(0.5)
	await _wait(8)
	assert_float(_hero.velocity.x).override_failure_message("and he is at full speed the other way 8 ticks later: %.0f" % _hero.velocity.x).is_equal_approx(-220.0, 1.0)
	Input.action_release(&"move_left")
	await _wait(1)
	await _wait(10)
	assert_float(absf(_hero.velocity.x)).override_failure_message("letting go stops him in 10 ticks: %.0f" % _hero.velocity.x).is_less(1.0)


# ------------------------------------------------------------------ E11 and E8: the catch
func test_a_rising_foothold_takes_him_on_the_tick_it_touches_his_feet() -> void:
	await _load(Vector2(320.0, 151.0), true)
	await _wait(40)  # he is at rest on the line, Down never pressed (E8)
	var p: FallDebris = _room.field.add_piece(&"slab", Vector2(280.0, 230.0), 96)
	var landed_at: int = -1
	var err_on_landing: float = 99.0
	var worst_ride: float = 0.0
	var y_before: float = _hero.global_position.y
	for i: int in 110:
		await _drawn()
		if landed_at < 0 and _hero.is_on_floor():
			landed_at = i
			err_on_landing = absf(_hero.global_position.y - _top(p))
		elif landed_at >= 0 and not p.gone and i - landed_at <= 40:
			assert_bool(_hero.is_on_floor()).override_failure_message("he left the slab at tick %d (landed %d)" % [i, landed_at]).is_true()
			worst_ride = maxf(worst_ride, absf(_hero.global_position.y - _top(p)))
	assert_int(landed_at).override_failure_message("E8: the slab never took him without Down").is_greater(-1)
	assert_float(err_on_landing).override_failure_message("E11: feet %.2f px off the top line on the landing tick" % err_on_landing).is_less(0.51)
	assert_float(worst_ride).override_failure_message("E11: he jitters on the slab: %.2f px" % worst_ride).is_less(0.51)
	assert_int(_frame.caught).is_greater(0)
	assert_float(_hero.global_position.y).is_less(y_before)  # it carried him up


func test_a_sinking_landing_is_as_clean() -> void:
	await _load(Vector2(320.0, 60.0), true)
	F2Tunables.set_value(FallFrame.REST_ROW, false)  # the old sink at 110 px/s onto a rising slab: the hardest landing there is
	var p: FallDebris = _room.field.add_piece(&"slab", Vector2(280.0, 250.0), 96)
	var landed_at: int = -1
	var worst: float = 0.0
	for i: int in 120:
		await _drawn()
		if landed_at < 0 and _hero.is_on_floor():
			landed_at = i
		if landed_at >= 0 and not p.gone and i - landed_at <= 30:
			worst = maxf(worst, absf(_hero.global_position.y - _top(p)))
	assert_int(landed_at).is_greater(-1)
	assert_float(worst).override_failure_message("E11: %.2f px between his feet and the top line while he rides" % worst).is_less(0.51)


func test_down_still_drops_through_and_a_rise_passes_through() -> void:
	await _load(Vector2(320.0, 151.0), true)
	await _wait(30)
	var p: FallDebris = _room.field.add_piece(&"slab", Vector2(280.0, 200.0), 96)
	for i: int in 60:
		await _wait(1)
		if _hero.is_on_floor():
			break
	assert_bool(_hero.is_on_floor()).is_true()
	Input.action_press(&"move_down")
	await _wait(12)
	assert_bool(_hero.is_on_floor()).override_failure_message("Down must drop him through the slab").is_false()
	assert_float(_hero.global_position.y).is_greater(p.top_y() + 4.0)
	Input.action_release(&"move_down")
	# from under a slab, a flare rises through it (one-way), it does not catch him on the way up
	var q: FallDebris = _room.field.add_piece(&"slab", Vector2(280.0, _hero.global_position.y - 30.0), 96)
	_frame.flares_left = 2
	var n0: int = _frame.caught
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(6)
	assert_int(_frame.caught).override_failure_message("a rising hero must not be caught").is_equal(n0)
	assert_bool(is_instance_valid(q)).is_true()
