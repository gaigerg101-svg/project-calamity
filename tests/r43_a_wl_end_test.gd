extends GdUnitTestSuite
## Run 43 A, the Wasteland's ending (the Warden's Eye arena): the arena's far band is ONE drawn night picture (art/arenas/wasteland/r43/eye_far.png) with a few dim amber window pixels (never brighter than #bf5700: danger
## crimson stays the brightest thing), the KILL look has every window dark and the pipe's seams dark in the four trench pictures (play_0N_dead.png), the SPARE look keeps the windows and warms the haze one step.
## The hooks: eye42.json's far layer reads the new picture; EyeArena calls _r43_ending on fight_ended and on a re-entry.

const DIR: String = "res://art/arenas/wasteland/r43/"
const AMBER_A: Color = Color("#8a4410")
const AMBER_B: Color = Color("#bf5700")


func _count(img: Image, cols: Array[Color]) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			for k: Color in cols:
				if c.is_equal_approx(k):
					n += 1
					break
	return n


func _img(p: String) -> Image:
	return (load(p) as Texture2D).get_image()


func test_the_lit_sky_has_dim_windows_the_dead_one_none_and_nothing_is_brighter_than_a_dim_amber() -> void:
	var lit: Image = _img(DIR + "eye_far.png")
	var dead: Image = _img(DIR + "eye_far_dead.png")
	var spared: Image = _img(DIR + "eye_far_spared.png")
	assert_vector(Vector2(lit.get_width(), lit.get_height())).is_equal(Vector2(792, 336))
	assert_int(_count(lit, [AMBER_A, AMBER_B])).override_failure_message("the Fortress has no lit windows").is_between(40, 400)
	assert_int(_count(dead, [AMBER_A, AMBER_B])).override_failure_message("a dead Fortress still has lit windows").is_equal(0)
	assert_int(_count(spared, [AMBER_A, AMBER_B])).is_equal(_count(lit, [AMBER_A, AMBER_B]))
	assert_int(_count(spared, [Color("#75646f")])).override_failure_message("the spare haze did not warm").is_greater(_count(lit, [Color("#75646f")]) + 500)
	var bright: int = 0
	for y: int in range(0, lit.get_height(), 2):
		for x: int in range(0, lit.get_width(), 2):
			if lit.get_pixel(x, y).get_luminance() > 0.45:
				bright += 1
	assert_int(bright).override_failure_message("%d pixels brighter than a dim amber in the arena sky" % bright).is_equal(0)


func test_the_pipes_seams_go_dark_in_the_trench_pictures_after_a_kill() -> void:
	var lit: int = 0
	var dead: int = 0
	for k: int in 4:
		lit += _count(_img("res://art/arenas/wasteland/eye42/play_0%d.png" % k), [AMBER_A, AMBER_B])
		dead += _count(_img("res://art/arenas/wasteland/eye42/play_0%d_dead.png" % k), [AMBER_A, AMBER_B])
	assert_int(lit).override_failure_message("the trench pictures have no amber seams to darken").is_greater(100)
	assert_int(dead).is_equal(0)


func test_the_hooks_are_wired() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/wasteland/eye42.json")) as Dictionary
	var far: Dictionary = (d["layers"] as Array)[0] as Dictionary
	assert_str(String(far["path"])).is_equal(DIR + "eye_far.png")
	var src: String = FileAccess.get_file_as_string("res://game/world/wasteland/eye_arena.gd")
	# Run 60 step 0: the body of _on_fight_ended, read in order, not as one exact block (a guarded hunk above the lines, Run 59 F's record_boss, broke the exact compare)
	var at: int = src.find("func _on_fight_ended(result: StringName) -> void:")
	assert_int(at).is_greater_equal(0)
	var body: String = src.substr(at, maxi(0, src.find("\nfunc ", at + 1) - at))
	var from: int = 0
	for line: String in ["\t_over_f = 0\n", "\t_result = result\n", "\tresult_memory = result\n", "\t_r43_ending(result)\n"]:
		var i: int = body.find(line, from)
		assert_int(i).override_failure_message("_on_fight_ended lacks %s in order" % line.strip_edges()).is_greater(from - 1)
		from = maxi(from, i)
	assert_bool(src.contains("_r43_ending(result_memory)  # a re-entry shows the same ending")).is_true()
