extends GdUnitTestSuite
## Run 33 S, class note 10: the reticle is a 5x5 pixel cross (9 pixels, not a dot), whole pixels, palette colours.

var _r: Reticle = null


func after_test() -> void:
	if is_instance_valid(_r):
		_r.free()


func test_the_cross_is_five_by_five_and_nine_pixels() -> void:
	var px: Array[Vector2i] = Reticle.cross_pixels(Vector2i(100, 50))
	assert_int(px.size()).is_equal(9)
	var mn: Vector2i = Vector2i(9999, 9999)
	var mx: Vector2i = Vector2i(-9999, -9999)
	for p: Vector2i in px:
		mn = Vector2i(mini(mn.x, p.x), mini(mn.y, p.y))
		mx = Vector2i(maxi(mx.x, p.x), maxi(mx.y, p.y))
	assert_object(mx - mn + Vector2i.ONE).is_equal(Vector2i(5, 5))
	assert_bool(Vector2i(101, 51) in px).override_failure_message("a corner pixel: a square, not a cross").is_false()


func test_palette_colours_and_it_follows_the_mouse_in_whole_pixels() -> void:
	assert_object(Reticle.COL).is_equal(UiStyle.CREAM)
	assert_object(Reticle.RIM).is_equal(UiStyle.INK)
	_r = Reticle.new()
	get_tree().root.add_child(_r)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_object(_r.at).is_equal(Vector2i(floori(_r.get_viewport().get_mouse_position().x), floori(_r.get_viewport().get_mouse_position().y)))
