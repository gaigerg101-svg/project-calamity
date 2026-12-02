extends GdUnitTestSuite
## Run 53 lane A: R53 WORLD ANIM's rules. A puff only on snow, at most one every 6 ticks, a landing only after >= 10 ticks of air (the S2 bumps
## fired "land" 34 times in 5 s); the struck lantern swings as a damped pendulum on whole pixels: never more than 2 px, never a jump over 1 px
## in a tick (the first version jumped 4 px), passing through 0 between sides, at rest by the end of the swing.


func test_puff_rules() -> void:
	assert_int(R53Life.puff_kind(&"run", "snow", 0, 99)).is_equal(1)
	assert_int(R53Life.puff_kind(&"run", "stone", 0, 99)).is_equal(0)
	assert_int(R53Life.puff_kind(&"run", "wood", 0, 99)).is_equal(0)
	assert_int(R53Life.puff_kind(&"run", "ice", 0, 99)).is_equal(0)
	assert_int(R53Life.puff_kind(&"land", "snow", 4, 99)).override_failure_message("a bump is a step").is_equal(1)
	assert_int(R53Life.puff_kind(&"land", "snow", R53Life.LAND_AIR_F, 99)).is_equal(2)
	assert_int(R53Life.puff_kind(&"land", "snow", 30, R53Life.PUFF_GAP_F - 1)).override_failure_message("inside the gap").is_equal(0)


func test_swing_is_a_damped_whole_pixel_pendulum() -> void:
	var prev: int = 0
	var seen_pos: bool = false
	var seen_neg: bool = false
	for t: int in range(0, R53Life.SWING_F + 1):
		var dx: int = R53Life.swing_dx(t, 1.0)
		assert_int(absi(dx)).is_less_equal(2)
		assert_int(absi(dx - prev)).override_failure_message("t%d jumps %d -> %d" % [t, prev, dx]).is_less_equal(1)
		seen_pos = seen_pos or dx > 0
		seen_neg = seen_neg or dx < 0
		prev = dx
	assert_bool(seen_pos and seen_neg).is_true()
	assert_int(R53Life.swing_dx(R53Life.SWING_F, 1.0)).is_equal(0)
	assert_int(R53Life.swing_dx(5, -1.0)).is_equal(-R53Life.swing_dx(5, 1.0))


func test_forest_kicks_leaf_litter_on_moss() -> void:
	var room: Node2D = Node2D.new()
	add_child(room)
	var life: R53Life = R53Life.attach(room, "forest", R53Audio.config("forest", {}))
	assert_str(life.kick_surface).is_equal("moss")
	assert_int(life.colors.size()).is_equal(3)
	assert_bool(life.colors.has(Color("6b4230"))).is_true()  # ForestAmbience's own leaf tone
	var snow: R53Life = R53Life.attach(room, "snow", R53Audio.config("snow", {}))
	assert_str(snow.kick_surface).is_equal("snow")
	assert_bool(snow.colors.has(Color("9ac4cc"))).is_true()
	room.free()


func test_ring_shiver_is_one_pixel_and_dies_out() -> void:
	var seen: bool = false
	for t: int in range(0, R53Life.SHIVER_F + 5):
		var dx: int = R53Life.shiver_dx(t)
		assert_int(absi(dx)).is_less_equal(1)
		seen = seen or dx != 0
	assert_bool(seen).is_true()
	assert_int(R53Life.shiver_dx(R53Life.SHIVER_F)).is_equal(0)
	assert_int(R53Life.shiver_dx(-1)).is_equal(0)


func test_wasteland_kicks_ash() -> void:
	var room: Node2D = Node2D.new()
	add_child(room)
	var life: R53Life = R53Life.attach(room, "wasteland", R53Audio.config("wasteland", {}))
	assert_str(life.kick_surface).is_equal("ash")
	assert_bool(life.colors.has(Color("8d7578"))).is_true()  # AshDrift's own dust tone
	room.free()
