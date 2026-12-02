extends GdUnitTestSuite
## Run 19 lane B: the drop into the Fall is drawn (no world edges in the tilt): the beat finale_t2 calls it after the edge breaks, it plays
## to its end by itself, Desire is the monster in it (never a tall-only drawing), and nothing is held over 12 ticks.

func before_test() -> void:
	F2Tunables.clear_for_test()
	CinemaShot.seen.clear()


func after_test() -> void:
	CinemaShot.seen.clear()
	F2Tunables.end_test()


func test_the_t2_beat_calls_the_drawn_drop() -> void:
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beats/finale_t2.json")) as Dictionary
	var found: bool = false
	for st: Variant in b["steps"] as Array:
		if str((st as Dictionary).get("op", "")) == "closeup" and str((st as Dictionary).get("id", "")) == "drop":
			found = true
	assert_bool(found).is_true()


func test_it_plays_the_monster_and_ends() -> void:
	var s: DropShot = DropShot.play(get_tree(), 130)
	assert_object(s).is_not_null()
	var fin: Array[bool] = [false]
	s.finished.connect(func() -> void: fin[0] = true)
	var last: int = -1
	var run: int = 0
	var worst: int = 0
	var tall: int = 0
	for i: int in 200:
		await get_tree().physics_frame
		if fin[0] or not is_instance_valid(s):
			break
		if DesireVisual.is_tall_only(s.d_i):
			tall += 1
		run = run + 1 if s.d_i == last else 1
		last = s.d_i
		worst = maxi(worst, run)
	assert_bool(fin[0]).is_true()
	assert_int(tall).is_equal(0)
	assert_int(worst).is_less_equal(12)


func test_a_drawn_shot_draws_over_the_rooms_ui_and_under_the_bars() -> void:
	# t2a sheet: the boss bar and the depth showed over the drawn drop (the room's UI is layer 50); the overlay's bars and cards are 55
	assert_int(CinemaShot.LAYER).is_greater(50)
	assert_int(CinemaShot.LAYER).is_less(55)
