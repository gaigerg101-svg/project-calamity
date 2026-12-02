extends GdUnitTestSuite
## Run 57 lane D: the new arena's painted art sits ON lane W's collision ("nothing floats; nothing you collide with reads as background"), read
## from the data both lanes ship: data/bosses/r57_boss_rig_bands.json (D) and rooms/boss/wasteland_r57.json "arena" (W). It reads no F2 row:
## R57ArenaArt.dress acts only inside W's arena (behind R57 WASTELAND BOSS); here `force` pins it both ways and is restored after each case.
## - every play picture's TOP ROW is W's walk line (floor_y) and is opaque across its whole width (no gap he could stand over);
## - the tower picture's plank rows: an opaque run across W's plank span on the row above each plank top (the ink line) and on the top row;
## - the seal panel is exactly W's seal rect (x span, lid to floor);
## - with the art OFF, dress() adds nothing to the arena node.

const BANDS: String = "res://data/bosses/r57_boss_rig_bands.json"
const ROOM: String = "res://rooms/boss/wasteland_r57.json"
var _host: Node2D = null


func before_test() -> void:
	R57ArenaArt.force = -1
	R57ArenaArt.data_path = BANDS


func after_test() -> void:
	R57ArenaArt.force = -1
	R57ArenaArt.data_path = R57ArenaArt.DATA_PATH
	if _host != null and is_instance_valid(_host):
		_host.free()
	_host = null


func _json(p: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return v as Dictionary if v is Dictionary else {}


func _image(p: String) -> Image:
	return (load(p) as Texture2D).get_image()


func test_floor_top_is_the_walk_line() -> void:
	var arena: Dictionary = _json(ROOM).get("arena", {}) as Dictionary
	var floor_y: int = int(arena.get("floor_y", 296))
	var play: Array = R57ArenaArt.data().get("play", []) as Array
	assert_int(play.size()).is_greater_equal(3)
	var covered: int = 0
	for pv: Variant in play:
		var pd: Dictionary = pv as Dictionary
		assert_int(int(pd["y"])).is_equal(floor_y)
		var img: Image = _image(String(pd["path"]))
		for x: int in img.get_width():
			assert_float(img.get_pixel(x, 0).a).override_failure_message("%s: no floor at x %d on the walk line" % [pd["path"], x]).is_equal(1.0)
		covered += img.get_width()
	assert_int(covered).is_greater_equal(1920)


func test_tower_planks_on_w_planks() -> void:
	var tw: Dictionary = (_json(ROOM).get("arena", {}) as Dictionary).get("tower", {}) as Dictionary
	var span: Array = tw.get("x", [1068, 1172]) as Array
	var tops: Array = tw.get("planks_y", [208, 128]) as Array
	var td: Dictionary = R57ArenaArt.data().get("tower", {}) as Dictionary
	var img: Image = _image(String(td["path"]))
	var ox: int = int(td["x"])
	var oy: int = int(td["y"])
	for top: Variant in tops:
		var row: int = int(top) - 1 - oy  # the plank's ink line sits one row over its collision top (the kept Eye gantry plank)
		var solid: int = 0
		for x: int in range(int(span[0]) - ox, int(span[1]) - ox):
			if img.get_pixel(x, row).a > 0.5:
				solid += 1
		assert_int(solid).override_failure_message("plank at y %d: %d of %d px drawn" % [int(top), solid, int(span[1]) - int(span[0])]).is_greater_equal(int(span[1]) - int(span[0]) - 2)
	assert_int(oy + img.get_height()).is_equal(int((_json(ROOM).get("arena", {}) as Dictionary).get("floor_y", 296)))


func test_seal_is_w_rect() -> void:
	var arena: Dictionary = _json(ROOM).get("arena", {}) as Dictionary
	var ws: Array = arena.get("west_seal", [200, 232]) as Array
	var lid: Array = arena.get("lid_y", [-48, -24]) as Array
	var sd: Dictionary = R57ArenaArt.data().get("seals", {}) as Dictionary
	var img: Image = _image(String(sd["west"]))
	assert_int(img.get_width()).is_equal(int(ws[1]) - int(ws[0]))
	assert_int(img.get_height()).is_equal(int(arena.get("floor_y", 296)) - int(lid[0]))
	var at: Array = sd["west_at"] as Array
	assert_int(int(at[0])).is_equal(int(ws[0]))
	assert_int(int(at[1])).is_equal(int(lid[0]))


func test_off_adds_nothing() -> void:
	_host = Node2D.new()
	add_child(_host)
	R57ArenaArt.force = 0
	R57ArenaArt.dress(_host)
	assert_int(_host.get_child_count()).is_equal(0)
	R57ArenaArt.force = 1
	R57ArenaArt.dress(_host)  # a plain node (no bands holder, no chunks): the play, the tower and the front still go in
	assert_int(_host.get_child_count()).is_greater(0)


func test_wreck_pieces_are_drawn_on_the_line() -> void:  # batch X11: the moonshot's pieces drawn lying; bottom-centre on the walk line, both facings
	for id: StringName in [&"turret", &"pod"]:
		for facing: int in [1, -1]:
			var n: Node2D = R57ArenaArt.wreck_piece(null, id, Vector2.ZERO, facing)
			assert_object(n).is_not_null()
			var s: Sprite2D = n.get_child(0) as Sprite2D
			assert_str(s.texture.resource_path).contains("wreck_" + String(id))
			var w: int = s.texture.get_width()
			var h: int = s.texture.get_height()
			assert_float(s.position.y).is_equal(float(-h))  # its bottom row on the line
			assert_float(s.position.x).is_equal(float(-w / 2))
			assert_bool(s.flip_h).is_equal(facing < 0)
			var img: Image = s.texture.get_image()
			var bottom: int = 0
			for x: int in w:
				if img.get_pixel(x, h - 1).a > 0.5:
					bottom += 1
			assert_int(bottom).is_greater(w / 4)  # it rests on the ground (not a floating row)
			n.free()
