extends GdUnitTestSuite
## Run 62 T (D2, GG 1 Dec: "i wnat big titles in new areas"): WORLD > R62 TITLES, both sides.
##   The six areas map from their scenes (M's route.json through R62Map); the cards on black and the finale are no area; each area has D's
##   lettering; the title lasts under 2.5 s and wipes in, holds, wipes out; once seen it stays seen (saved: CONTINUE and a retry never show it).
## Every case pins R62 TITLES on its own side.

var _b: R62Titles.Banner = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	R62Scope.register_f2()
	F2Tunables.set_value(R62Scope.ROW_TITLES, false)
	R62Titles.reset_for_test()
	R62Titles.seen_path = "user://tests/r62_titles_seen.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))


func after_test() -> void:
	if is_instance_valid(_b):
		_b.free()
	_b = null
	if FileAccess.file_exists(R62Titles.seen_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(R62Titles.seen_path))
	R62Titles.reset_for_test()
	R62Titles.seen_path = "user://r62_titles_seen.cfg"
	F2Tunables.end_test()


func test_row_both_sides() -> void:
	F2Tunables.set_value(R62Scope.ROW_TITLES, true)
	assert_bool(R62Titles.on()).is_true()
	F2Tunables.set_value(R62Scope.ROW_TITLES, false)
	assert_bool(R62Titles.on()).is_false()


func test_areas_of_scenes() -> void:
	assert_str(R62Titles.area_of("res://rooms/story/home28.tscn")).is_equal("home")
	assert_str(R62Titles.area_of("res://rooms/forest/forest.tscn")).is_equal("forest")
	assert_str(R62Titles.area_of("res://rooms/forest/deep.tscn")).is_equal("deep")
	assert_str(R62Titles.area_of("res://rooms/forest/cairnspire_card.tscn")).is_equal("cairnspire")
	assert_str(R62Titles.area_of("res://rooms/story/chapter_card.tscn")).is_equal("")  # CHAPTER 1 on black: the title waits for the home
	assert_str(R62Titles.area_of("res://rooms/story/card.tscn")).is_equal("")
	assert_str(R62Titles.area_of("res://rooms/finale/finale.tscn")).is_equal("")  # the finale is frozen: no title
	assert_str(R62Titles.area_of("")).is_equal("")


func test_six_names_and_letterings() -> void:
	var want: Dictionary = {"home": "HOME VALLEY", "forest": "THE ICHOR FOREST", "deep": "THE DEEP", "snow": "THE SNOW",
		"wasteland": "THE WASTELAND", "cairnspire": "CAIRNSPIRE"}
	for id: String in want:
		assert_str(R62Titles.name_of(id)).is_equal(String(want[id]))
		var t: Texture2D = R62Titles.art(id)
		assert_object(t).is_not_null()
		assert_int(t.get_height()).is_equal(44)  # the BIG set (the lead's pick, 18:40): 33 px capitals
		assert_int(t.get_width()).is_less_equal(440)  # inside 640 with margins (THE ICHOR FOREST 429)


func test_banner_under_two_and_a_half_seconds() -> void:
	_b = R62Titles.Banner.new()
	assert_int(_b.total_f()).is_less(150)
	assert_int(R62Titles.DELAY_F + _b.total_f()).is_less_equal(160)
	_b.t = 0
	var k0: float = _b.shown_k()
	_b.t = R62Titles.IN_F + 10
	var k1: float = _b.shown_k()
	_b.t = _b.total_f() - 1
	var k2: float = _b.shown_k()
	assert_float(k0).is_less(1.0)
	assert_float(k1).is_equal(1.0)
	assert_float(k2).is_less_equal(0.1)


func test_seen_is_saved_and_a_new_game_clears_it() -> void:
	R62Titles.mark_seen("snow")
	R62Titles._loaded = false
	R62Titles._seen.clear()
	assert_bool(R62Titles.seen("snow")).is_true()  # CONTINUE / a retry: read back from the file
	assert_bool(R62Titles.seen("wasteland")).is_false()
	R62Titles._seen.clear()
	R62Titles._loaded = true
	assert_bool(R62Titles.seen("snow")).is_false()


func test_dither_steps_are_opaque_thirds() -> void:
	var t: Texture2D = R62Titles.art("forest")
	var steps: Array[Texture2D] = R62Titles.Banner.dither_steps(t)
	assert_int(steps.size()).is_equal(3)
	var counts: Array[int] = []
	for st: Texture2D in steps:
		var im: Image = st.get_image()
		if im.is_compressed():
			im.decompress()
		var n: int = 0
		for y: int in im.get_height():
			for x: int in im.get_width():
				var a: float = im.get_pixel(x, y).a
				assert_bool(a == 0.0 or a == 1.0).is_true()  # zero-mixel rule 3: alpha 0 or 255 only
				if a > 0.0:
					n += 1
		counts.append(n)
	assert_int(counts[0]).is_less(counts[1])
	assert_int(counts[1]).is_less(counts[2])


func test_up_while_a_title_stands() -> void:
	assert_bool(R62Titles.up()).is_false()
	_b = R62Titles.Banner.new()
	_b.tex = R62Titles.art("snow")
	get_tree().root.add_child(_b)
	assert_bool(R62Titles.up()).is_true()
	_b.free()
	_b = null
	assert_bool(R62Titles.up()).is_false()
