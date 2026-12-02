extends GdUnitTestSuite
## Run 63 lane Z (Z3, STORY > R63 LAST FIGHT; GG 1 Dec: "second wphase when it jumps alot nees sto be mor efun"): the Cloister's deck leaps.
## Row ON: every leap that lands on the deck coils first and marks its landing spot >= 32 ticks before it lands; a light landing slams the
## marked spot; every third deck landing is heavy (it sticks, a punish window of 84 ticks). Row OFF: the leap springs at once, no mark, no
## slam, no heavy landing (Run 62 exactly). Both sides pinned from the first commit.
## Seen red before the code: with the row ON the leap left on the same tick and nothing marked its landing (r63z_coil did not exist).

const FINALE: String = "res://rooms/finale/finale.tscn"
var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	R63ZLast.reset_for_test()
	F2Tunables.set_value(&"desire_ai", false)  # it never picks an attack or a leap of its own: the test drives the leaps
	FinaleRoom.start_checkpoint = 2
	FinaleRoom.skip_beats = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R63ZLast.reset_for_test()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _cloister(on: bool) -> DesireCrawl:
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, on)
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	get_tree().root.add_child(_room)
	await _ticks(4)
	_room.hero.extra_iframes = true  # the slam's box is read from the strike rect, not from his HP
	return _room.desire.crawl


func _count_marks(n: Node) -> int:
	var c: int = 1 if n is DesireFinaleHazards.DangerMark else 0
	for k: Node in n.get_children():
		c += _count_marks(k)
	return c


## Leaps to `x` on the deck and returns the tick the landing came (from the call), or -1.
func _leap(c: DesireCrawl, x: float) -> int:
	c._leap_to(Vector2(x, c.d.floor_y), &"deck")
	for f: int in 120:
		await get_tree().physics_frame
		if c.leap.is_empty() and c.r63z_coil.is_empty() and c.surface == &"deck":
			return f + 1
	return -1


func test_on_a_deck_leap_is_marked_32_ticks_ahead_and_slams() -> void:
	var c: DesireCrawl = await _cloister(true)
	var x0: float = c.d._fx
	c._leap_to(Vector2(x0 + 200.0, c.d.floor_y), &"deck")
	assert_bool(c.r63z_coil.is_empty()).is_false()
	assert_bool(c.leap.is_empty()).override_failure_message("it must coil before it springs").is_true()
	assert_int(_count_marks(get_tree().root)).is_greater_equal(1)
	var lead: int = 0
	for f: int in 120:
		await get_tree().physics_frame
		lead += 1
		if c.leap.is_empty() and c.r63z_coil.is_empty():
			break
	assert_int(lead).is_greater_equal(DesireCrawl.R63Z_MARK_LEAD)
	assert_array(c.r63z_log).contains(["slam"])
	assert_int(c.r63z_landings).is_equal(1)


func test_on_every_third_deck_landing_is_heavy() -> void:
	var c: DesireCrawl = await _cloister(true)
	var x0: float = c.d._fx
	for i: int in 3:
		var at: int = await _leap(c, x0 + (160.0 if i % 2 == 0 else 0.0))
		assert_int(at).is_greater(0)
		await _ticks(DesireCrawl.R63Z_SLAM_F + 2)
	assert_int(c.r63z_landings).is_equal(3)
	assert_int(c.r63z_heavy).is_equal(1)
	assert_int(c.stagger_left).is_greater(DesireCrawl.R63Z_HEAVY_F - DesireCrawl.R63Z_SLAM_F - 4)
	assert_bool(c.d.punish_on).is_true()


func test_off_a_deck_leap_springs_at_once_unmarked() -> void:
	var c: DesireCrawl = await _cloister(false)
	var before: int = _count_marks(get_tree().root)
	c._leap_to(Vector2(c.d._fx + 200.0, c.d.floor_y), &"deck")
	assert_bool(c.leap.is_empty()).is_false()
	assert_bool(c.r63z_coil.is_empty()).is_true()
	assert_int(_count_marks(get_tree().root)).is_equal(before)
	for f: int in 60:
		await get_tree().physics_frame
	assert_int(c.r63z_landings).is_equal(0)
	assert_array(c.r63z_log).is_empty()
