extends GdUnitTestSuite
## Run 60 lane D (X3): the last fight's danger marks are DRAWN (game/bosses/r59/r59_art_marks.gd): for every shape B places (sweep 110x32,
## wave_warn 48x6, wave 24x20, column_warn / column 24x280, glint 8x8 red and gold), at both stages: the drawn opaque pixels fill the rect's box
## exactly (bbox == rect: the hit area is the drawn mark), alpha is 0 or 255, a red mark has no gold pixel and a crimson one, the gold glint has
## gold and no crimson, a live mark is denser than its warn, the "move" kind is left to B (false). Reads no row (pure art).

const SHAPES: Array = [[&"sweep", 110, 32], [&"wave_warn", 48, 6], [&"wave", 24, 20], [&"column_warn", 24, 280], [&"column", 24, 280], [&"glint", 8, 8]]


func before_test() -> void:
	R59ArtMarks.clear_cache()


func _is_gold(c: Color) -> bool:
	return c.r > 0.6 and c.g > 0.45 and c.b < 0.45 and c.r - c.b > 0.4


func _is_crimson(c: Color) -> bool:
	return c.r > 0.3 and c.g < 0.35 and c.b > 0.15 and c.r - c.g > 0.2


func _stats(img: Image) -> Dictionary:
	var x0: int = 99999
	var y0: int = 99999
	var x1: int = -1
	var y1: int = -1
	var n: int = 0
	var gold: int = 0
	var red: int = 0
	var bad_alpha: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and c.a < 1.0:
				bad_alpha += 1
			if c.a < 0.5:
				continue
			n += 1
			x0 = mini(x0, x)
			y0 = mini(y0, y)
			x1 = maxi(x1, x)
			y1 = maxi(y1, y)
			if _is_gold(c):
				gold += 1
			if _is_crimson(c):
				red += 1
	return {"bbox": Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1), "n": n, "gold": gold, "red": red, "bad_alpha": bad_alpha}


func test_every_shape_fills_its_box_and_keeps_its_colour() -> void:
	for s: Array in SHAPES:
		for live: bool in [false, true]:
			for gold: bool in ([false, true] if s[0] == &"glint" else [false]):
				var img: Image = R59ArtMarks.make(s[0] as StringName, gold, live, int(s[1]), int(s[2]), 0)
				var st: Dictionary = _stats(img)
				var tag: String = "%s live=%s gold=%s" % [s[0], live, gold]
				assert_object(st["bbox"]).override_failure_message(tag + " bbox " + str(st["bbox"])).is_equal(Rect2i(0, 0, int(s[1]), int(s[2])))
				assert_int(int(st["bad_alpha"])).override_failure_message(tag + " half alpha").is_equal(0)
				if gold:
					assert_int(int(st["gold"])).override_failure_message(tag + " no gold").is_greater(0)
					assert_int(int(st["red"])).override_failure_message(tag + " crimson on the gold glint").is_equal(0)
				else:
					assert_int(int(st["gold"])).override_failure_message(tag + " gold on a red mark").is_equal(0)
					assert_int(int(st["red"])).override_failure_message(tag + " no crimson").is_greater(0)


func test_live_is_denser_than_warn() -> void:
	for s: Array in SHAPES:
		if s[0] in [&"glint", &"wave_warn", &"wave", &"column"]:
			continue  # the column is live by its shape; its warn is column_warn (below)
		var w: int = int(_stats(R59ArtMarks.make(s[0] as StringName, false, false, int(s[1]), int(s[2]), 0))["n"])
		var l: int = int(_stats(R59ArtMarks.make(s[0] as StringName, false, true, int(s[1]), int(s[2]), 0))["n"])
		assert_int(l).override_failure_message("%s live %d warn %d" % [s[0], l, w]).is_greater(w)
	var cw: int = int(_stats(R59ArtMarks.make(&"column_warn", false, false, 24, 280, 0))["n"])
	var cl: int = int(_stats(R59ArtMarks.make(&"column", false, true, 24, 280, 0))["n"])
	assert_int(cl).override_failure_message("column live %d, column_warn %d" % [cl, cw]).is_greater(cw)


func test_draw_mark_draws_and_leaves_move_to_b() -> void:
	var ci: Node2D = auto_free(Node2D.new())
	add_child(ci)
	assert_bool(R59ArtMarks.draw_mark(ci, {"rect": Rect2(10, 264, 110, 32), "kind": &"red", "stage": &"warn", "shape": &"sweep"}, 0)).is_true()
	assert_bool(R59ArtMarks.draw_mark(ci, {"rect": Rect2(10, 290, 32, 6), "kind": &"move", "stage": &"warn", "shape": &"blink"}, 0)).is_false()
	assert_object(R59ArtMarks.texture_for({"rect": Rect2(0, 0, 8, 8), "kind": &"gold", "stage": &"warn", "shape": &"glint"}, 5)).is_not_null()
