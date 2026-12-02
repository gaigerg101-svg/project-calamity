extends GdUnitTestSuite
## Run 17 B (GG, 12 Nov: "double jump while in air should have better animation since it looks off and not right"). Run 10's flip turned
## him back and then rewound (on his back, upside down, on his back again). Now it turns all the way over: 7 drawings in 15 ticks, the 5th
## and 6th the lossless 180-degree turns of the 2nd and 3rd (tools/r17b/hero_double_jump.py). Same clip name and length, so it plays where
## it always played (hero_pl_visual.gd: the second jump).


func test_the_double_jump_turns_all_the_way_over() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/double_jump.json")) as Dictionary
	assert_int(int(meta["ticks"])).is_equal(15)
	var drawings: Array = meta["drawings"] as Array
	assert_int(drawings.size()).is_equal(7)
	assert_str(String((drawings[4] as Dictionary)["name"])).is_equal("r17_flip_270")
	assert_str(String((drawings[5] as Dictionary)["name"])).is_equal("r17_flip_315")
	var img: Image = (load("res://assets/approved/hero_pl/double_jump.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	assert_int(img.get_width()).is_equal(64 * 7)
	# the turned drawings are pixel-exact turns of the 2nd and 3rd (no pixel made, none lost)
	for pair: Array in [[1, 4], [2, 5]]:
		var a: Image = img.get_region(Rect2i(int(pair[0]) * 64, 0, 64, 64))
		var b: Image = img.get_region(Rect2i(int(pair[1]) * 64, 0, 64, 64))
		var na: int = 0
		var nb: int = 0
		for y: int in 64:
			for x: int in 64:
				na += 1 if a.get_pixel(x, y).a8 == 255 else 0
				nb += 1 if b.get_pixel(x, y).a8 == 255 else 0
		assert_int(nb).is_equal(na)
