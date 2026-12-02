extends GdUnitTestSuite
## Run 16 B, Step 0: the Run 15 fall tumble (assets/hero_fall_r15/fall_tumble.png, a redrawn silhouette) has its own sockets
## (data/anim/hero_pl/sockets/fall_tumble_r15_sockets_ext.json, tools/r16b/tumble_sockets.py), so worn wings sit on his back while he tumbles.

const STRIP: String = "res://assets/hero_fall_r15/fall_tumble.png"


func test_every_tumble_drawing_has_a_back_socket_on_the_body() -> void:
	assert_bool(PaperDoll.has_strip(STRIP)).is_true()
	var im: Image = (load(STRIP) as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var n: int = im.get_width() / 64
	assert_int(n).is_equal(8)
	var backs: Array[Vector2i] = []
	for i: int in n:
		var d: Dictionary = PaperDoll.drawing_sockets(STRIP, i)
		for s: String in ["back", "head"]:
			assert_bool(d.has(s)).override_failure_message("drawing %d has no %s socket" % [i, s]).is_true()
			var q: Array = d[s] as Array
			assert_int(im.get_pixel(i * 64 + int(q[0]), int(q[1])).a8).override_failure_message("drawing %d: %s is off the body" % [i, s]).is_equal(255)
		backs.append(Vector2i(int((d["back"] as Array)[0]), int((d["back"] as Array)[1])))
	# the socket turns with him: it is not one fixed cell pixel
	var distinct: Dictionary = {}
	for b: Vector2i in backs:
		distinct[b] = true
	assert_int(distinct.size()).is_greater_equal(6)
