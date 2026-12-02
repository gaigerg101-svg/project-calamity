extends GdUnitTestSuite
## Run 15 lane C: the hero's fall clips with a rim light (tools/r15/fall_polish.py) load in place of the approved ones while F2 HERO > FALL RIM LIGHT
## is ON (default), and they are recolours only: same size, same alpha, same doll masks and sockets.


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroPLVisual.register_f2()


func after_test() -> void:
	F2Tunables.end_test()


func test_the_loader_picks_the_rim_strips() -> void:
	for clip: StringName in HeroPLVisual.FALL_RIM_CLIPS:
		assert_str(HeroPLVisual.strip_path(clip)).is_equal(HeroPLVisual.FALL_RIM_DIR + "%s.png" % clip)
	assert_str(HeroPLVisual.strip_path(&"idle")).is_equal(HeroPLVisual.STRIP_DIR + "idle.png")  # nothing else changes


func test_rim_strips_are_recolours_only() -> void:
	for clip: StringName in HeroPLVisual.FALL_RIM_CLIPS:
		if clip == &"fall_tumble":
			continue  # redrawn (tools/r15/tumble_r15.py): checked below
		var a: Image = (load(HeroPLVisual.STRIP_DIR + "%s.png" % clip) as Texture2D).get_image()
		var b: Image = (load(HeroPLVisual.FALL_RIM_DIR + "%s.png" % clip) as Texture2D).get_image()
		assert_vector(Vector2(b.get_size())).is_equal(Vector2(a.get_size()))
		a.convert(Image.FORMAT_RGBA8)
		b.convert(Image.FORMAT_RGBA8)
		var differ: int = 0
		var lit: int = 0
		for y: int in a.get_height():
			for x: int in a.get_width():
				var ca: Color = a.get_pixel(x, y)
				var cb: Color = b.get_pixel(x, y)
				if (ca.a8 > 0) != (cb.a8 > 0):
					differ += 1
				assert_bool(cb.a8 == 0 or cb.a8 == 255).is_true()
				if cb.a8 > 0 and cb.get_luminance() > ca.get_luminance() + 0.2:
					lit += 1
		assert_int(differ).override_failure_message("%s: the silhouette changed" % clip).is_equal(0)
		assert_int(lit).override_failure_message("%s: no rim light" % clip).is_greater(20)


func test_the_new_tumble_is_a_sprawled_person_in_the_same_cell() -> void:
	var old: Image = (load(HeroPLVisual.STRIP_DIR + "fall_tumble.png") as Texture2D).get_image()
	var b: Image = (load(HeroPLVisual.FALL_RIM_DIR + "fall_tumble.png") as Texture2D).get_image()
	assert_vector(Vector2(b.get_size())).is_equal(Vector2(old.get_size()))  # 8 drawings of 64x64: the clip's json still fits
	b.convert(Image.FORMAT_RGBA8)
	for k: int in 8:  # sprawled, not a ball: its opaque pixels fill well under half of its bounding box
		var cell: Image = b.get_region(Rect2i(k * 64, 0, 64, 64))
		var r: Rect2i = cell.get_used_rect()
		var n: int = 0
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				if cell.get_pixel(x, y).a8 > 0:
					n += 1
		assert_float(float(n) / float(r.get_area())).override_failure_message("drawing %d is a lump" % k).is_less(0.5)
	assert_str(PaperDoll.index_key(HeroPLVisual.FALL_RIM_DIR + "fall_tumble.png")).is_equal(HeroPLVisual.FALL_RIM_DIR + "fall_tumble.png")  # no borrowed masks


func test_the_doll_shares_the_approved_strips_masks() -> void:
	for clip: StringName in HeroPLVisual.FALL_RIM_CLIPS:
		if clip == &"fall_tumble":
			continue
		var rim: String = HeroPLVisual.FALL_RIM_DIR + "%s.png" % clip
		var old: String = HeroPLVisual.STRIP_DIR + "%s.png" % clip
		assert_str(PaperDoll.index_key(rim)).is_equal(old)
		assert_bool(PaperDoll.has_strip(rim)).is_equal(PaperDoll.has_strip(old))
