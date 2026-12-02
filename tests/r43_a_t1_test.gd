extends GdUnitTestSuite
## Run 43 A, T1 (the Forest -> Snow hand-over redone with drawn art, F2 WORLD > R43 CLIMB-OUT SNOW, row key r42a_t1_climb, OFF until the lead's look).
## The data and the pictures: join_hall.json names a fir layer (`layers_t43`, scroll 0.7) that exists; the redone road carries drifts that GROW along the climb (little snow at its start, a cover at its end) and has
## more snow than the Run 30 road; the fir layer is firs (cool blue-violet crowns, no warm pixel); nothing is added when the row is OFF (the layer list reads `layers` only).

const ROAD: String = "res://art/arenas/forest/join43_road.png"
const OLD: String = "res://art/arenas/forest/join29_road_r30.png"


func _snow_px(img: Image, x0: int, x1: int) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in range(x0, x1):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and (c.is_equal_approx(Color("#8f8aa0")) or c.is_equal_approx(Color("#767f9e"))):
				n += 1
	return n


func test_join_hall_names_the_fir_layer_and_it_exists() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/forest/join_hall.json")) as Dictionary
	var l: Array = d.get("layers_t43", []) as Array
	assert_int(l.size()).is_equal(1)
	var ld: Dictionary = l[0] as Dictionary
	assert_float(float(ld["scroll"])).is_equal(0.7)
	assert_bool(ResourceLoader.exists(String(ld["path"]))).is_true()
	var im: Image = (load(String(ld["path"])) as Texture2D).get_image()
	assert_int(im.get_height()).is_equal(720)
	assert_int(im.get_width()).is_greater_equal(1536)  # 640 + 1280 * 0.7: the camera's whole travel
	var warm: int = 0
	var opaque: int = 0
	for y: int in range(0, im.get_height(), 2):
		for x: int in range(0, im.get_width(), 2):
			var c: Color = im.get_pixel(x, y)
			if c.a > 0.5:
				opaque += 1
				if c.r - c.b > 0.1:
					warm += 1
	assert_int(opaque).override_failure_message("the fir layer is empty").is_greater(4000)
	assert_int(warm).override_failure_message("%d warm pixels in a layer of firs" % warm).is_equal(0)


func test_the_redone_road_has_drifts_that_grow_and_more_snow_than_before() -> void:
	var road: Image = (load(ROAD) as Texture2D).get_image()
	var old: Image = (load(OLD) as Texture2D).get_image()
	assert_vector(Vector2(road.get_width(), road.get_height())).is_equal(Vector2(old.get_width(), old.get_height()))
	var start: int = _snow_px(road, 0, 260)
	var end: int = _snow_px(road, 1020, 1280)
	assert_int(end).override_failure_message("drifts do not grow: start %d end %d" % [start, end]).is_greater(start + 150)
	assert_int(_snow_px(road, 0, 1280)).is_greater(_snow_px(old, 0, 1280) + 400)


func test_the_layer_list_reads_the_t43_layers_only_for_the_snow_arrival() -> void:
	var src: String = FileAccess.get_file_as_string("res://rooms/forest/forest.gd")
	assert_bool(src.contains("func _layer_list() -> Array:")).is_true()
	assert_bool(src.contains("if snow_arrival():\n\t\tl.append_array(rd.get(\"layers_t43\"")).override_failure_message("the t43 layers must hang on snow_arrival()").is_true()
