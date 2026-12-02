extends GdUnitTestSuite
## Run 21 B: the Hollow Acolyte's ward tether is an unbroken drawn line (no dots: neighbouring pixels always touch), in its own green.


func test_the_tether_is_unbroken() -> void:
	for pair: Array in [[Vector2(8, -22), Vector2(140, -40)], [Vector2(-8, -22), Vector2(-61, 3)], [Vector2(0, 0), Vector2(5, 90)]]:
		var px: PackedVector2Array = HollowAcolyte.line_px(pair[0] as Vector2, pair[1] as Vector2)
		assert_bool(px[0] == (pair[0] as Vector2).round()).is_true()
		assert_bool(px[px.size() - 1] == (pair[1] as Vector2).round()).is_true()
		for i: int in range(1, px.size()):
			var d: Vector2 = (px[i] - px[i - 1]).abs()
			assert_bool(d.x <= 1.0 and d.y <= 1.0).override_failure_message("a gap at %s" % px[i]).is_true()

