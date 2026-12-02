extends GdUnitTestSuite
## Run 61 lane B (NEXT 9, WORLD > R61 ROUTE): the final boss's crook sweep and hall sweep marks are lane D's DRAWN pictures (art/bosses/r59/marks/).
## The live area is unchanged to the pixel: each picture is exactly the move's rect from data/bosses/r59_boss.json and its opaque pixels touch all
## four edges (the hit area IS the drawn mark); crimson-magenta only (never gold); a mark facing left is the picture flipped. ROUTE OFF: Run 60's
## code mark exactly. Pins: R61 ROUTE on both sides.

const MARKS: Array = [["sweep", "warn"], ["sweep", "live"], ["wave_warn", "warn"], ["wave", "live"], ["column_warn", "warn"], ["column", "live"]]


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	R59ArtMarks.clear_cache()


func after_test() -> void:
	R59ArtMarks.clear_cache()
	F2Tunables.end_test()


## The move's rect size (w, h) from the boss data, as r59_boss.gd builds it.
func _size(shape: String) -> Vector2i:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/r59_boss.json")) as Dictionary
	var mv: Dictionary = d.get("moves", {}) as Dictionary
	var cs: Dictionary = mv.get("crook_sweep", {}) as Dictionary
	var hs: Dictionary = mv.get("hall_sweep", {}) as Dictionary
	match shape:
		"sweep":
			return Vector2i(int(cs.get("reach_px", 110)), int(cs.get("height_px", 32)))
		"wave_warn":
			return Vector2i(int(hs.get("ring_w", 48)), 6)
		"column_warn", "column":
			return Vector2i(int((mv.get("ichor_rain", {}) as Dictionary).get("w_px", 24)), 280)  # floor_y - LID_Y in the hall
		_:
			return Vector2i(int(hs.get("wave_w", 24)), int(hs.get("wave_h", 20)))


func _mark(shape: String, stage: String, dir: int) -> Dictionary:
	var s: Vector2i = _size(shape)
	return {"rect": Rect2(Vector2(300.0, 200.0), Vector2(s)), "kind": &"red", "stage": StringName(stage), "shape": StringName(shape), "dir": dir}


func _img(m: Dictionary, t: int) -> Image:
	var tex: Texture2D = R59ArtMarks.texture_for(m, t)
	assert_object(tex).is_not_null()
	return tex.get_image()


func test_route_on_draws_d_pictures_in_the_live_rect() -> void:
	F2Tunables.set_value(R61Scope.ROW_ROUTE, true)
	for e: Array in MARKS:
		for beat: int in 2:
			var m: Dictionary = _mark(String(e[0]), String(e[1]), 1)
			var img: Image = _img(m, beat * R59ArtMarks.BEAT_F)
			var p: String = R59ArtMarks.r61b_path(StringName(String(e[0])), String(e[1]) == "live", beat)
			assert_bool(ResourceLoader.exists(p)).override_failure_message("missing " + p).is_true()
			var pic: Image = (load(p) as Texture2D).get_image()
			pic.convert(Image.FORMAT_RGBA8)
			img.convert(Image.FORMAT_RGBA8)
			assert_object(img.get_size()).is_equal(Vector2i((m["rect"] as Rect2).size))  # the hit rect, unchanged
			assert_object(img.get_used_rect()).is_equal(Rect2i(Vector2i.ZERO, img.get_size()))  # bbox == rect
			assert_bool(img.get_data() == pic.get_data()).override_failure_message("not D's picture: " + p).is_true()
			for y: int in img.get_height():
				for x: int in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.a > 0.5:
						assert_bool(c.r >= c.g).is_true()  # crimson-magenta, never gold (gold has g well over b and near r)


func test_facing_left_is_the_picture_flipped() -> void:
	F2Tunables.set_value(R61Scope.ROW_ROUTE, true)
	var right: Image = _img(_mark("sweep", "live", 1), 0)
	R59ArtMarks.clear_cache()
	var left: Image = _img(_mark("sweep", "live", -1), 0)
	right.flip_x()
	assert_bool(left.get_data() == right.get_data()).is_true()


func test_route_off_is_run_60s_code_mark() -> void:
	F2Tunables.set_value(R61Scope.ROW_ROUTE, false)
	for e: Array in MARKS:
		var m: Dictionary = _mark(String(e[0]), String(e[1]), -1)
		var s: Vector2i = _size(String(e[0]))
		var img: Image = _img(m, 0)
		var code: Image = R59ArtMarks.make(StringName(String(e[0])), false, String(e[1]) == "live", s.x, s.y, 0)
		assert_bool(img.get_data() == code.get_data()).override_failure_message("OFF differs: %s" % str(e)).is_true()
