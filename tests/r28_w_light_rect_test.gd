extends GdUnitTestSuite
## Run 28 W (the lead): RoomLights.light_rect never returns a negative Rect2 (a light texture smaller than 2 x BandedLight.PAD gave a
## negative half size: ~720 "Rect2 size is negative" engine errors per BEGIN walk).


func test_a_small_light_has_a_positive_rect() -> void:
	var l: PointLight2D = PointLight2D.new()
	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	l.texture = ImageTexture.create_from_image(img)
	var r: Rect2 = RoomLights.light_rect(l)
	assert_bool(r.size.x > 0.0 and r.size.y > 0.0).override_failure_message("size %s" % str(r.size)).is_true()
	l.free()
