extends GdUnitTestSuite
## Run 63 W (W2, WORLD > R63 BEACONS; GG 1 Dec: "end of the area should light up or have another indicator this applied to other areas"):
##   one way-on light per route room in the area's own colour (never gold), found from the room's exit_x / room_w (a story scene: its door;
##   the Cairnspire hall with R63 LAST FIGHT ON: its side door), dim near a foe, bright when clear. Every case pins R63 BEACONS on its side.

const GOLD: Array[Color] = [Color("ffc934"), Color("fff08a"), Color("e08a14")]

var _n: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	R63Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_BEACONS, false)
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, false)
	R63Beacons.on_override = -1


func after_test() -> void:
	if is_instance_valid(_n):
		_n.free()
	_n = null
	R63Beacons.on_override = -1
	F2Tunables.end_test()


func test_row_both_sides() -> void:
	F2Tunables.set_value(R63Scope.ROW_BEACONS, true)
	assert_bool(R63Beacons.on()).is_true()
	F2Tunables.set_value(R63Scope.ROW_BEACONS, false)
	assert_bool(R63Beacons.on()).is_false()


func test_area_colours_never_gold() -> void:
	for a: String in ["home", "forest", "deep", "snow", "wasteland", "cairnspire"]:
		var c: Color = R63Beacons.colour(a)
		for g: Color in GOLD:
			assert_bool(c.is_equal_approx(g)).override_failure_message("%s is a gold" % a).is_false()
		assert_bool(c.h > 0.10 and c.h < 0.17 and c.s > 0.5).override_failure_message("%s reads as gold" % a).is_false()


class _Room extends Node2D:
	var room_w: float = 2560.0
	var exit_x: float = 0.0


func test_way_on_from_the_room() -> void:
	_n = _Room.new()
	assert_float(R63Beacons.way_on(_n).x).is_equal(2560.0 - R63Beacons.INSET_PX)
	(_n as _Room).exit_x = 1900.0
	assert_float(R63Beacons.way_on(_n).x).is_equal(1900.0 - R63Beacons.INSET_PX)
	assert_bool(is_nan(R63Beacons.way_on(_n).y)).is_true()  # the floor is found under his own line when he comes near
	assert_vector(R63Beacons.way_on(null)).is_equal(Vector2.INF)


class _Hall extends Node2D:
	var room_w: float = 2560.0
	var exit_x: float = 2560.0
	var door_rect: Rect2 = Rect2(2000.0, 220.0, 40.0, 100.0)


func test_last_fight_lights_the_side_door() -> void:
	_n = _Hall.new()
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, false)
	assert_float(R63Beacons.way_on(_n).x).is_equal(2560.0 - R63Beacons.INSET_PX)  # OFF: the far edge as today
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, true)
	assert_vector(R63Beacons.way_on(_n)).is_equal(Vector2(2020.0, 320.0))  # ON: the side door (lane Z's note)
