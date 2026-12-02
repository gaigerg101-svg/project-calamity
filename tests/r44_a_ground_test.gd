extends GdUnitTestSuite
## Run 44 A (item 2, F2 WORLD > R44 WL GROUND): the Wasteland's drawn-material ground. A chunk's Play picture swaps to its repainted twin only with the row ON;
## every twin is the same size and the same alpha as the picture it replaces (only the earth's colours changed: the walk line, props and outline are untouched).

const P41: String = "res://art/arenas/wasteland/r44a/p41/"


func before_test() -> void:
	F2Tunables.clear_for_test()
	LivePlace.register_f2()


func after_test() -> void:
	WlGroundLook.dir = P41
	WlGroundLook.dir44 = "res://art/arenas/wasteland/r44a/p44/"
	F2Tunables.clear_for_test()


func _twins() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(P41):
		if f.ends_with(".png"):
			out.append(f)
	return out


func test_off_keeps_the_picture_on_swaps_it() -> void:
	var names: Array[String] = _twins()
	assert_int(names.size()).is_greater_equal(20)
	var src: String = "res://art/arenas/wasteland/r42/" + names[0]
	if not ResourceLoader.exists(src):
		src = "res://art/arenas/wasteland/r41/" + names[0]
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = load(src) as Texture2D
	F2Tunables.set_value(WlGroundLook.ROW, false)
	WlGroundLook.swap(sp)
	assert_str(sp.texture.resource_path).is_equal(src)
	F2Tunables.set_value(WlGroundLook.ROW, true)
	WlGroundLook.swap(sp)
	assert_str(sp.texture.resource_path).is_equal(P41 + names[0])
	sp.free()


func test_a_place44_picture_never_takes_a_place41_twin() -> void:
	F2Tunables.set_value(WlGroundLook.ROW, true)
	var names: Array[String] = _twins()
	var sp: Sprite2D = Sprite2D.new()
	var tex: ImageTexture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	tex.resource_path = "res://art/arenas/wasteland/r44/" + names[0]  # what D's place44 chunk shows (the same file name as a place41 picture)
	sp.texture = tex
	WlGroundLook.dir44 = "res://art/arenas/wasteland/r44a/none/"
	WlGroundLook.swap(sp)
	assert_str(sp.texture.resource_path).override_failure_message("place44 must not show place41's earth").is_equal("res://art/arenas/wasteland/r44/" + names[0])
	WlGroundLook.dir44 = "res://art/arenas/wasteland/r44a/p44/"
	sp.free()


func test_twins_keep_size_and_alpha() -> void:
	for f: String in _twins():
		var src: String = "res://art/arenas/wasteland/r42/" + f
		if not ResourceLoader.exists(src):
			src = "res://art/arenas/wasteland/r41/" + f
		var a: Image = (load(src) as Texture2D).get_image()
		var b: Image = (load(P41 + f) as Texture2D).get_image()
		assert_vector(Vector2(b.get_size())).is_equal(Vector2(a.get_size()))
		var diff_a: int = 0
		var changed: int = 0
		for y: int in range(0, a.get_height(), 2):
			for x: int in range(0, a.get_width(), 2):
				var ca: Color = a.get_pixel(x, y)
				var cb: Color = b.get_pixel(x, y)
				if absf(ca.a - cb.a) > 0.01:
					diff_a += 1
				if not ca.is_equal_approx(cb):
					changed += 1
		assert_int(diff_a).override_failure_message("%s: alpha changed in %d px" % [f, diff_a]).is_equal(0)
		assert_int(changed).override_failure_message("%s: nothing repainted" % f).is_greater(0)


func test_place44_twins_keep_size_and_alpha() -> void:  # D's frozen r44 pictures (1a6d71049) -> r44a/p44
	var n: int = 0
	for f: String in DirAccess.get_files_at("res://art/arenas/wasteland/r44a/p44/"):
		if not f.ends_with(".png"):
			continue
		n += 1
		var a: Image = (load("res://art/arenas/wasteland/r44/" + f) as Texture2D).get_image()
		var b: Image = (load("res://art/arenas/wasteland/r44a/p44/" + f) as Texture2D).get_image()
		assert_vector(Vector2(b.get_size())).is_equal(Vector2(a.get_size()))
		var diff_a: int = 0
		for y: int in range(0, a.get_height(), 3):
			for x: int in range(0, a.get_width(), 3):
				if absf(a.get_pixel(x, y).a - b.get_pixel(x, y).a) > 0.01:
					diff_a += 1
		assert_int(diff_a).override_failure_message("%s: alpha changed in %d px (a twin of another layout?)" % [f, diff_a]).is_equal(0)
	assert_int(n).is_greater_equal(25)
